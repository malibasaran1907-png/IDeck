# Known Limitations — iDeck Milestone 1

This document transparently lists all current limitations of Milestone 1 so there are no false claims about unimplemented functionality.

## 1. Compilation & Test Execution Pending macOS/Xcode Verification

- Milestone 1 was authored on a **Windows** host without `xcodebuild`, the iOS SDK, or an iOS Simulator installed.
- Static verification (Swift syntax/brace checks, iOS 16 API availability audit, `.pbxproj` integrity audit, and No-JIT token scan) was performed locally via automated Python checks, **but actual `xcodebuild` compilation and `XCTest` execution have NOT been run yet** and must be verified on macOS with Xcode 15+.

## 2. Placeholder Emulation Runtimes (No Fake Emulation)

- Only **`NativeRuntime`** (powering the bundled AOT-compiled **`iDeck Demo`**) can launch and execute gameplay in Milestone 1.
- **`DOSRuntime`**, **`RetroRuntime`**, and **`AdventureRuntime`** are **intentional architectural placeholders**:
  - They validate No-JIT interpreter-only policy registration, file-extension cataloging, sandboxed storage, and honest compatibility reporting.
  - Attempting to launch a game assigned to them cleanly reports `.runtimeNotReady` / throws `RuntimeError.runtimeNotYetImplemented`.
  - Pure-interpreter emulation cores will be integrated in subsequent milestones, strictly without JIT.

## 3. SwiftData vs. iOS 16.0 Deployment Target

- Apple's **`SwiftData`** framework requires **iOS 17.0+**, while iDeck's minimum deployment target is **iOS 16.0**.
- To guarantee clean compilation on iOS 16.0 while delivering real SwiftData persistence:
  - Devices running **iOS 17.0+** automatically use `SwiftDataGameStore` (`@Model` / `ModelContainer` / `ModelContext`).
  - Devices running **iOS 16.0–16.7** automatically use `JSONGamePersistenceStore` inside the sandboxed `Application Support/iDeck/Metadata/` directory.
  - Future migrations between iOS 16 JSON records and iOS 17 SwiftData records upon OS upgrade are not yet automated.

## 4. Controller Focus Navigation Scope

- SwiftUI's built-in `.focusable()` modifier on iOS requires iOS 17.0+.
- Milestone 1 provides `GamingFocusCoordinator` (iOS 16.0+) for controller navigation across tabs (`LB`/`RB`), Home and Library game cards (`D-Pad` / `Left Stick`), opening details (`A`), going back (`B`), toggling favorites (`Y`), and opening the importer (`X` in Library).
- Fine-grained controller focus stepping through individual sliders/toggles inside Settings screens currently relies on touch input and will be expanded in Milestone 2.

## 5. Audio, Artwork & Assets

- `iDeck Demo` uses haptics and visual effects; synthesized Sound Effects / background music (`AVFoundation`) and UI navigation click audio hooks are stubbed through `AppSettings` volume controls for expansion in Milestone 2.
- Custom user cover artwork import UI is supported at the `ArtworkCacheService` layer, while games without custom images display procedural SteamOS-style cover artwork.
- `AppIcon.appiconset` contains a valid Xcode 15+ single-size `1024x1024` manifest slot awaiting final raster app icon PNG artwork.

## 6. Single-File Import Size Cap

- `GameImportService` enforces a conservative `256 MB` single-file cap in Milestone 1 to protect older low-memory iPhones during sandbox copy and SHA-256 verification. Multi-file / folder-based DOS game bundles will be added alongside `DOSRuntime` integration.
