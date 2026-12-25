# iDeck No-JIT Security Policy

**Policy Version:** `1.0.0`  
**Enforcement Module:** `iDeck/Security/NoJITPolicy.swift`

## 1. Mandatory Prohibitions

iDeck is architected to comply with stock iOS code-signing, App Store Review Guidelines, and independently signed IPA requirements without requiring a jailbreak or external tether tools.

The following technologies and patterns are **strictly prohibited** across all first-party code, third-party dependencies, and future emulator cores on **every Apple device class** — including baseline iPhones (such as iPhone 13) and high-performance Apple Silicon iPads (such as iPad Air M5). Higher CPU/GPU/RAM headroom on iPad NEVER makes JIT permissible:

1. **JIT Compilation**: No dynamic recompilers (dynarecs), LLVM JIT, or bytecode-to-ARM64 JIT engines.
2. **`MAP_JIT` Memory Mapping**: No `mmap(..., MAP_JIT)` calls or `com.apple.security.cs.allow-jit` entitlements.
3. **Dynamic Executable Memory (W^X Violations)**: No writable+executable memory pages or runtime `mprotect(..., PROT_EXEC)` transitions.
4. **External JIT Enablers**: No reliance on debugger-attach workflows, AltJIT, SideJIT, or tether utilities.
5. **Jailbreak-Only APIs**: Must run unmodified on stock, non-jailbroken iOS 16.0+.
6. **Private / Undocumented iOS APIs**: Strictly public Apple SDK frameworks only.
7. **Downloaded Executable Plugins**: No fetching `.dylib`, `.framework`, `.xcframework`, or binary cores at runtime.
8. **Runtime-Generated Machine Code**: All emulation must operate as pure data interpreters.
9. **Unsigned Executable Code**: Imported user files are validated and treated exclusively as inert data.

## 2. Permitted Execution Models

| Model | Allowed? | Examples |
| :--- | :---: | :--- |
| Ahead-of-Time (AOT) Native Compiled Code | **YES** | Swift, SwiftUI, SpriteKit, Metal shaders compiled inside the signed app bundle (`NativeRuntime`, `iDeck Demo`) |
| Pure Interpreter Execution | **YES** | Future C/C++/Swift pure-interpreter emulation cores (`DOSRuntime`, `RetroRuntime`, `AdventureRuntime`) |
| JIT / Dynamic Recompilation | **NEVER** | Prohibited unconditionally |
| Silent JIT Fallback | **NEVER** | If an interpreter is unavailable, iDeck reports `.runtimeNotReady` or `.incompatible` and refuses launch |

## 3. Runtime & Dependency Auditing

- Every `GameRuntime` implementation must declare a `RuntimeAuditDescriptor`.
- `RuntimeRegistry.register(_:)` invokes `NoJITPolicy.enforceCompliance(for:)` before registering any runtime.
- Any runtime declaring `requiresJIT = true`, `usesDynamicExecutableMemory = true`, `usesPrivateAPIs = true`, `requiresJailbreak = true`, `downloadsExecutableCode = true`, `allowsSilentJITFallback = true`, or a prohibited `RuntimeExecutionMode` is immediately rejected with `NoJITPolicyError`.
- `GameSessionManager.launch(game:masterVolume:)` re-runs `NoJITPolicy.enforceCompliance` immediately prior to every game launch.

## 4. Imported File Validation

`GameImportService` enforces `NoJITPolicy.validateImportedFile(fileName:headerBytes:)` before copying any user-selected file into `Documents/Games/`:

- Blocks executable extensions: `.dylib`, `.so`, `.dll`, `.framework`, `.xcframework`, `.app`, `.ipa`, `.pkg`, `.dmg`, `.deb`, `.exe`, `.msi`, `.sh`, `.command`, `.plist`, `.mobileprovision`, `.o`, `.a`, `.bc`, `.wasm`.
- Inspects header bytes and blocks **Mach-O 32/64-bit** (`0xFEEDFACE`, `0xCEFAEDFE`, `0xFEEDFACF`, `0xCFFAEDFE`), **Universal Fat Mach-O** (`0xCAFEBABE`, `0xBEBAFECA`), **ELF** (`0x7F 45 4C 46`), **PE/MZ** (`0x4D 5A`), and script shebangs (`#!`).
- Copies approved files strictly inside the app sandbox with path-traversal protection and computes streaming SHA-256 digests.

## 5. Audited Milestone 1 Frameworks

All frameworks linked in Milestone 1 are public Apple SDK frameworks:

- `SwiftUI`
- `SpriteKit`
- `Metal` & `MetalKit`
- `GameController`
- `SwiftData` (weak-linked / runtime-gated `@available(iOS 17.0, *)`)
- `CryptoKit`
- `UniformTypeIdentifiers`
- `ImageIO` / `UIKit` / `Foundation` / `Combine`
