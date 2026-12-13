# Free CleanMac

<p align="center">
  <strong>A free, open-source, 100% local macOS cleaner, storage visualizer, app uninstaller, live menu bar monitor, and local endpoint security toolkit — built natively in Swift & SwiftUI for macOS Tahoe Liquid Glass.</strong>
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/macOS-14%2B%20(Tahoe%2026%20Liquid%20Glass)-blue?style=flat-square">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-6-orange?style=flat-square">
  <img alt="License" src="https://img.shields.io/badge/License-MIT-green?style=flat-square">
  <img alt="Privacy" src="https://img.shields.io/badge/Telemetry-Zero%20%7C%20100%25%20Local-emerald?style=flat-square">
</p>

---

## Why Free CleanMac?

Most Mac cleaning and system-utility apps lock basic maintenance behind recurring subscriptions, bundle upsell banners, or phone home with telemetry. **Free CleanMac** is completely free, open-source, and runs **100% locally** on your Mac using native Apple frameworks (`SwiftUI`, `AppKit`, `CryptoKit`, `Security`, `IOKit`, `CoreWLAN`, and Darwin Mach APIs) — zero accounts, zero ads, zero paywalls, and zero cloud tracking.

---

## Design & User Interface

Free CleanMac is designed to feel completely native on **macOS Tahoe (macOS 26)** while remaining crisp on macOS 14+:

- **Native Tahoe Liquid Glass**: Uses real behind-window translucent vibrancy (`NSVisualEffectView` + Dark Aqua appearance) paired with macOS 26's native SwiftUI Liquid Glass APIs (`.glassEffect(.clear.interactive())` and `GlassEffectContainer`), so your desktop wallpaper softly refracts through every window and card.
- **9-Color Spectrum Main Window**: Each of the 9 sidebar pages transitions smoothly through its own dedicated translucent gradient and matching 3D glass hero emblem:
  1. **Smart Scan** — Coral Flame (`#FF5E62`)
  2. **System Junk** — Sunset Tangerine (`#FF9966`)
  3. **Protection** — Solar Marigold (`#FFC857`)
  4. **Space Lens** — Mint Leaf (`#52D681`)
  5. **Large & Old Files** — Lagoon Teal (`#2EC4B6`)
  6. **Uninstaller** — Cerulean Sky (`#3A86FF`)
  7. **Optimization** — Electric Indigo (`#6C5CE7`)
  8. **Maintenance** — Orchid Pulse (`#B565D8`)
  9. **System Monitor** — Magenta Rose (`#FF5D8F`)
- **Directional Vertical Hero Transitions**: Browsing down or up the sidebar glides the 3D Liquid Glass hero emblem and section content vertically in the exact direction you navigate, with a sliding active sidebar capsule (`matchedGeometryEffect`).
- **Top-Right Menu Bar Popover & Morphing Spectrum Glass**:
  - Custom AppKit `NSStatusItem` + borderless Tahoe glass `NSPanel` pinned cleanly to the top-right edge of your screen.
  - Smoothly slides and fades in from the right edge every time you click the menu bar icon, continuously breathing through all 9 spectrum colors in real time.
  - Clicking the **Wi-Fi** card (or **Test Speed**) glides out a standalone, phase-synced **Network & Speed Test** panel on the left — without shifting the main popover by a single pixel.

---

## Features

### 1. Cleanup & Maintenance
- **Smart Scan**: One-click checkup combining System Junk, Large Files, Startup LaunchAgents, and live Mac health.
- **System Junk**: Scans and safely cleans:
  - User app caches (automatically skipping sensitive Apple iCloud/sync/system caches)
  - Browser caches (Safari, Chrome, Arc, Brave, Edge, Firefox — without touching bookmarks, history, or passwords)
  - Developer caches (Xcode DerivedData & Previews, Homebrew, SwiftPM, npm, Yarn, pnpm, pip, uv, Cargo, CocoaPods, Gradle)
  - User logs, crash/diagnostic reports, and Trash
- **Maintenance Scripts**: One-click macOS maintenance actions — Flush DNS Cache (`dscacheutil`), Reset Quick Look Thumbnail Cache (`qlmanage`), Rebuild Launch Services (`lsregister`), Restart Finder/Dock, and Startup Disk APFS/S.M.A.R.T. Health inspection.

### 2. Storage & Applications
- **Space Lens**: Interactive proportional bubble storage map + sorted folder breakdown with breadcrumb drill-down, Finder reveal, and safe removal.
- **Large & Old Files**: Locate oversized videos, archives, `.dmg`/`.pkg` installers, and forgotten files filtered by minimum size (`10 MB` – `500 MB`), file type, and age.
- **App Uninstaller & App Reset**:
  - Scans `/Applications` and `~/Applications` along with hidden leftovers across `~/Library` (`Application Support`, `Caches`, `Preferences`, `Containers`, `Group Containers`, `Saved Application State`, `Logs`, `HTTPStorages`, `WebKit`, `LaunchAgents`).
  - Supports **Uninstall Completely** (with automatic macOS Administrator Password / Touch ID prompt fallback when removing `root`-owned or Mac App Store apps in `/Applications`) and **Reset App** (removes only leftovers while keeping the `.app` bundle).
  - Gently quits running apps before uninstalling.

