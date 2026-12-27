import CoreLocation
import FyreSwiftUI
import MapKit
import SwiftUI

/// What is wrong with a map, in words for the author of the page.
struct MapError: LocalizedError {
    let errorDescription: String?

    init(_ description: String) { errorDescription = description }
}

// Every value here comes from a page, and MapKit ends the app over some that make no sense. So nothing goes to MapKit before somebody has looked at it.

extension CLLocationCoordinate2D {
    init(checking latitude: Double, _ longitude: Double) throws {
        let place = CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
        guard CLLocationCoordinate2DIsValid(place) else {
            throw MapError("There is no place at latitude \(latitude) and longitude \(longitude).")
        }
        self = place
    }
}

extension FyreNode {
    /// A number that has to be there.
    func number(_ name: String, in page: FyreRenderContext) throws -> Double {
        guard let number = finiteDouble(for: name, session: page.session) else { throw MapError("'\(name)' has to be a number.") }
        return number
    }

    /// The place at `latitude` and `longitude`. For a part of an attribute, `value` is its name: `position:latitude` and `position:longitude`.
    func place(of value: String? = nil, in page: FyreRenderContext) throws -> CLLocationCoordinate2D {
        let name = value.map { "\($0):" } ?? ""
        return try CLLocationCoordinate2D(checking: number("\(name)latitude", in: page), number("\(name)longitude", in: page))
    }

    /// `coordinates="[[52.52, 13.40], [52.51, 13.42]]"`
    func places() throws -> [CLLocationCoordinate2D] {
        guard let text = attributeValue(for: "coordinates"), let pairs = try? JSONDecoder().decode([[Double]].self, from: Data(text.utf8)),
              pairs.allSatisfy({ $0.count == 2 })
        else { throw MapError("'coordinates' has to be a list of places, such as [[52.52, 13.40], [52.51, 13.42]].") }
        return try pairs.map { try CLLocationCoordinate2D(checking: $0[0], $0[1]) }
    }

    /// `anchor="bottom"`, or `anchor="0.5,1"`
    func point(_ name: String, in page: FyreRenderContext) -> UnitPoint? {
        attributeValue(for: name, expected: "a word such as \"bottom\", or two numbers such as \"0.5,1\"", session: page.session) { text in
            if let point = Self.points[text] { return point }
            let numbers = text.split(separator: ",", omittingEmptySubsequences: false).map { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard numbers.count == 2, let x = numbers[0], let y = numbers[1], x.isFinite, y.isFinite else { return nil }
            return UnitPoint(x: x, y: y)
        }
    }

    private static let points: [String: UnitPoint] = [
        "zero": .zero, "center": .center, "leading": .leading, "trailing": .trailing, "top": .top, "bottom": .bottom, "topLeading": .topLeading,
        "topTrailing": .topTrailing, "bottomLeading": .bottomLeading, "bottomTrailing": .bottomTrailing,
    ]
}

// MARK: - The Part of the World

/// What `position` can say. Each one has other parts, such as `position:latitude`.
private enum PositionKind: String {
    case automatic, camera, item, rect, region, userLocation
}

extension FyreNode {
    /// Where the camera is, by the attribute `position` or `initialPosition` and its parts. If something is wrong with them, the author of the page reads that.
    func cameraPosition(_ name: String, in page: FyreRenderContext) -> MapCameraPosition? {
        let kinds = "\"automatic\", \"camera\", \"item\", \"rect\", \"region\" or \"userLocation\""
        guard let kind = attributeValue(for: name, expected: kinds, session: page.session, parse: PositionKind.init) else { return nil }
        do {
            return try cameraPosition(kind, name, in: page)
        } catch {
            page.report("Ignored \(name)=\"\(kind.rawValue)\": \(error.localizedDescription)", hint: "Look at the attributes that begin with '\(name):'.")
            return nil
        }
    }

