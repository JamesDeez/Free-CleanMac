# Changelog

All notable changes and development milestones for **Free CleanMac** are documented in this file.

## [v1.2.0] - 2026-12-13
### Added
- **Battery & Energy Breakdown Drawer**:
  - Clicking the **Battery** card in the Menu Bar popover smoothly glides out an anchored Tahoe Liquid Glass **Battery & Energy** panel to the left (phase-synced with the 9-color morphing backdrop and seamlessly swapping with the Network Speed Test drawer).
  - Reads live **AppleSmartBattery** hardware telemetry via `IOKit` (real system power draw in Watts, remaining Watt-hours, battery health %, and cycle count).
  - Groups running app helper processes into parent applications (e.g., Chrome Helpers → Google Chrome), ranks top energy consumers by active share & estimated **Watts**, converts each app's draw into **estimated battery hours/minutes of runtime cost**, and provides one-click **Quit** buttons for power-hungry apps.
- Expanded verification test suite to **15 passing unit tests**.

## [v1.1.0] - 2026-12-11
### Added
- **Real-Time Live Shield Dome**:
  - Added `LiveDirectoryWatcher` watching `~/Downloads` and `~/Desktop` in real time (`DispatchSource`), ignoring in-progress browser downloads (`.crdownload`, `.download`, `.part`) and auto-scanning every newly completed file the moment it lands.
  - Added **Real-Time App Launch Signature Verification** (`NSWorkspace.didLaunchApplicationNotification` + `/usr/bin/codesign --verify --strict`) to audit apps as they open.
  - Added background **Fileless Script Process Guard** monitoring running processes for malicious in-memory command lines.
  - Added **Auto-Quarantine Critical Threats** toggle (automatically locks Critical detections into the AES-256 Quarantine Vault and sends a native macOS notification banner), a real-time **Live Activity** feed in Protection, and a **Shield On** badge in the Menu Bar popover.
- Expanded verification test suite to **14 passing unit tests**.

## [v1.0.0] - 2026-12-11
### Added
- **Admin Elevation for Protected Apps**: Automatic native macOS Administrator Password / Touch ID fallback in `SafetyGuard` & `AppUninstallerService` when uninstalling `root`-owned or Mac App Store apps in `/Applications`, plus graceful quit of running apps prior to removal.
- **Full 9-Color Spectrum Theme**: Assigned distinct jewel-toned colors across all 9 main window pages (`Coral Flame` → `Sunset Tangerine` → `Solar Marigold` → `Mint Leaf` → `Lagoon Teal` → `Cerulean Sky` → `Electric Indigo` → `Orchid Pulse` → `Magenta Rose`), lowered translucent backdrop opacity for stronger Tahoe glass refraction, and added a continuously morphing phase-synced 9-color gradient (`SpectrumGlassBackdrop`) to the Menu Bar popover and Network drawer.
- **GitHub Repository Documentation & CI**: Added comprehensive `README.md`, `LICENSE` (MIT), `SECURITY.md`, `CONTRIBUTING.md`, issue templates, and macOS GitHub Actions CI workflow.

## [v0.5.0] - 2026-12-10
### Added
- **Local Protection & Endpoint Security Suite (`Protection` tab)**:
  - **Malware & Heuristic Scanner**: SHA-256 signature scanning (including EICAR test file generator & custom IoCs), Shannon entropy Mach-O packer analysis, static script threat heuristics, `/usr/bin/codesign` integrity checks, and fileless in-memory script process inspection.
  - **AES-256-GCM Quarantine Vault & 3-Pass Secure File Shredder**: Keychain-backed encrypted quarantine with one-click Restore or Shred, plus multi-pass cryptographic file erasure.
  - **Ransomware Defense & Integrity**: Live `DispatchSource` Honeypot canary files with `lsof` writer detection, File Integrity Monitoring (FIM) SHA-256 baselines, and Local Rollback Snapshots.
  - **Network EDR, Hardening, DLP & Local Vault**: Active process sockets (`lsof`), ARP table & duplicate-MAC spoofing audit, DNS resolver viewer, USB mount auto-scan watcher, emergency Wi-Fi cut-off, macOS SIP/Gatekeeper/FileVault/Firewall/XProtect posture audit, opt-in Clipboard Sensitive-Data Guard (Luhn + API tokens + PEM keys), DLP folder scanner, and AES-256-GCM + Keychain local password generator & vault.
- Expanded standalone verification suite to **13 passing unit tests**.

## [v0.4.0] - 2026-12-10
### Added
- **Native AppKit Menu Bar Popover & Anchored Network Speed Test Drawer**:
  - Replaced rigid SwiftUI `MenuBarExtra` with a custom `NSStatusItem` + borderless Tahoe Liquid Glass `NSPanel` pinned to the top-right screen edge.
  - Added silky horizontal slide-and-fade entrance/exit animations (`0.46s` open, `0.22s` close) for both the main Menu Bar panel and the side-by-side **Network** panel without shifting the main popover.
  - Built native Wi-Fi speed test powered by Apple's `/usr/bin/networkQuality` with live Download/Upload sparklines, `CoreWLAN` security rating, and an animated 38-segment radial speedometer gauge with instant Stop cancellation.
- **Directional Vertical Hero Carousel**: Added direction-aware vertical sliding hero transitions and sliding `matchedGeometryEffect` sidebar selection capsule.

## [v0.3.0] - 2026-12-10
### Added
- **macOS 26 Tahoe Liquid Glass Redesign**:
  - Replaced opaque backgrounds with behind-window frosted glass (`NSVisualEffectView` + forced Dark Aqua appearance) and native macOS 26 `.glassEffect(.clear.interactive())` surfaces.
  - Built 2-column flagship `ModuleHeroStage` with sculpted 3D Liquid Glass hero emblems and floating bottom-center glossy `Scan` orb.
  - Eliminated SwiftUI `.buttonStyle(.plain)` hit-test deadzones across all sidebar rows, cards, and glass pills.

## [v0.2.0] - 2026-12-10
### Added
- **Core macOS Scanners & System Telemetry (`CleanMacCore`)**:
  - `SystemJunkScanner` for user caches, browser caches, developer caches (Xcode, Homebrew, npm, pip, Cargo, SwiftPM, etc.), logs, crash dumps, and Trash.
  - `SpaceLensScanner` & `LargeFilesScanner` for recursive directory sizing and oversized/old file discovery.
  - `AppUninstallerService` for `.app` bundle inspection, `~/Library` leftover discovery, and App Reset.
  - `LaunchAgentsService`, `MaintenanceService`, and `SystemMetricsCollector` (Mach CPU/RAM/Pressure, IOKit battery & time remaining, disk, external drives, and top processes).

## [v0.1.0] - 2026-12-10
### Added
- Initial Swift Package Manager architecture (`CleanMacCore`, `CleanMac`, `CleanMacTests`), domain models (`Models.swift`), and ironclad `SafetyGuard` (protected system/user path blocklist, symlink-safe disk sizing, and Trash-by-default cleanup engine).
