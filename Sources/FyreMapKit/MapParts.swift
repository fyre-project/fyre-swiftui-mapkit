import FyreSwiftUI
import MapKit
import SwiftUI

extension FyreElementRegistry {
    func registerMapContent() {
        registerPart("Marker") { node, page in try marker(node, page) }
        registerPart("Annotation") { node, page in try annotation(node, page) }
        registerPart("UserAnnotation") { node, page in
            guard page.mayShowUser() else { return AnyMapContent(EmptyMapContent()) }
            guard node.hasViews else { return AnyMapContent(UserAnnotation()) }
            return AnyMapContent(UserAnnotation(anchor: node.point("anchor", in: page) ?? .center) { node.childrenViews() })
        }
        registerPart("MapCircle") { node, page in
            let center = try node.place(in: page), radius = try node.number("radius", in: page)
            // With 1e300 meters, MapKit never comes back.
            guard (0...1e15).contains(radius) else { throw MapError("'radius' is a number of meters, from 0 to 1e15.") }
            return AnyMapContent(MapCircle(center: center, radius: radius))
        }
        registerPart("MapPolygon") { node, _ in AnyMapContent(MapPolygon(coordinates: try node.places())) }
        registerPart("MapPolyline") { node, page in
            let places = try node.places()
            let style = node.attributeValue(
                for: "contourStyle", expected: "\"straight\" or \"geodesic\"", session: page.session, parse: ContourStyle.init
            )
            // MapKit ends the app over a geodesic line without a place. A page has one until its data comes, and a straight one shows nothing, too.
            return AnyMapContent(MapPolyline(coordinates: places, contourStyle: style == .geodesic && !places.isEmpty ? .geodesic : .straight))
        }
    }

    /// Something on a map, which the user can choose if it has a `tag`.
    private func registerPart(_ name: String, _ make: @escaping @MainActor (FyreNode, FyreRenderContext) throws -> AnyMapContent) {
        registerContent(name) { node, page in
            let part = try make(node, page)
            // A `<Map>` compares it with its `selection`, which can also be nothing.
            return node.attributeValue(for: "tag").map { AnyMapContent(part.tag($0)) } ?? part
        }
    }

    func registerMapContentModifiers() {
        registerContentModifier("tint") { arguments in
            let style: AnyShapeStyle = try arguments.value(at: 0)
            return { (part: AnyMapContent) in AnyMapContent(part.tint(style)) }
        }
        registerContentModifier("foregroundStyle") { arguments in
            let style: AnyShapeStyle = try arguments.value(at: 0)
            return { (part: AnyMapContent) in AnyMapContent(part.foregroundStyle(style)) }
        }
        registerContentModifier("stroke") { arguments in
            let style: AnyShapeStyle? = try arguments.valueIfPresent(at: 0), line: StrokeStyle? = try arguments.valueIfPresent("style")
            let width: CGFloat = try arguments.valueIfPresent("lineWidth") ?? 1
            return { (part: AnyMapContent) in
                switch (style, line) {
                case (let style?, let line?): AnyMapContent(part.stroke(style, style: line))
                case (let style?, nil): AnyMapContent(part.stroke(style, lineWidth: width))
                default: AnyMapContent(part.stroke(lineWidth: width))
                }
            }
        }
        registerContentModifier("strokeStyle") { arguments in
            let line: StrokeStyle = try arguments.value("style")
            return { (part: AnyMapContent) in AnyMapContent(part.strokeStyle(style: line)) }
        }
        registerContentModifier("tag") { arguments in
            // A `<Map>` compares it with its `selection`, which can also be nothing.
            let tag: String = try arguments.value(at: 0)
            return { (part: AnyMapContent) in AnyMapContent(part.tag(tag)) }
        }
        registerContentModifier("annotationTitles") { arguments in
            let visibility: Visibility = try arguments.value(at: 0)
            return { (part: AnyMapContent) in AnyMapContent(part.annotationTitles(visibility)) }
        }
        registerContentModifier("annotationSubtitles") { arguments in
            let visibility: Visibility = try arguments.value(at: 0)
            return { (part: AnyMapContent) in AnyMapContent(part.annotationSubtitles(visibility)) }
        }
        registerContentModifier("mapOverlayLevel") { arguments in
            let level = try arguments.value("level", as: OverlayLevel.self) == .aboveRoads ? MKOverlayLevel.aboveRoads : .aboveLabels
            return { (part: AnyMapContent) in AnyMapContent(part.mapOverlayLevel(level: level)) }
        }
    }
}

/// The content of a `<Marker>` is its label.
@MainActor
private func marker(_ node: FyreNode, _ page: FyreRenderContext) throws -> AnyMapContent {
    let place = try node.place(in: page), title = node.textContent.trimmingCharacters(in: .whitespacesAndNewlines)
    if let symbol = node.attributeValue(for: "systemImage") { return AnyMapContent(Marker(title, systemImage: symbol, coordinate: place)) }
    if let image = node.attributeValue(for: "image") { return AnyMapContent(Marker(title, image: image, coordinate: place)) }
    if let monogram = node.attributeValue(for: "monogram") {
        return AnyMapContent(Marker(title, monogram: Text(monogram), coordinate: place))
    }
    return AnyMapContent(Marker(coordinate: place) { node.childrenViews() })
}

@MainActor
private func annotation(_ node: FyreNode, _ page: FyreRenderContext) throws -> AnyMapContent {
    let place = try node.place(in: page), anchor = node.point("anchor", in: page) ?? .center
    @ViewBuilder var label: some View { node.childrenViews(in: "label") }
    if let accessory = node.point("accessoryAnchor", in: page) {
        return AnyMapContent(Annotation(coordinate: place, anchor: anchor, accessoryAnchor: accessory) { node.childrenViews() } label: { label })
    }
    return AnyMapContent(Annotation(coordinate: place, anchor: anchor) { node.childrenViews() } label: { label })
}

extension FyreNode {
    /// Whether there is anything to see inside, apart from what is in a template.
    fileprivate var hasViews: Bool {
        nonTemplateChildren().contains { $0.kind == .element || $0.kind == .text && !$0.textValue.allSatisfy(\.isWhitespace) }
    }
}

private enum ContourStyle: String { case straight, geodesic }
private enum OverlayLevel: String { case aboveRoads, aboveLabels }
