# AGENTS.md

**Fyre SwiftUI MapKit** is an add-on for [Fyre SwiftUI](https://github.com/fyre-project/fyre-swiftui), and does nothing without it. Its library `FyreMapKit` gives the pages of Fyre SwiftUI the elements and modifiers of MapKit.

**The rules of [fyre-swiftui](https://github.com/fyre-project/fyre-swiftui/blob/main/AGENTS.md) hold here, too**, for the code, the tests and the commits. [Write an Add-on Library](https://github.com/fyre-project/fyre-swiftui/blob/main/Sources/FyreSwiftUI/FyreSwiftUI.docc/WritingALibrary.md) says what such a library can use of the client. What follows only holds here.

- **It only uses what is public in fyre-swiftui, and never has a copy of its code.** If something is missing there, it goes into fyre-swiftui first.
- **An attribute is plain data, without any Swift.** Only a style has Swift syntax.
- **All names are those of MapKit.** Invent none, neither elements nor attributes, modifiers or events.
- **A page must never end the app.** MapKit ends it over a place that is not in the world and over some other values, so look at each value before MapKit gets it. Try such a value in a process with a limit for its time and its memory first: MapKit never comes back from some of them.
- **A page must not find out where the user is without `fyre.geolocation`.** What is in the middle of a map tells it. `MapUser.swift` says more.
- **A test compares what is in the `MKMapView`**, not the picture: that depends on what the network delivers.
- **The pictures in the README are real ones**, and the page next to them is the one in `Example/Sources/ExamplePages/Pages`. Take them again when something looks different, and look at each before you commit it.

## Commands

```bash
swift test                                    # Run the tests on a Mac, with the newest commit of the client
FYRE_SWIFTUI=../fyre-swiftui swift test       # The same with a client on this computer
./scripts/test-simulators.sh                  # Run them in simulators of an iPhone, an Apple TV and an Apple Vision Pro. FYRE_SWIFTUI works here, too
./scripts/lint.sh                             # Check the code with SwiftLint. --fix repairs most of it
./scripts/screenshots.sh                      # Take the pictures of the README again, in simulators
./scripts/xcode-project.sh                    # Make the Xcode project of the example app again, after a change in Example/project.yml
```