### 3. Live Menu Bar Monitor & Network Speed Test
- **At-a-Glance Bento Cards**: Live **Mac Health** status, **Macintosh HD** free space (`Free Up`), **Memory Pressure %** (`Optimize`), **Battery % & Time Remaining** (`IOKit`), **CPU Load %**, **External Drives** (with one-click Eject), and **Wi-Fi** throughput.
- **Built-in Native Battery & Energy Drawer**:
  - Click the **Battery** card in the Menu Bar popover to slide out live **IOKit `AppleSmartBattery`** hardware power draw (`Watts`), battery health %, and cycle count.
  - Groups helper processes into their parent apps (e.g. browser renderers) and displays each top consumer's energy share, estimated **Watts**, and **estimated battery hours/minutes cost**, with one-click **Quit**.
- **Built-in Native Speed Test Drawer**:
  - Real `CoreWLAN` Wi-Fi security audit (`WPA3`, `WPA2`, etc.)
  - Live cumulative & real-time **Download** and **Upload** area sparklines
  - Animated **38-segment radial speedometer** powered by Apple's built-in `/usr/bin/networkQuality` (measuring real Download Mbps, Upload Mbps, and Responsiveness RPM with instant **Stop** cancellation)

### 4. Local Protection & Endpoint Security Suite
Free CleanMac includes a 4-pillar local security toolkit built strictly on real macOS APIs — no fake toggles:

| Pillar | Capabilities |
|---|---|
| **Live Shield Dome (Real-Time)** | Real-time `DispatchSource` watcher on `~/Downloads` & `~/Desktop` (auto-scans every finished download while ignoring partial `.crdownload`/`.download`/`.part` files), real-time **App Launch code-signature verification** (`NSWorkspace.didLaunchApplicationNotification`), background **fileless script process guard**, automatic **USB / External Drive Auto-Scan**, optional **Auto-Quarantine for Critical Threats**, native macOS alert notifications, and a live activity feed. |
| **Malware, Quarantine & Shredder** | SHA-256 signature engine (includes standard EICAR test file generator + custom SHA-256 IoC import), Shannon entropy packer detection on Mach-O binaries, static script threat heuristics (`curl \| sh`, base64 droppers, reverse shells, `osascript` phishing), `/usr/bin/codesign` tamper checks, live fileless script process scanning (`ps`), **AES-256-GCM + Keychain Encrypted Quarantine Vault** (with Restore & Shred), and a **3-Pass Secure File Shredder**. |
| **Ransomware & Integrity** | Real-time **Honeypot Decoy** watcher (`DispatchSourceFileSystemObject` + `lsof` writer lookup), **File Integrity Monitoring (FIM)** with SHA-256 baselines for `/etc/hosts`, shell profiles, SSH keys, and `LaunchAgents`, plus **Local Rollback Snapshots** for one-click folder recovery. |
| **Network EDR & USB Watch** | Active listening ports and outbound process sockets (`lsof`), local subnet **ARP table & duplicate-MAC ARP spoofing audit** (`arp -a`), DNS resolver inspection (`scutil --dns`), automatic **USB / External Drive Mount Auto-Scan** (`NSWorkspace.didMountNotification`), and one-click **Emergency Wi-Fi Isolation**. |
| **Hardening, DLP & Local Vault** | Live macOS security posture audit (**SIP**, **Gatekeeper**, **FileVault**, **Application Firewall**, **Apple XProtect**, OS version), opt-in **Clipboard Sensitive-Data Guard** (Luhn-validated payment cards, AWS/GitHub/Stripe/API tokens, PEM private keys with 30s auto-clear), **DLP Folder Scanner**, and an **AES-256-GCM + Keychain Local Password Generator & Vault**. |

> **Security Honesty Note:** Free CleanMac runs in standard macOS user-space without cloud servers or restricted Apple kernel `EndpointSecurity` entitlements. It is designed to **complement** macOS's built-in kernel protections (**XProtect**, **Gatekeeper**, **SIP**, **FileVault**, and **Firewall**) — not replace a commercial cloud-fed antivirus engine if you regularly run untrusted third-party binaries.

---

## Safety Guarantees

Because a Mac cleaner touches real user files, `SafetyGuard` enforces strict invariants on every deletion and shred operation:

1. **Move to Trash by Default**: Cleaned items move safely to Finder's Trash (fully recoverable) unless you explicitly switch to Permanent Delete and confirm.
2. **Protected Path Blocklist**: Hard-blocks deletion of `/`, `/System`, `/usr`, `/bin`, `/sbin`, `/Applications` root, `~`, `~/Desktop`, `~/Documents`, `~/Downloads`, `~/Library` root, `~/.ssh`, `~/.gnupg`, and `~/Library/Keychains`.
3. **Symlink Safety**: Never follows symbolic links when calculating sizes, scanning, or deleting.

