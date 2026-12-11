# Security Policy

## Design Principles

**Free CleanMac** is engineered to operate **100% locally** with strict safety invariants:

- **Zero Telemetry & Zero Network Phone-Home**: Free CleanMac does not upload files, hashes, usage analytics, or credentials to any external server. The only network traffic initiated by the app is Apple's built-in `/usr/bin/networkQuality` when you explicitly click **Test Speed**.
- **Protected Path Enforcement**: `SafetyGuard` enforces an explicit blocklist preventing automated cleanup or shredding of system directories (`/`, `/System`, `/usr`, `/bin`, `/sbin`, `/Applications` root) and critical user roots (`~`, `~/Desktop`, `~/Documents`, `~/Downloads`, `~/Library`, `~/.ssh`, `~/.gnupg`, `~/Library/Keychains`).
- **Symlink Protection**: Directory sizing, scanning, deletion, and shredding never follow symbolic links.
- **Local Encryption**: Quarantined files and local password vault credentials are encrypted at rest with **AES-256-GCM** (`CryptoKit`) using 256-bit keys stored in the macOS Keychain (`Security.framework`).

## Scope Limitations

Free CleanMac runs in standard macOS user-space without restricted Apple kernel `EndpointSecurity` or `NetworkExtension` entitlements. Its **Protection** suite complements macOS's built-in protections (**XProtect**, **Gatekeeper**, **SIP**, **FileVault**, and **Firewall**) and should not be treated as a kernel-level commercial antivirus replacement.

## Reporting a Vulnerability

If you discover a security issue (such as a path-validation bypass, shell-escaping bug, or cryptographic flaw), please open a private security advisory on GitHub or report it responsibly without posting exploit payloads publicly.