    private func cameraPosition(_ kind: PositionKind, _ name: String, in page: FyreRenderContext) throws -> MapCameraPosition {
        switch kind {
        case .automatic:
            return .automatic
        case .camera:
            return .camera(MapCamera(
                centerCoordinate: try place(of: name, in: page),
                distance: max(try number("\(name):distance", in: page), 0),
                heading: finiteDouble(for: "\(name):heading", session: page.session) ?? 0,
                pitch: finiteDouble(for: "\(name):pitch", session: page.session) ?? 0
            ))
        case .item:
            let place = try place(of: name, in: page)
            let item = MKMapItem(location: CLLocation(latitude: place.latitude, longitude: place.longitude), address: nil)
            return .item(item, allowsAutomaticPitch: explicitBool(for: "\(name):allowsAutomaticPitch", session: page.session) ?? true)
        case .rect:
            let rect = MKMapRect(
                x: try number("\(name):x", in: page), y: try number("\(name):y", in: page),
                width: try number("\(name):width", in: page), height: try number("\(name):height", in: page)
            )
            guard rect.width >= 0, rect.height >= 0, MKMapRect.world.contains(rect) else { throw MapError("This rectangle is not in the world.") }
            return .rect(rect)
        case .region:
            return .region(try region(name, in: page))
        case .userLocation:
            // This one cannot follow the user again.
            guard attributeValue(for: "userLocationFallback") != PositionKind.userLocation.rawValue else {
                throw MapError("'userLocationFallback' has to be something else than the location of the user.")
            }
            return .userLocation(
                followsHeading: presenceBool(for: "\(name):followsHeading", session: page.session),
                fallback: cameraPosition("userLocationFallback", in: page) ?? .automatic
            )
        }
    }

    /// A place with what is around it, in degrees or in meters.
    private func region(_ name: String, in page: FyreRenderContext) throws -> MKCoordinateRegion {
        let center = try place(of: name, in: page)
        if attributeValue(for: "\(name):latitudinalMeters") != nil || attributeValue(for: "\(name):longitudinalMeters") != nil {
            let height = try number("\(name):latitudinalMeters", in: page), width = try number("\(name):longitudinalMeters", in: page)
            return MKCoordinateRegion(center: center, latitudinalMeters: max(height, 0), longitudinalMeters: max(width, 0))
        }
        let height = try number("\(name):latitudeDelta", in: page), width = try number("\(name):longitudeDelta", in: page)
        return MKCoordinateRegion(
            center: center, span: MKCoordinateSpan(latitudeDelta: min(max(height, 0), 180), longitudeDelta: min(max(width, 0), 360))
        )
    }

    /// The part of the world that the user cannot leave, by the attributes `bounds:latitude`, `bounds:minimumDistance` and so on.
    func cameraBounds(in page: FyreRenderContext) -> MapCameraBounds? {
        let nearest = finiteDouble(for: "bounds:minimumDistance", session: page.session)
        let farthest = finiteDouble(for: "bounds:maximumDistance", session: page.session)
        if attributes.keys.contains(where: { $0.hasPrefix("bounds:l") }) {
            do {
                return MapCameraBounds(centerCoordinateBounds: try region("bounds", in: page), minimumDistance: nearest, maximumDistance: farthest)
            } catch {
                page.report("Ignored the place of 'bounds': \(error.localizedDescription)", hint: "Look at the attributes that begin with 'bounds:'.")
            }
        }
        return nearest == nil && farthest == nil ? nil : MapCameraBounds(minimumDistance: nearest, maximumDistance: farthest)
    }

    /// `interactionModes="pan,rotate"`
    func interactionModes(in page: FyreRenderContext) -> MapInteractionModes? {
        let words = "\"all\", \"pan\", \"pitch\", \"rotate\" or \"zoom\", or several with commas in between, such as \"pan,rotate\""
        return attributeValue(for: "interactionModes", expected: words, session: page.session) { text in
            var modes: MapInteractionModes = []
            for word in text.split(separator: ",") {
                switch word.trimmingCharacters(in: .whitespaces) {
                case "all": modes.formUnion(.all)
                case "pan": modes.insert(.pan)
                case "pitch": modes.insert(.pitch)
                case "rotate": modes.insert(.rotate)
                case "zoom": modes.insert(.zoom)
                default: return nil
                }
            }
            return modes
        }
    }
}
