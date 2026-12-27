import FyreSwiftUI
import MapKit
import SwiftUI

extension FyreElementRegistry {
    func registerMapControls() {
        registerControl("MapCompass") { MapCompass(scope: $0) }
        registerControl("MapUserLocationButton", findsUser: true) { MapUserLocationButton(scope: $0) }
        #if os(watchOS)
        // Without a heading, this one is the button for the location, too.
        registerControl("MapLocationCompass", findsUser: true) { MapLocationCompass(scope: $0) }
        #else
        registerControl("MapPitchToggle") { MapPitchToggle(scope: $0) }
        registerView("MapScaleView") { ScaleView(node: $0) }
        #endif
        #if os(macOS)
        registerControl("MapPitchSlider") { MapPitchSlider(scope: $0) }
        registerControl("MapZoomStepper") { MapZoomStepper(scope: $0) }
        #endif
    }

    /// A control that belongs to the map around it, or to the one with the same `mapScope`.
    private func registerControl<Control: View>(
        _ name: String, findsUser: Bool = false, _ make: @escaping @MainActor (Namespace.ID?) -> Control
    ) {
        registerView(name) { ScopedControl<Control>(node: $0, findsUser: findsUser, make: make) }
    }

    func registerMapModifiers() {
        registerViewModifier("mapStyle") { MapStyleModifier(style: try $0.mapStyle()) }
        registerViewModifier("mapControls") { MapControlsModifier(controls: try $0.value("content")) }
        registerViewModifier("mapControlVisibility") { MapControlVisibility(visibility: try $0.value(at: 0)) }
        registerViewModifier("mapScope") { MapScopeModifier(name: try $0.value(at: 0)) }
        registerViewModifier("onMapCameraChange") { try CameraChange($0) }
    }
}

private struct ScopedControl<Control: View>: View {
    let node: FyreNode
    let findsUser: Bool
    let make: @MainActor (Namespace.ID?) -> Control
    @Environment(\.fyreContext) private var page
    @Environment(\.mapScopes) private var scopes

    var body: some View {
        if !findsUser || page.mayShowUser() { make(node.attributeValue(for: "scope").flatMap { scopes[$0] }) }
    }
}

#if !os(watchOS)
private enum ScaleEdge: String { case leading, trailing }

private struct ScaleView: View {
    let node: FyreNode
    @Environment(\.fyreContext) private var page
    @Environment(\.mapScopes) private var scopes

    var body: some View {
        let isTrailing = node.attributeValue(
            for: "anchorEdge", expected: "\"leading\" or \"trailing\"", session: page.session, parse: ScaleEdge.init
        ) == .trailing
        MapScaleView(anchorEdge: isTrailing ? .trailing : .leading, scope: node.attributeValue(for: "scope").flatMap { scopes[$0] })
    }
}
#endif

private struct MapStyleModifier: ViewModifier {
    let style: MapStyle

    func body(content: Content) -> some View { content.mapStyle(style) }
}

private struct MapControlsModifier: ViewModifier {
    let controls: FyreTemplate

    func body(content: Content) -> some View { content.mapControls { controls } }
}

private struct MapControlVisibility: ViewModifier {
    let visibility: Visibility

    func body(content: Content) -> some View { content.mapControlVisibility(visibility) }
}

/// `mapScope("cards")`: the controls inside belong to the map with `scope="cards"`, wherever they are.
private struct MapScopeModifier: ViewModifier {
    let name: String
    @Namespace private var scope
    @Environment(\.mapScopes) private var scopes

    func body(content: Content) -> some View {
        content.mapScope(scope).environment(\.mapScopes, scopes.merging([name: scope]) { $1 })
    }
}

extension EnvironmentValues {
    /// The scopes around a view, by the names that the page has given them.
    @Entry var mapScopes: [String: Namespace.ID] = [:]
}

/// `onMapCameraChange(frequency: .onEnd, perform: moved)` tells the page which part of the world the map shows.
private struct CameraChange: ViewModifier {
    private enum Frequency: String { case onEnd, continuous }

    let event: FyreEventName
    let frequency: MapCameraUpdateFrequency
    @Environment(\.fyreContext) private var page

