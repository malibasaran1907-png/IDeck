# iDeck — Universal iOS & iPadOS Gaming Environment (Milestone 1)

**iDeck** is a universal SteamOS-inspired local gaming environment built natively for **iPhone** (baseline target: **iPhone 13 / A15 Bionic**) and **iPad** (high-performance target: **iPad Air M5 / Apple M5**) using one shared codebase and one universal bundle powered by **Swift**, **SwiftUI**, **SpriteKit**, **Metal**, **GameController**, and **SwiftData** (with an automatic iOS 16 sandboxed persistence fallback).

## Core Principles

- **Universal iPhone & iPad Adaptive Gaming Mode**: Compact iPhone Gaming Mode (`NavigationStack`) and Full-Screen iPad Gaming Mode (`NavigationSplitView` with collapsible sidebar canvas), supporting both landscape and portrait orientations.
- **ARM64 Native & Offline-First**: Runs entirely locally without requiring an internet connection; game saves remain local and independent on each device (no cloud sync).
- **Strictly No-JIT on Every Device**: Zero JIT compilation, zero `MAP_JIT`, zero dynamic executable memory, zero private iOS APIs, zero jailbreak requirements, and zero downloaded executable plugins — enforced equally on iPhone 13 and iPad Air M5 by `NoJITPolicy`.
- **Per-Device Pure-Interpreter Benchmarking & Thermal/Memory Telemetry**: Built-in pure-interpreter microbenchmark (`InterpreterBenchmarkService`) and thermal/memory warning diagnostics (`PerformanceService`) to evaluate iPhone 13 and iPad Air M5 separately.
- **Dual Distribution Ready**: Preconfigured `.xcconfig` profiles and Xcode schemes for both **App Store** and **Independently Signed IPA** builds.
- **Playable Native Demonstration**: Includes **`iDeck Demo`**, an original ahead-of-time compiled 2D SpriteKit platformer with Bluetooth controller + adaptive touch controls, collectibles, waves, pause menu, and local save persistence.

## Project Structure

```text
iDeck/
├── App/          # SwiftUI entry point, AppEnvironment DI container, RootGamingView
├── UI/           # SteamOS Gaming Mode screens, Metal backdrop, reusable components
├── Models/       # GameRecord, GamePlatform, CompatibilityStatus, ControllerProfile, AppSettings
├── Services/     # GameLibraryService, GameImportService, CompatibilityService, GameSessionManager, SaveStateService, PerformanceService, ArtworkCacheService
├── Runtime/      # GameRuntime protocol, RuntimeRegistry, NativeRuntime, placeholder runtimes, iDeck Demo
├── Controllers/  # ControllerService (GameController) & GamingFocusCoordinator
├── Storage/      # SandboxStorageManager, GamePersistenceStore, SwiftDataGameStore (iOS 17+)
├── Security/     # NoJITPolicy enforcement & binary/runtime auditor
├── Resources/    # Info.plist, PrivacyInfo.xcprivacy, Shaders.metal, Assets.xcassets
└── Tests/        # XCTest unit test suite for core services and security policy
Configs/          # Debug, Base, AppStore, and IndependentIPA .xcconfig files
Docs/             # Build instructions, No-JIT security policy, Known limitations
iDeck.xcodeproj/  # Complete Xcode project with App & Unit Test targets and schemes
```

## Documentation

- [Build Instructions](Docs/BUILD_INSTRUCTIONS.md)
- [Universal Device Testing Matrix (iPhone 13 & iPad Air M5)](Docs/DEVICE_TESTING_MATRIX.md)
- [No-JIT Security Policy](Docs/NO_JIT_SECURITY_POLICY.md)
- [Known Limitations (Milestone 1)](Docs/KNOWN_LIMITATIONS.md)
