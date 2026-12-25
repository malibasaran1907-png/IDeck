# iDeck Universal Device Testing Matrix

iDeck ships as **one shared codebase and one universal iOS/iPadOS application bundle** (`TARGETED_DEVICE_FAMILY = 1,2`), validated against two physical Apple reference devices:

| Role | Physical Device | SoC | Target Adaptive Shell | No-JIT Policy |
| :--- | :--- | :--- | :--- | :--- |
| **Baseline Compatibility Device** | **iPhone 13** | Apple A15 Bionic | Compact Gaming Mode (`NavigationStack`) | **Strictly Enforced (No JIT)** |
| **Higher-Performance Testing Device** | **iPad Air M5** | Apple M5 | Full-Screen Gaming Mode (`NavigationSplitView` + Full-Screen Canvas) | **Strictly Enforced (No JIT)** |

---

## 1. Build Verification Checklist

- [ ] **iPhone 13**: Build & deploy scheme `iDeck` (`Debug`) and `iDeck-IPA` (`Release-IPA`) directly to physical iPhone 13 via Xcode.
- [ ] **iPad Air M5**: Build & deploy the exact same universal bundle directly to physical iPad Air M5 via Xcode.
- [ ] Confirm **zero JIT entitlements**, zero `MAP_JIT` calls, zero private APIs, and zero CloudKit sync entitlements in both signed archives.

## 2. Adaptive Layout Testing Checklist

### iPhone 13 (Compact Gaming Mode — `NavigationStack`)
- [ ] Portrait (`390×844`): Bottom tab bar visible, `NavigationStack` pushes `GameDetailView` cleanly, hero & detail metadata chips do not clip.
- [ ] Landscape (`844×390`): Bottom controller hint bar appears, horizontal collections scroll smoothly, `iDeck Demo` touch buttons remain reachable inside safe areas.

### iPad Air M5 (Full-Screen Gaming Mode — `NavigationSplitView`)
- [ ] Landscape & Portrait Full-Screen: Persistent SteamOS-inspired left sidebar (`NavigationSplitView`) with live device tier & No-JIT shield.
- [ ] Full-Screen Canvas Toggle: Clicking **Full-Screen Canvas** collapses sidebar (`.detailOnly`) for edge-to-edge Gaming Mode; clicking **Show Sidebar** restores `.all`.
- [ ] Multitasking / Slide Over: Resizing iDeck into compact width automatically transitions from `NavigationSplitView` to compact `NavigationStack` without losing state.

## 3. Bluetooth Controller Testing Checklist

Run on **both iPhone 13 and iPad Air M5** separately:
- [ ] Pair Bluetooth controller (Xbox Wireless, PlayStation DualSense/DualShock, or MFi) in iOS/iPadOS Settings.
- [ ] Open **Controllers** tab → verify device name, category, battery level, and supported buttons appear.
- [ ] Verify live input tester reacts smoothly to Left/Right sticks, D-Pad, L2/R2 triggers, and A/B/X/Y/LB/RB/Menu buttons.
- [ ] Verify `LB`/`RB` switch tabs, `D-Pad` moves cover focus, `A` opens `GameDetailView`, `B` navigates back, `Y` toggles Favorite.
- [ ] Launch **`iDeck Demo`** → play with controller, toggle Pause with `Menu`, disconnect controller mid-session and confirm on-screen Touch Controls appear automatically.

## 4. Independent Local Saves Verification

- [ ] Play `iDeck Demo` on **iPhone 13** and tap **Save Progress** → verify save slot appears in `GameDetailView` with "Local Device Only".
- [ ] Play `iDeck Demo` on **iPad Air M5** → verify saves remain completely local and independent from iPhone 13 (no cross-device iCloud sync).

## 5. Separate Pure-Interpreter Benchmarks (No JIT)

Open **Settings → Pure-Interpreter Device Benchmark (No JIT)** and tap **Run Interpreter Benchmark** three times on each physical device (under `Nominal` thermal state, Low Power Mode OFF):

| Device | Run # | Interpreter Throughput (M ops/sec) | Software Raster 320×240 (FPS) | Thermal Before → After | Checksum |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **iPhone 13 (A15 Bionic)** | 1 | _record_ | _record_ | _record_ | _record_ |
| **iPhone 13 (A15 Bionic)** | 2 | _record_ | _record_ | _record_ | _record_ |
| **iPhone 13 (A15 Bionic)** | 3 | _record_ | _record_ | _record_ | _record_ |
| **iPad Air M5 (Apple M5)** | 1 | _record_ | _record_ | _record_ | _record_ |
| **iPad Air M5 (Apple M5)** | 2 | _record_ | _record_ | _record_ | _record_ |
| **iPad Air M5 (Apple M5)** | 3 | _record_ | _record_ | _record_ | _record_ |

## 6. Separate Memory Pressure & Thermal Behavior Tests

Run on **both iPhone 13 and iPad Air M5** separately:
- [ ] Tap **Settings → Test Memory Pressure Recovery** and confirm `Memory Warnings Observed` increments, artwork cache evicts cleanly, and UI remains responsive.
- [ ] Trigger Xcode **Debug → Simulate Memory Warning** while browsing Library and during an active `iDeck Demo` session; confirm zero crashes and immediate recovery.
- [ ] Run 5 minutes of `iDeck Demo` + back-to-back interpreter benchmarks while monitoring `Thermal State` in **Settings → Graphics, Metal & Thermal Telemetry** (and Xcode Energy/Memory Gauges):
  - Confirm `PerformanceService` steps down `effectiveGraphicsPreset` to `Performance (Battery)` and disables the ambient Metal backdrop if thermal state reaches `Serious` or `Low Power Mode` is enabled.
  - Record peak resident RAM (MB) separately for iPhone 13 (4 GB baseline) and iPad Air M5.
