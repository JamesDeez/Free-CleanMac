# Contributing to Free CleanMac

Contributions, bug reports, and UI/UX polish ideas are welcome!

## Development Setup

You only need macOS 14+ and **Xcode Command Line Tools** (full Xcode is optional):

```bash
git clone https://github.com/JamesDeez/free-cleanmac.git
cd free-cleanmac
```

### Run Verification Tests

```bash
swift run CleanMacTests
```

### Build & Bundle `CleanMac.app`

```bash
./scripts/bundle.sh
open dist/CleanMac.app
```

## Guidelines

- Keep all filesystem, scanning, telemetry, and security logic inside **`CleanMacCore`** (zero SwiftUI coupling) so it stays 100% unit-testable.
- Every deletion or shredding code path **must** pass through `SafetyGuard.validateDeletionTarget(...)` and never follow symbolic links.
- Never add telemetry, analytics, or fake/placeholder security switches.
- Add unit tests in `Tests/CleanMacTests/CleanMacCoreTests.swift` using isolated temporary directories for any new core logic.
