#if os(macOS)
import AppKit
import ScreenCaptureKit
import Testing
import FyreCraneMock
import FyreMapKit
import FyreSwiftUI
import FyreTestSupport

/// Takes the pictures of a Mac for the README, in the folder `FYRE_PICTURES`. `./scripts/screenshots.sh mac` starts it.
@MainActor
@Suite("Pictures", .oneAtATime, .enabled(if: ProcessInfo.processInfo.environment["FYRE_PICTURES"] != nil))
struct PictureTests {
    private let environment = ProcessInfo.processInfo.environment

    /// `HostedWindow.draw()` leaves out the balloon of a marker. So these pictures come from the system, which may take them of a window of this process
    /// without asking the user. With `FYRE_WINDOW=visible`, the window is on the display for five seconds. It never takes the keyboard focus.
    @Test("A window with the first page, light and dark")
    func pictures() async throws {
        let page = try #require(ExamplePage.all.first)
        let folder = URL(filePath: try #require(environment["FYRE_PICTURES"]))
        let registry = FyreElementRegistry.standard()
        registry.registerMaps()
        let host = LocalVMLMockHost()
        host.registerRoute("/page", vml: page.text)
        let engine = FyreEngine(host: host, registry: registry)
        let session = try await engine.openTab(url: URL(string: "https://fyre.local/page"))
        let hosted = HostedWindow(FyreView(session: session), size: CGSize(width: 640, height: 440))
        let window = hosted.window
        window.title = "Parcels"
        try #require(await waitUntil { hosted.hasAppeared && session.hasRenderedBody })
        // What the map needs from the network comes while nobody sees it.
        for look in [NSAppearance.Name.darkAqua, .aqua] {
            window.appearance = NSAppearance(named: look)
            _ = await settledDrawing(patience: .seconds(5)) { hosted.draw() }
        }

        if environment["FYRE_WINDOW"] == "visible" {
            let screen = try #require(NSScreen.main?.visibleFrame)
            window.setFrameOrigin(NSPoint(x: screen.midX - window.frame.width / 2, y: screen.midY - window.frame.height / 2))
            // In front of everything on this display, also of an app that fills it. The system does not draw a window that is behind others.
            window.level = .floating
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            window.orderFrontRegardless()
        }
        let end = ContinuousClock.now + .seconds(5)
        var images: [(name: String, image: CGImage)] = [], isDone = false
        let camera = Task {
            defer { isDone = true }
            let windows = try await SCShareableContent.currentProcess.windows
            let shown = try #require(windows.first { $0.windowID == CGWindowID(window.windowNumber) }, "The system does not name the window")
            let filter = SCContentFilter(desktopIndependentWindow: shown)
            let configuration = SCStreamConfiguration()
            configuration.width = Int(window.frame.width * 2)
            configuration.height = Int(window.frame.height * 2)
            configuration.ignoreShadowsSingleWindow = true
            configuration.showsCursor = false
            // Several of each look, because the balloons and the colors move into place.
            for look in [NSAppearance.Name.aqua, .darkAqua] {
                window.appearance = NSAppearance(named: look)
                for number in 1...4 {
                    _ = await waitUntil(timeout: .milliseconds(400), minimumChecks: 0) { false }
                    try Task.checkCancellation()
                    let image = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration)
                    images.append(("\(page.name)\(look == .aqua ? "" : "-dark")-\(number)", image))
                }
            }
        }
        // The window goes in time, whatever the system does.
        _ = await waitUntil(timeout: .seconds(5), minimumChecks: 0) { isDone || ContinuousClock.now >= end }
        hosted.close()
        camera.cancel()
        for (name, image) in images {
            let png = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
            try png.write(to: folder.appending(path: "\(name).png"))
        }
        #expect(images.count == 8)
        if isDone { try await camera.value }
        await engine.shutdown()
    }
}
#endif
