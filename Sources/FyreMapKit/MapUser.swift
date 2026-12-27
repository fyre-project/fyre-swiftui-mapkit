import FyreBridge
import FyreSwiftUI
import MapKit
import SwiftUI

// A page can find out from a map where the user is: `onMapCameraChange` says what is in the middle, and so do the places of two `<Annotation>`s on the
// screen. So a map only looks for the user if the page could also ask for the location. Without that, MapKit never hears that it should.

extension FyreRenderContext {
    /// Whether the element of this context may show where the user is. If not, but the page `wants` that, its author reads why.
    @MainActor
    func mayShowUser(wants: Bool = true) -> Bool {
        if mayUse(FyreCapabilityID.geolocation) { return true }
        if wants {
            report(
                "This does not show where the user is, because its page may not ask for that: \(FyreCapabilityID.geolocation) is missing.",
                hint: "Add FyreLocation to the app, and register a FyreLocationProvider."
            )
        }
        return false
    }
}

extension MapCameraPosition {
    /// The position itself, or without the user what it falls back to.
    subscript(showsUser showsUser: Bool) -> Self {
        get { followsUserLocation && !showsUser ? (fallbackPosition ?? .automatic)[showsUser: false] : self }
        set { self = newValue }
    }
}
