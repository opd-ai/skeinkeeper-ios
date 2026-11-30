# Skeinkeeper

Skeinkeeper is a private, on-device yarn stash organizer for knitters and crocheters. It helps you keep track of what you own, plan projects around available yarn, and understand how your stash changes over time. Amounts and yardage are estimates entered by the user.

## Features

- Catalog skeins and leftovers with weight, fiber, color, amount, dye lot, brand, storage location, care notes, price, and photos; search and filter the stash.
- Organize projects, reserve yarn, plan estimated yardage, track progress and deadlines, and record yarn used when a project is finished.
- Explore remnants, compare or combine yarns, queue patterns, track tools, and keep a yarn wishlist.
- Review stash and usage insights, history, deadlines, and project progress; use row counting and printable or shareable yarn summaries.
- Import stash entries from CSV and export or back up data; optional iCloud sync, Home Screen widgets, and local reminders are included.
- Core stash data is stored on-device. Optional sync uses the user's iCloud account.

## Requirements

- Xcode 27.1 (the CI workflow pins this version).
- iOS 26.0 or later for the app and its widget extension.
- Swift Package Manager dependencies: none. CocoaPods dependencies: none.

## Setup

```sh
git clone https://github.com/opd-ai/skeinkeeper-ios.git
cd skeinkeeper-ios
open Untitled3.xcodeproj
```

In Xcode, select the `Untitled3` scheme and an iOS 26-or-later simulator. Resolve packages with **File > Packages > Resolve Package Versions**, or run:

```sh
xcodebuild -resolvePackageDependencies \
  -project Untitled3.xcodeproj \
  -scheme Untitled3
```

There are no external packages to fetch at present.

## Build, run, and test

The command-line examples use an iPhone 17 simulator. Replace its name with a simulator installed in your Xcode if needed; list available devices with `xcrun simctl list devices available`.

Build for the simulator:

```sh
xcodebuild \
  -project Untitled3.xcodeproj \
  -scheme Untitled3 \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest' \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build
```

Boot the simulator, install the built app, and launch it:

```sh
xcrun simctl boot 'iPhone 17'
xcrun simctl bootstatus 'iPhone 17' -b
xcrun simctl install booted build/DerivedData/Build/Products/Debug-iphonesimulator/Untitled3.app
xcrun simctl launch booted com.organizationName.Untitled3
```

Run the unit and UI test targets:

```sh
xcodebuild \
  -project Untitled3.xcodeproj \
  -scheme Untitled3 \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 17,OS=latest' \
  -derivedDataPath build/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  test
```

## CI and delivery

The CI workflow builds, tests, boots a simulator, launches the app, and saves launch evidence on pushes and pull requests to `main`. The release workflow archives, signs, and uploads a tagged or manually triggered build to TestFlight. See [docs/CI-CD.md](docs/CI-CD.md) for workflow behavior, signing requirements, and GitHub Actions secrets.

## Project structure

- `Untitled3/` — SwiftUI application, data models and storage, app resources, and app entitlements.
- `StashWidget/` — WidgetKit extension and its entitlements.
- `Untitled3Tests/` — unit test target.
- `Untitled3UITests/` — UI and launch test targets.
- `Untitled3.xcodeproj/` — Xcode project and build configurations.
- `.github/workflows/` — CI and TestFlight delivery workflows.
- `docs/CI-CD.md` — CI/CD design and release setup.

## Contributing

Contributions should be submitted as pull requests. Please describe the change and include relevant test results.

## License

No license has been selected yet. This is a placeholder; do not assume permission to reuse or redistribute the project.