---

## Requirements & Build

- **macOS 14.0+** (macOS 26 Tahoe recommended for native Liquid Glass)
- **Swift 5.10 / 6+** (Xcode Command Line Tools — full Xcode IDE is **not** required!)

### Build, Bundle & Install

```bash
git clone https://github.com/JamesDeez/free-cleanmac.git
cd free-cleanmac
./scripts/bundle.sh
cp -R dist/CleanMac.app ~/Applications/
open ~/Applications/CleanMac.app
```

### Run the Unit Test Suite

```bash
swift run CleanMacTests
```

All 13 unit tests run cleanly in isolated temporary directories without touching any real user files, verifying `SafetyGuard`, symlink safety, junk scanning, Space Lens & large files, app leftover matching & Reset Only, orphaned LaunchAgent detection, live hardware telemetry, `networkQuality` parsing, malware/entropy detection, AES-256 quarantine & 3-pass shredding, FIM & rollback snapshots, ARP spoofing, DLP Luhn/token scanning, and encrypted password vault round-trips.

### Optional Permissions
- **Full Disk Access** (*System Settings → Privacy & Security → Full Disk Access*): Recommended so CleanMac can inspect and empty `~/.Trash`, Safari caches, and protected app containers.
- **Administrator Password / Touch ID**: Prompted natively by macOS only when uninstalling `root`-owned or Mac App Store apps in `/Applications`.

---

## Project Architecture

```text
├── Package.swift                             # SwiftPM manifest (CleanMacCore, CleanMac, CleanMacTests)
├── Sources/
│   ├── CleanMacCore/                         # Platform & security logic (zero SwiftUI coupling, unit-tested)
│   │   ├── Models.swift                      # Core data models & byte/speed formatters
│   │   ├── SecurityModels.swift              # Threat, Quarantine, FIM, EDR, Posture & Vault models
│   │   ├── SafetyGuard.swift                 # Protected path blocklist, symlink-safe sizing, Trash & Admin elevation
│   │   ├── SystemJunkScanner.swift           # User, browser, developer caches, logs & Trash scanner
│   │   ├── SpaceLensScanner.swift            # Recursive folder analyzer & Large/Old file scanner
│   │   ├── AppUninstallerService.swift       # App discovery, ~/Library leftover matcher & Reset Only
│   │   ├── LaunchAgentsService.swift         # Startup LaunchAgents manager & orphan detector
│   │   ├── MaintenanceService.swift          # macOS maintenance tasks & Apple networkQuality speed test
│   │   ├── SystemMetricsMonitor.swift        # Mach CPU/RAM, IOKit battery, CoreWLAN Wi-Fi, drives & processes
│   │   ├── MalwareScannerService.swift       # SHA-256, Shannon entropy, script heuristics, AES-256 Quarantine & Shredder
│   │   ├── RansomwareDefenseService.swift    # Honeypot DispatchSource monitor, FIM & Rollback Snapshots
│   │   └── NetworkSecurityAndPrivacyService.swift # Socket/ARP EDR, Hardening Audit, DLP/Luhn & Local Password Vault
│   └── CleanMac/                             # Native macOS SwiftUI + AppKit interface
│       ├── CleanMacApp.swift                 # App entry point & lifecycle delegate
│       ├── AppState.swift                    # @Observable central state, USB watcher & Clipboard Guard
│       ├── Theme.swift                       # Tahoe Liquid Glass modifiers, 9-color spectrum & hero components
│       ├── MainContentView.swift             # Seamless sidebar, directional carousel transitions & top toolbar
│       ├── MenuBarPopoverView.swift          # Top-right morphing 9-color glass bento popover
│       ├── NetworkDrawerController.swift     # Custom AppKit NSPanel controllers & slide/fade animations
│       ├── NetworkDetailDrawerView.swift     # Anchored Wi-Fi security, live sparklines & radial speed gauge
│       ├── SmartScanView.swift               # Smart Scan hero & aggregated cleanup dashboard
│       ├── SystemJunkView.swift              # Category/item junk review & cleanup
│       ├── ProtectionView.swift              # 4-tab Protection & Endpoint Security Suite UI
│       ├── SpaceLensView.swift               # Interactive bubble storage explorer & Large/Old files
│       ├── UninstallerView.swift             # App Uninstaller, Reset App & leftover inspector
│       └── OptimizationMaintenanceView.swift # LaunchAgents, Maintenance & Live System Monitor
├── Tests/CleanMacTests/                      # Standalone verification test runner (works with CLT alone)
└── scripts/bundle.sh                         # Release compiler, vector .icns generator & ad-hoc bundler
```

---

## Disclaimer & License

**Free CleanMac** is an independent, open-source project and is **not** affiliated with, endorsed by, or associated with Apple Inc. or MacPaw.

Released under the [MIT License](LICENSE).
