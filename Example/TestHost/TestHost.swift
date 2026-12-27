import SwiftUI

/// The tests in the simulators run in this app, because they need one for their windows. It shows nothing itself.
@main
struct TestHost: App {
    var body: some Scene {
        WindowGroup { Color.clear }
    }
}
