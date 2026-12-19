# iOS and iPadOS (SwiftUI + Xcode) development workflow

This is the workstation workflow for building and testing native iOS and iPadOS apps with Xcode, SwiftUI, PencilKit, and the iOS Simulator on Apple Silicon macOS, using `aca/aca-notes` (an iPadOS page-based handwritten note-taking companion for `aca-manager`) as the concrete reference.

| tool or component | version | source | use |
| --- | --- | --- | --- |
| Xcode | 27.2 (`27B52`) | App Store / Apple Developer | iOS/iPadOS IDE, `xcodebuild`, Interface Builder, Asset Catalogs |
| Swift | 6.4.2 (`swiftlang-6.4.2.1.9`) | Xcode toolchain | Native SwiftUI, PencilKit, PDFKit, QuickLook development |
| iOS SDK | 27.2 (`iphoneos27.2`) | Xcode | On-device iPhone/iPad builds |
| iOS Simulator SDK | 27.2 (`iphonesimulator27.2`) | Xcode | Headless and GUI simulator builds & `XCTest` runs |

## Project & simulator build / test commands

Build for the generic iOS Simulator without requiring a signing team:

```bash
cd /Users/brucekomike/Workspace/aca/aca-notes
xcodebuild \
  -project AcaNotes.xcodeproj \
  -scheme AcaNotes \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath build \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
  build
```

List available iPad simulators and run `XCTest` against a specific simulator ID:

```bash
xcrun simctl list devices available iPad
xcodebuild \
  -project AcaNotes.xcodeproj \
  -scheme AcaNotes \
  -sdk iphonesimulator \
  -destination 'platform=iOS Simulator,id=<SIMULATOR_UDID>' \
  -derivedDataPath build \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
  test
```

## Workstation & iPadOS implementation notes

- **Run `xcodebuild` and `simctl` outside restrictive sandboxes:** SwiftUI macros (`@State`, `@Observable`) invoke `swift-plugin-server`, and `simctl` / `xcodebuild test` communicate with `CoreSimulatorService`. Both fail if subprocesses or Mach services are sandbox-blocked.
- **iCloud Drive folder access without a paid team ID:** Use `UIDocumentPickerViewController(forOpeningContentTypes: [.folder])` paired with security-scoped bookmarks (`URL.bookmarkData(options: .minimalBookmark)`) and `NSFileCoordinator` for atomic reads/writes. This works on both Simulator and device without needing an App Store iCloud container identifier.
- **Swift concurrency & `deinit`:** For `@MainActor` `ObservableObject` stores that hold a security-scoped URL, store the active URL in a `nonisolated(unsafe)` property if `stopAccessingSecurityScopedResource()` is called in `deinit`.
- **`XCTest` `TEST_HOST` setting:** When authoring `.xcodeproj` test targets manually, set `TEST_HOST = "$(BUILT_PRODUCTS_DIR)/<AppName>.app/<AppName>"` so `build-for-testing` and `test` resolve the host binary cleanly.
- **Fixed-size PencilKit canvas (iPadOS):** Pin a `PKCanvasView` (`isScrollEnabled = false`, `drawingPolicy = .pencilOnly` by default) to an explicit page `CGRect` inside a zooming/panning `UIScrollView` so fingers pan/zoom while Apple Pencil draws within fixed page bounds.

## inspect versions and paths

```bash
xcode-select -p
xcodebuild -version
swift --version | head -n 2
xcodebuild -showsdks | grep -E "iphoneos|iphonesimulator"
```
