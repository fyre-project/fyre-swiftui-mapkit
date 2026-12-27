#if os(macOS)
import Foundation
import SwiftUI
import Testing
import FyreCraneMock
import FyreSwiftUI
import FyreTestSupport
import FyreMapKit

/// Whoever copies a page out of the README gets a map, and no message on the console.
@MainActor
@Suite("README", .oneAtATime)
struct ReadmeTests {
    private nonisolated static let folder = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    private nonisolated static let text = (try? String(contentsOf: folder.appending(path: "README.md"), encoding: .utf8)) ?? ""
    private nonisolated static let pages = text.matches(of: /```vml\n(.*?)```/.dotMatchesNewlines()).map { String($0.1) }

    @Test("The README has pages")
    func count() { #expect(Self.pages.count > 3) }

    @Test("The README shows the pages of its pictures as they are", arguments: ExamplePage.all)
    func example(page: ExamplePage) { #expect(Self.pages.contains(page.text)) }

    @Test("Every picture of the README is there")
    func pictures() {
        let pictures = Set(Self.text.matches(of: /docs\/images\/[\w-]+\.\w+/).map { String($0.0) })
        #expect(!pictures.isEmpty)
        for picture in pictures { #expect(FileManager.default.fileExists(atPath: Self.folder.appending(path: picture).path), "\(picture)") }
    }

    @Test("No page in the README has a mistake", arguments: pages)
    func pages(page: String) async throws {
        let registry = FyreElementRegistry.standard()
        registry.registerMaps()
        let host = LocalVMLMockHost()
        host.registerRoute("/page", vml: page)
        let engine = FyreEngine(host: host, registry: registry)
        var messages: [String] = []
        let observer = FyreDiagnostics.addObserver { messages.append($0.message) }
        defer { FyreDiagnostics.removeObserver(observer) }
        let session = try await engine.openTab(url: URL(string: "https://fyre.local/page"))
        let window = HostedWindow(FyreView(session: session), size: CGSize(width: 400, height: 400))
        #expect(await waitUntil { window.hasAppeared && session.hasRenderedBody })
        _ = await waitUntilStill { messages.count }
        #expect(messages == [])
        window.close()
        await engine.shutdown()
    }
}
#endif
