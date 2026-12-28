<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/fyre-project/fyre-brand/main/svg/fyre-lockup-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/fyre-project/fyre-brand/main/svg/fyre-lockup-light.svg" />
    <img alt="fyre" src="https://raw.githubusercontent.com/fyre-project/fyre-brand/main/svg/fyre-lockup-dark.svg" height="64" />
  </picture>
</p>

# Fyre SwiftUI MapKit

An add-on for [Fyre SwiftUI](https://github.com/fyre-project/fyre-swiftui) that adds `<Map>` to its pages, and does nothing without it.

A page can use the `<Map>` of MapKit then, with its markers, annotations, lines and controls, on iPhone, iPad, Mac, Apple TV, Apple Watch and Apple Vision Pro.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/delivery-iphone-dark.jpg" />
    <img alt="The way of a parcel on a map, on an iPhone" src="docs/images/delivery-iphone.jpg" width="18%" />
  </picture>
  <img alt="The way of a parcel on a map, on an iPad" src="docs/images/delivery-ipad.jpg" width="27%" />
  <img alt="The way of a parcel on a map, on an Apple Watch" src="docs/images/delivery-watch.jpg" width="33%" />
</p>
<p align="center">
  <img alt="The way of a parcel on a map, on an Apple TV" src="docs/images/delivery-tv.jpg" width="49%" />
  <img alt="The way of a parcel on a map, on an Apple Vision Pro" src="docs/images/delivery-vision.jpg" width="49%" />
</p>

One page draws all of these, with the views of each system:

```vml
<Map initialPosition="region" initialPosition:latitude="48.8570" initialPosition:longitude="2.3550" initialPosition:latitudeDelta="0.014" initialPosition:longitudeDelta="0.036"
     style="mapStyle(.standard(pointsOfInterest: .excludingAll)).safeAreaInset(edge: .bottom, content: :status)">
    <Marker latitude="48.8532" longitude="2.3691" systemImage="building.2.fill" style="tint(.gray)">Depot</Marker>
    <Marker latitude="48.8573" longitude="2.3516" systemImage="shippingbox.fill" style="tint(.orange)">Your parcel</Marker>
    <Marker latitude="48.8608" longitude="2.3410" systemImage="flag.checkered" style="tint(.green)">Pick-up point</Marker>
    <MapPolyline coordinates="[[48.8532, 2.3691], [48.8552, 2.3609], [48.8558, 2.3570], [48.8573, 2.3516]]" style="stroke(.orange, lineWidth: 5)" />

    <VStack template="status" style="padding().background(.regularMaterial, in: .rect(cornerRadius: 20)).padding()">
        <Text style="font(.headline)">On its way</Text>
        <Text style="font(.subheadline).foregroundStyle(.secondary)">Arrives today at 14:20</Text>
    </VStack>
</Map>
```

## Quick Start

You need an app that already shows its pages with Fyre SwiftUI. Its [Quick Start](https://github.com/fyre-project/fyre-swiftui#quick-start) makes one.

In Xcode, open that app, choose **File > Add Package Dependencies…**, and enter `https://github.com/fyre-project/fyre-swiftui-mapkit` with the branch `main`. The target of the app then needs two libraries: **FyreSwiftUI** from fyre-swiftui, which it has already, and **FyreMapKit** from this package. Register the maps before the engine starts:

```swift
import FyreMapKit
import FyreSwiftUI

let registry = FyreElementRegistry.standard()
registry.registerMaps()
let engine = FyreEngine(host: host, registry: registry)
```

A page can then show a map:

```vml
<Map style="frame(height: 300); mapStyle(.standard(elevation: .realistic))">
    <Marker latitude="52.52" longitude="13.40" systemImage="shippingbox" style="tint(.green)">Your order</Marker>
    <MapPolyline coordinates="[[52.52, 13.40], [52.51, 13.42]]" style="stroke(.blue, lineWidth: 4)" />
</Map>
```

When the page changes a place, its marker moves. A place that is not in the world, such as `latitude="152"`, is a mistake: this one marker is missing, and the console says why.

## What Stands on a Map

| Element | Attributes |
| --- | --- |
| `<Marker>` | `latitude`, `longitude`, and `systemImage`, `image` or `monogram` for what is in the balloon. Its content is the label |
| `<Annotation>` | `latitude`, `longitude`, `anchor`. Its children stand at the place, and those with `template="label"` below it |
| `<MapCircle>` | `latitude`, `longitude`, and `radius` in meters |
| `<MapPolyline>` | `coordinates`, a list of places, and `contourStyle="geodesic"` for the shortest way around the earth |
| `<MapPolygon>` | `coordinates` |
| `<UserAnnotation>` | `anchor` for its children. It shows where the user is, see below |

They have the modifiers of MapKit: `tint`, `foregroundStyle`, `stroke`, `strokeStyle`, `annotationTitles`, `annotationSubtitles` and `mapOverlayLevel`.

## The Part of the World

Without anything, a map shows all that stands on it. `initialPosition` says where it begins, and with `position` the page can also move it later. Until then, the user moves it freely.

```vml
<Map position="camera" position:latitude="48.8600" position:longitude="2.2920" position:distance="1500" position:heading="135" position:pitch="60"
     style="mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))">
    <Marker latitude="48.8621" longitude="2.2885" monogram="1" style="tint(.indigo)">Trocadéro</Marker>
    <Marker latitude="48.8584" longitude="2.2945" monogram="2" style="tint(.indigo)">Eiffel Tower</Marker>
    <MapPolyline coordinates="[[48.8621, 2.2885], [48.8606, 2.2910], [48.8592, 2.2932], [48.8584, 2.2945]]"
        style="stroke(.indigo, style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))" />
</Map>
```

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/walk-iphone-dark.jpg" />
    <img alt="A map of a city, seen from the side" src="docs/images/walk-iphone.jpg" width="30%" />
  </picture>
</p>

| `position` | Its parts |
| --- | --- |
| `automatic` | None. The map shows all that stands on it |
| `camera` | `latitude`, `longitude`, `distance` in meters, `heading`, `pitch` |
| `item` | `latitude`, `longitude`, `allowsAutomaticPitch` |
| `rect` | `x`, `y`, `width`, `height`, in map points |
| `region` | `latitude`, `longitude`, `latitudeDelta`, `longitudeDelta` |
| `userLocation` | `followsHeading`. It follows the user, see below. `userLocationFallback` is where the map stands otherwise, with the same parts: `userLocationFallback="region"`, `userLocationFallback:latitude="52.52"` and so on |

- `bounds:latitude`, `bounds:longitude`, `bounds:latitudeDelta` and `bounds:longitudeDelta` keep the user in a part of the world, and `bounds:minimumDistance` and `bounds:maximumDistance` limit the zoom.
- `interactionModes="pan,zoom"` says what people can do: `all`, `pan`, `pitch`, `rotate`, `zoom`.
- `onMapCameraChange` sends an event when the map stands still, with the `camera` and the `region` that it shows. With `frequency: .continuous`, it also comes on the way.

## What the User Chooses

With `selection`, the user can choose what has a `tag`. Such a map is a form control, as a `<List>` with a `selection` is, and `value` is an alias of `selection`. The page hears `change`, and writes the tag into the attribute if it agrees:

```vml
<Map selection="shop">
    <Marker latitude="52.52" longitude="13.40" tag="shop">Shop</Marker>
    <Marker latitude="52.50" longitude="13.45" tag="depot">Depot</Marker>
</Map>
```

## Controls

`mapControls` takes them from a template: `<MapCompass>`, `<MapUserLocationButton>`, `<MapScaleView>` and `<MapPitchToggle>`, on a Mac also `<MapZoomStepper>` and `<MapPitchSlider>`, and on an Apple Watch `<MapLocationCompass>`.

```vml
<Map style="mapControls(content: :controls)">
    <MapCompass template="controls" />
</Map>
```

A control can also stand outside of its map. Then both have the same `scope`, and an element around them has it in a style: `mapScope("orders")`.

## Where the User Is

A map only shows where the user is if the app has `FyreLocation`, because the page could then find out the place: it knows what is in the middle of the map. With it, the page can also ask for the location itself ([how](https://github.com/fyre-project/fyre-swiftui/blob/main/Sources/FyreSwiftUI/FyreSwiftUI.docc/CallsFromAPage.md)).

Without it, `<UserAnnotation>`, `<MapUserLocationButton>` and `<MapLocationCompass>` show nothing, and a map with `position="userLocation"` stands at its fallback. The console says so. If the app registers or unregisters the capability later, the map follows.

## Limits

- **A map has at most 8,192 pixels on a side,** and in all as many as an 8K screen. A larger one can end the app, which depends on the chip. If a page asks for that, its place stays as large, and the map in the middle of it gets as much as it can have.
- **A page cannot write what needs code:** `MapReader`, and the places that Apple Maps knows, such as `mapItemDetailSheet` and `<LookAroundPreview>`.

## Versions

The library follows Fyre SwiftUI: Swift 6.4 (Xcode 27) or later, and version 26 or later of iOS, iPadOS, macOS, tvOS, watchOS and visionOS. Nothing is released yet, and every change on `main` can break your code.

## Links

- [Fyre SwiftUI](https://github.com/fyre-project/fyre-swiftui): the client, with its [Discussions](https://github.com/fyre-project/fyre-swiftui/discussions) for questions and ideas
- [Write an Add-on Library](https://github.com/fyre-project/fyre-swiftui/blob/main/Sources/FyreSwiftUI/FyreSwiftUI.docc/WritingALibrary.md): how to make one for another framework
- [AGENTS.md](AGENTS.md): the rules for the code
