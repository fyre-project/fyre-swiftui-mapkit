import FyreCraneMock
import FyreMapKit
import FyreSwiftUI
import SwiftUI

/// Shows one of the pages in the folder `Pages`. The pictures in the README are from here.
public struct ExampleView: View {
    @State private var engine: FyreEngine
    private let page: String

    /// `-page city` in the arguments of the app opens `city.vml`.
    public init() {
        let registry = FyreElementRegistry.standard()
        registry.registerMaps()
        let host = LocalVMLMockHost()
        for page in Bundle.module.urls(forResourcesWithExtension: "vml", subdirectory: "Pages") ?? [] {
            guard let text = try? String(contentsOf: page, encoding: .utf8) else { continue }
            host.registerRoute("/\(page.deletingPathExtension().lastPathComponent)", vml: text)
        }
        _engine = State(initialValue: FyreEngine(host: host, registry: registry))
        page = UserDefaults.standard.string(forKey: "page") ?? "delivery"
    }

    public var body: some View { FyreView(url: URL(string: "https://parcels.example/\(page)"), engine: engine) }
}
