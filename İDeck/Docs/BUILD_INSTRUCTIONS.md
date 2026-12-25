# iDeck Build Instructions (macOS + Xcode)

## Prerequisites

- **macOS** 14.0 (Sonoma) or later
- **Xcode** 15.0 or later (includes iOS 17/18 SDK with iOS 16.0 deployment target support and `SwiftData`)
- Optional: Apple Developer account (required for App Store upload; a free Personal Team or paid team works for independently signed IPA testing on physical iPhones)

> **Important Note on Build Verification:**  
> Milestone 1 source files, Xcode project (`iDeck.xcodeproj`), schemes, and configurations were authored on a Windows workstation where macOS and Xcode (`xcodebuild`) are unavailable. **Before releasing or claiming a compiled binary, open `iDeck.xcodeproj` in Xcode on macOS and run the Build and Test commands below.**

## 1. Opening the Project in Xcode

1. Clone or copy this repository to a Mac.
2. Open `iDeck.xcodeproj` in Xcode.
3. Select the **`iDeck`** target → **Signing & Capabilities**.
4. Choose your **Team** (leave *Automatically manage signing* enabled).
5. Ensure no JIT or private entitlements are added (none are required).

*(Optional)* If you use [XcodeGen](https://github.com/yonaskolb/XcodeGen), a matching `project.yml` is also included at the repository root.

## 2. Build Configurations & Schemes

iDeck ships with three build configurations backed by `Configs/*.xcconfig`:

| Configuration | `.xcconfig` File | Bundle Identifier | Purpose |
| :--- | :--- | :--- | :--- |
| `Debug` | `Configs/Debug.xcconfig` | `com.ideck.gaming.debug` | Local development on Simulator or iPhone |
| `Release-AppStore` | `Configs/AppStore.xcconfig` | `com.ideck.gaming.appstore` | App Store Connect archive & submission |
| `Release-IPA` | `Configs/IndependentIPA.xcconfig` | `com.ideck.gaming.ipa` | Independently signed IPA (Ad-Hoc / Development / Personal Team) |

Shared schemes in `iDeck.xcodeproj/xcshareddata/xcschemes/`:

- **`iDeck`**: Default development & unit test scheme (`Debug`).
- **`iDeck-AppStore`**: Archiving scheme using `Release-AppStore`.
- **`iDeck-IPA`**: Archiving scheme using `Release-IPA`.

## 3. Command-Line Build & Test (`xcodebuild`)

### Build for Baseline iPhone 13 (Simulator or Connected Physical Device)
```bash
# iOS Simulator (iPhone 13 baseline profile)
xcodebuild \
  -project iDeck.xcodeproj \
  -scheme iDeck \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 13' \
  build

# Connected physical iPhone 13 (replace <UDID> from `xcrun devicectl list devices`)
xcodebuild \
  -project iDeck.xcodeproj \
  -scheme iDeck \
  -configuration Debug \
  -destination 'platform=iOS,id=<IPHONE_13_UDID>' \
  build
```

### Build for iPad Air M5 (Simulator or Connected Physical Device)
```bash
# iPadOS Simulator (universal bundle)
xcodebuild \
  -project iDeck.xcodeproj \
  -scheme iDeck \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPad Air 11-inch (M2)' \
  build

# Connected physical iPad Air M5 (replace <UDID> from `xcrun devicectl list devices`)
xcodebuild \
  -project iDeck.xcodeproj \
  -scheme iDeck \
  -configuration Debug \
  -destination 'platform=iOS,id=<IPAD_AIR_M5_UDID>' \
  build
```

### Run Unit Tests (`iDeckTests`) on Both iPhone & iPad Destinations
```bash
xcodebuild \
  -project iDeck.xcodeproj \
  -scheme iDeck \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPhone 13' \
  test

xcodebuild \
  -project iDeck.xcodeproj \
  -scheme iDeck \
  -configuration Debug \
  -destination 'platform=iOS Simulator,name=iPad Air 11-inch (M2)' \
  test
```

See [DEVICE_TESTING_MATRIX.md](DEVICE_TESTING_MATRIX.md) for the full physical device checklist covering adaptive layouts, Bluetooth controllers, independent local saves, pure-interpreter benchmarking, memory pressure, and thermal testing on **iPhone 13** and **iPad Air M5**.

### Archive for App Store Distribution
```bash
xcodebuild \
  -project iDeck.xcodeproj \
  -scheme iDeck-AppStore \
  -configuration Release-AppStore \
  -destination 'generic/platform=iOS' \
  -archivePath build/iDeck-AppStore.xcarchive \
  archive
```

### Archive & Export Independently Signed IPA
```bash
xcodebuild \
  -project iDeck.xcodeproj \
  -scheme iDeck-IPA \
  -configuration Release-IPA \
  -destination 'generic/platform=iOS' \
  -archivePath build/iDeck-IPA.xcarchive \
  archive
```
Then export the `.xcarchive` via Xcode Organizer (**Distribute App → Custom → Ad Hoc / Development / Debugging**) to produce a signed `iDeck.ipa`.

## 4. Testing with a Hardware Controller

- Connect an Xbox Wireless Controller, PlayStation DualSense / DualShock 4, or MFi controller via Bluetooth (or Lightning / USB-C) to your iPhone.
- Launch **iDeck** and navigate Gaming Mode using `D-Pad / Left Stick`, `A / Cross` (Confirm), `B / Circle` (Back), `Y / Triangle` (Favorite), `LB / RB` (Switch Tabs), and `Menu / Options` (Pause during `iDeck Demo`).
- Open the **Controllers** tab to verify live analog stick, trigger, and button telemetry.