    init(_ arguments: FyreArguments) throws {
        event = try arguments.value("perform")
        frequency = try arguments.valueIfPresent("frequency", as: Frequency.self) == .continuous ? .continuous : .onEnd
    }

    func body(content: Content) -> some View {
        content.onMapCameraChange(frequency: frequency) { context in
            guard let node = page.node else { return }
            page.dispatchCustomEvent(node.id, name: event.rawValue, detail: Self.detail(context))
        }
    }

    /// The names are those of `MapCameraUpdateContext`, `MapCamera` and `MKCoordinateRegion`.
    private static func detail(_ context: MapCameraUpdateContext) -> [String: Any] {
        func place(_ place: CLLocationCoordinate2D) -> [String: Double] { ["latitude": place.latitude, "longitude": place.longitude] }
        let camera: [String: Any] = [
            "centerCoordinate": place(context.camera.centerCoordinate), "distance": context.camera.distance, "heading": context.camera.heading,
            "pitch": context.camera.pitch,
        ]
        let span = ["latitudeDelta": context.region.span.latitudeDelta, "longitudeDelta": context.region.span.longitudeDelta]
        return ["camera": camera, "region": ["center": place(context.region.center), "span": span]]
    }
}

// MARK: - The Style of a Map

extension FyreArguments {
    /// `.standard(elevation: .realistic, pointsOfInterest: .including([.cafe]))`, `.imagery` or `.hybrid(showsTraffic: true)`
    fileprivate func mapStyle() throws -> MapStyle {
        if let standard = callIfPresent(at: 0, named: "standard") {
            return .standard(
                elevation: try standard.elevation(),
                emphasis: try standard.valueIfPresent("emphasis", as: Emphasis.self) == .muted ? .muted : .automatic,
                pointsOfInterest: try standard.pointsOfInterest(),
                showsTraffic: try standard.valueIfPresent("showsTraffic") ?? false
            )
        }
        if let imagery = callIfPresent(at: 0, named: "imagery") { return .imagery(elevation: try imagery.elevation()) }
        if let hybrid = callIfPresent(at: 0, named: "hybrid") {
            return .hybrid(
                elevation: try hybrid.elevation(), pointsOfInterest: try hybrid.pointsOfInterest(),
                showsTraffic: try hybrid.valueIfPresent("showsTraffic") ?? false
            )
        }
        throw MapError("'mapStyle' needs a style, such as .standard.")
    }

    private func elevation() throws -> MapStyle.Elevation {
        switch try valueIfPresent("elevation", as: Elevation.self) {
        case .flat: .flat
        case .realistic: .realistic
        case .automatic, nil: .automatic
        }
    }

    private func pointsOfInterest() throws -> PointOfInterestCategories {
        if let list = callIfPresent("pointsOfInterest", named: "including")?.listIfPresent(at: 0) { return .including(try list.categories()) }
        if let list = callIfPresent("pointsOfInterest", named: "excluding")?.listIfPresent(at: 0) { return .excluding(try list.categories()) }
        return try valueIfPresent("pointsOfInterest", as: AllPoints.self) == .excludingAll ? .excludingAll : .all
    }

    private func categories() throws -> [MKPointOfInterestCategory] {
        var categories: [MKPointOfInterestCategory] = []
        while let category = try valueIfPresent(at: categories.count, as: CategoryName.self) { categories.append(category.category) }
        return categories
    }
}

private enum Elevation: String { case automatic, flat, realistic }
private enum Emphasis: String { case automatic, muted }
private enum AllPoints: String { case all, excludingAll }

/// `.cafe` for the category `MKPOICategoryCafe`. New ones of a later system work, too.
private struct CategoryName: RawRepresentable {
    /// The names that MapKit writes in another way.
    private static let shortNames = ["atm": "ATM", "evCharger": "EVCharger", "rvPark": "RVPark"]

    let rawValue: String

    init?(rawValue: String) { self.rawValue = rawValue }

    var category: MKPointOfInterestCategory {
        MKPointOfInterestCategory(rawValue: "MKPOICategory\(Self.shortNames[rawValue] ?? rawValue.prefix(1).uppercased() + rawValue.dropFirst())")
    }
}
