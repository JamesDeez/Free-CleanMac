import Foundation
import CryptoKit
import Security

// MARK: - Network EDR & LAN Inspector

public struct NetworkEDRInspector: Sendable {
    public init() {}

    /// Lists active listening ports and outbound process sockets via `lsof -i -n -P`.
    public func scanActiveSockets(limit: Int = 120) -> [NetworkSocketItem] {
        let output = runCommand("/usr/sbin/lsof", arguments: ["-i", "-n", "-P"])
        guard !output.isEmpty else { return [] }

        var results: [NetworkSocketItem] = []
        var seen = Set<String>()

        for line in output.split(separator: "\n").dropFirst() {
            let cols = line.split(omittingEmptySubsequences: true, whereSeparator: { $0.isWhitespace })
            guard cols.count >= 9, let pid = Int32(cols[1]) else { continue }
            let procName = String(cols[0])
            let proto = String(cols[7])
            let remainder = cols[8...].joined(separator: " ")

            var endpoint = remainder
            var state = "ACTIVE"
            if let openParen = remainder.lastIndex(of: "("),
               let closeParen = remainder.lastIndex(of: ")"),
               openParen < closeParen {
                state = String(remainder[remainder.index(after: openParen)..<closeParen])
                endpoint = String(remainder[..<openParen]).trimmingCharacters(in: .whitespaces)
            }

            let item = NetworkSocketItem(
                pid: pid,
                processName: procName,
                protocolName: proto,
                endpoint: endpoint,
                state: state
            )
            if seen.insert(item.id).inserted {
                results.append(item)
            }
            if results.count >= limit { break }
        }
        return results
    }

    /// Scans local ARP table (`arp -a`) to list LAN devices and detect duplicate-MAC ARP spoofing.
    public func scanLANDevices() -> [LANDeviceItem] {
        let output = runCommand("/usr/sbin/arp", arguments: ["-a"])
        return Self.parseARPOutput(output)
    }

    public static func parseARPOutput(_ output: String) -> [LANDeviceItem] {
        var raw: [(host: String, ip: String, mac: String, iface: String)] = []
        var macCounts: [String: Int] = [:]

        // Format: "hostname (192.168.1.1) at aa:bb:cc:dd:ee:ff on en0 ifscope [ethernet]"
        for line in output.split(separator: "\n") {
            let str = String(line)
            guard let ipStart = str.firstIndex(of: "("),
                  let ipEnd = str.firstIndex(of: ")"),
                  ipStart < ipEnd else { continue }

            let host = String(str[..<ipStart]).trimmingCharacters(in: .whitespaces)
            let ip = String(str[str.index(after: ipStart)..<ipEnd])

            guard let atRange = str.range(of: " at "),
                  let onRange = str.range(of: " on ", range: atRange.upperBound..<str.endIndex) else {
                continue
            }

            let mac = String(str[atRange.upperBound..<onRange.lowerBound]).trimmingCharacters(in: .whitespaces)
            if mac.lowercased() == "(incomplete)" || mac == "ff:ff:ff:ff:ff:ff" { continue }

            let afterOn = str[onRange.upperBound...]
            let iface = String(afterOn.split(separator: " ").first ?? "en0")

            raw.append((host == "?" ? "Unknown Device" : host, ip, mac.lowercased(), iface))
            macCounts[mac.lowercased(), default: 0] += 1
        }

        return raw.map { entry in
            LANDeviceItem(
                hostname: entry.host,
                ipAddress: entry.ip,
                macAddress: entry.mac,
                interfaceName: entry.iface,
                isSpoofSuspect: (macCounts[entry.mac] ?? 0) > 1
            )
        }
    }

    /// Reads active DNS resolver nameservers via `scutil --dns`.
    public func activeDNSServers() -> [String] {
        let output = runCommand("/usr/sbin/scutil", arguments: ["--dns"])
        var servers: [String] = []
        var seen = Set<String>()
        for line in output.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("nameserver[") {
                if let colon = trimmed.firstIndex(of: ":") {
                    let ip = String(trimmed[trimmed.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                    if !ip.isEmpty && seen.insert(ip).inserted {
                        servers.append(ip)
                    }
                }
            }
        }
        return servers
    }

    /// Emergency local network isolation: disables or re-enables Wi-Fi interface (`en0`).
    public func setWiFiEnabled(_ enabled: Bool) -> (succeeded: Bool, message: String) {
        let stateArg = enabled ? "on" : "off"
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        proc.arguments = ["-setairportpower", "en0", stateArg]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if proc.terminationStatus == 0 {
                return (true, enabled ? "Wi-Fi re-enabled." : "Emergency Isolation active: Wi-Fi powered off.")
            }
            return (false, text.isEmpty ? "Could not toggle Wi-Fi power." : text)
        } catch {
            return (false, error.localizedDescription)
        }
    }

    private func runCommand(_ path: String, arguments: [String]) -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = arguments
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            return ""
        }
    }
}

// MARK: - macOS System Hardening & Patch Audit

public struct SystemHardeningAuditService: Sendable {
    public init() {}

    public func runPostureAudit() async -> [SecurityPostureCheck] {
        [
            checkSIP(),
            checkGatekeeper(),
            checkFileVault(),
            checkFirewall(),
            checkXProtect(),
            checkOSVersion()
        ]
    }

    private func checkSIP() -> SecurityPostureCheck {
        let out = run("/usr/bin/csrutil", ["status"])
        if out.localizedCaseInsensitiveContains("enabled") {
            return SecurityPostureCheck(
                id: "sip",
                name: "System Integrity Protection",
                iconName: "lock.shield.fill",
                state: .protected,
                summary: "SIP is enabled and protecting system files.",
                recommendation: "No action needed."
            )
        } else if out.localizedCaseInsensitiveContains("disabled") {
            return SecurityPostureCheck(
                id: "sip",
                name: "System Integrity Protection",
                iconName: "lock.shield.fill",
                state: .warning,
                summary: "SIP appears disabled.",
                recommendation: "Re-enable SIP in macOS Recovery using 'csrutil enable'."
            )
        }
        return SecurityPostureCheck(
            id: "sip",
            name: "System Integrity Protection",
            iconName: "lock.shield.fill",
            state: .unknown,
            summary: out.isEmpty ? "Status unavailable." : out,
            recommendation: "Run 'csrutil status' in Terminal to verify."
        )
    }

    private func checkGatekeeper() -> SecurityPostureCheck {
        let out = run("/usr/sbin/spctl", ["--status"])
        if out.localizedCaseInsensitiveContains("assessments enabled") {
            return SecurityPostureCheck(
                id: "gatekeeper",
                name: "Gatekeeper App Verification",
                iconName: "checkmark.seal.fill",
                state: .protected,
                summary: "Only signed/notarized apps are permitted by default.",
                recommendation: "No action needed."
            )
        }
        return SecurityPostureCheck(
            id: "gatekeeper",
            name: "Gatekeeper App Verification",
            iconName: "checkmark.seal.fill",
            state: .warning,
            summary: out.isEmpty ? "Assessments disabled or restricted." : out,
            recommendation: "Enable Gatekeeper in System Settings → Privacy & Security."
        )
    }

    private func checkFileVault() -> SecurityPostureCheck {
        let out = run("/usr/bin/fdesetup", ["status"])
        if out.localizedCaseInsensitiveContains("FileVault is On") {
            return SecurityPostureCheck(
                id: "filevault",
                name: "FileVault Disk Encryption",
                iconName: "internaldrive.fill",
                state: .protected,
                summary: "Full-disk encryption is active.",
                recommendation: "No action needed."
            )
        } else if out.localizedCaseInsensitiveContains("FileVault is Off") {
            return SecurityPostureCheck(
                id: "filevault",
                name: "FileVault Disk Encryption",
                iconName: "internaldrive.fill",
                state: .warning,
                summary: "FileVault is currently turned off.",
                recommendation: "Enable FileVault in System Settings → Privacy & Security."
            )
        }
        return SecurityPostureCheck(
            id: "filevault",
            name: "FileVault Disk Encryption",
            iconName: "internaldrive.fill",
            state: .unknown,
            summary: out.isEmpty ? "Requires elevation to verify." : out,
            recommendation: "Check Privacy & Security → FileVault."
        )
    }

    private func checkFirewall() -> SecurityPostureCheck {
        let out = run("/usr/libexec/ApplicationFirewall/socketfilterfw", ["--getglobalstate"])
        if out.localizedCaseInsensitiveContains("enabled") {
            return SecurityPostureCheck(
                id: "firewall",
                name: "macOS Application Firewall",
                iconName: "flame.fill",
                state: .protected,
                summary: "Incoming connection firewall is enabled.",
                recommendation: "No action needed."
            )
        }
        return SecurityPostureCheck(
            id: "firewall",
            name: "macOS Application Firewall",
            iconName: "flame.fill",
            state: .warning,
            summary: "Application Firewall is turned off.",
            recommendation: "Enable Firewall in System Settings → Network → Firewall."
        )
    }

    private func checkXProtect() -> SecurityPostureCheck {
        let plistPaths = [
            "/Library/Apple/System/Library/CoreServices/XProtect.bundle/Contents/Info.plist",
            "/System/Library/CoreServices/XProtect.bundle/Contents/Info.plist"
        ]
        for path in plistPaths {
            if let dict = NSDictionary(contentsOfFile: path),
               let version = dict["CFBundleShortVersionString"] as? String {
                return SecurityPostureCheck(
                    id: "xprotect",
                    name: "Apple XProtect Malware Signatures",
                    iconName: "shield.lefthalf.filled",
                    state: .protected,
                    summary: "Built-in macOS XProtect v\(version) active.",
                    recommendation: "Keep Automatic Security Responses enabled."
                )
            }
        }
        return SecurityPostureCheck(
            id: "xprotect",
            name: "Apple XProtect Malware Signatures",
            iconName: "shield.lefthalf.filled",
            state: .protected,
            summary: "Managed natively by macOS.",
            recommendation: "Keep Automatic Security Responses enabled."
        )
    }

    private func checkOSVersion() -> SecurityPostureCheck {
        let v = ProcessInfo.processInfo.operatingSystemVersionString
        return SecurityPostureCheck(
            id: "os",
            name: "macOS Patch Baseline",
            iconName: "arrow.down.circle.fill",
            state: .protected,
            summary: "Running macOS \(v).",
            recommendation: "Verify Software Update periodically in System Settings."
        )
    }

    private func run(_ path: String, _ args: [String]) -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = pipe
        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        } catch {
            return ""
        }
    }
}

// MARK: - DLP Sensitive-Data & Clipboard Guard

public enum DLPScanner {
    public struct MatchResult: Sendable {
        public let secretType: String
        public let redactedPreview: String
    }

    /// Inspects text for sensitive credentials, payment cards (Luhn-checked), private keys, or API tokens.
    public static func detectSensitiveData(in text: String) -> MatchResult? {
        guard !text.isEmpty else { return nil }

        // 1. Private PEM Keys
        if text.contains("-----BEGIN ") && text.contains("PRIVATE KEY-----") {
            return MatchResult(secretType: "Private Cryptographic Key", redactedPreview: "-----BEGIN … PRIVATE KEY-----")
        }

        // 2. Cloud / API Keys (AWS, GitHub, Stripe, OpenAI-style)
        let tokenRules: [(label: String, pattern: String)] = [
            ("AWS Access Key ID", #"\bAKIA[0-9A-Z]{16}\b"#),
            ("GitHub Personal Access Token", #"\bgh[pousr]_[A-Za-z0-9]{30,}\b"#),
            ("Stripe Secret API Key", #"\bsk_(live|test)_[0-9a-zA-Z]{20,}\b"#),
            ("Bearer / API Secret Token", #"\bsk-[A-Za-z0-9_-]{32,}\b"#)
        ]

        for rule in tokenRules {
            if let range = text.range(of: rule.pattern, options: .regularExpression) {
                let raw = String(text[range])
                let redacted = "\(raw.prefix(6))••••\(raw.suffix(4))"
                return MatchResult(secretType: rule.label, redactedPreview: redacted)
            }
        }

        // 3. Payment Card Numbers (13-19 digits validated with Luhn algorithm)
        if let regex = try? NSRegularExpression(pattern: #"\b(?:\d[ -]*?){13,19}\b"#) {
            let ns = text as NSString
            let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
            for m in matches {
                let candidate = ns.substring(with: m.range)
                let digits = candidate.filter(\.isNumber)
                if digits.count >= 13 && digits.count <= 19 && passesLuhn(digits) {
                    let redacted = "•••• •••• •••• \(digits.suffix(4))"
                    return MatchResult(secretType: "Payment Card Number", redactedPreview: redacted)
                }
            }
        }

        return nil
    }

    public static func passesLuhn(_ digits: String) -> Bool {
        let nums = digits.compactMap { Int(String($0)) }
        guard nums.count == digits.count, nums.count >= 13 else { return false }
        var sum = 0
        for (idx, digit) in nums.reversed().enumerated() {
            if idx % 2 == 1 {
                let doubled = digit * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += digit
            }
        }
        return sum % 10 == 0
    }

    /// Scans text/config files inside a chosen folder for unencrypted sensitive records.
    public static func scanFolder(_ folderURL: URL, maxFiles: Int = 1500) -> [ThreatFinding] {
        let textExts: Set<String> = ["txt", "md", "csv", "json", "env", "yaml", "yml", "ini", "conf", "pem", "key", "log", "xml"]
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(
            at: folderURL,
            includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey],
            options: [.skipsPackageDescendants]
        ) else { return [] }

        var findings: [ThreatFinding] = []
        var visited = 0

        for case let url as URL in enumerator {
            if visited >= maxFiles { break }
            guard let vals = try? url.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey, .fileSizeKey]),
                  vals.isSymbolicLink != true,
                  vals.isRegularFile == true else { continue }
            let size = vals.fileSize ?? 0
            guard size > 0 && size <= 1_048_576 else { continue }
            let ext = url.pathExtension.lowercased()
            let name = url.lastPathComponent.lowercased()
            guard textExts.contains(ext) || name.hasPrefix(".env") else { continue }

            visited += 1
            guard let content = try? String(contentsOf: url, encoding: .utf8) else { continue }
            if let match = detectSensitiveData(in: content) {
                findings.append(
                    ThreatFinding(
                        title: "\(match.secretType) in \(url.lastPathComponent)",
                        targetPath: url.path,
                        url: url,
                        category: .dlpLeak,
                        severity: .high,
                        detail: "Detected unencrypted \(match.secretType) (\(match.redactedPreview))."
                    )
                )
            }
        }
        return findings
    }
}

// MARK: - Local Encrypted Password Generator & Vault (AES-256-GCM + Keychain)

public struct LocalPasswordVaultService: Sendable {
    public let vaultURL: URL
    private let keyFallbackURL: URL

    public init(supportDirectory: URL? = nil) {
        let base = supportDirectory
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/CleanMac/Vault")
        self.vaultURL = base.appendingPathComponent("credentials.cmvault")
        self.keyFallbackURL = base.appendingPathComponent(".credentials.key")
    }

    public static func generateStrongPassword(length: Int = 20, includeSymbols: Bool = true) -> String {
        let lowers = Array("abcdefghijkmnopqrstuvwxyz")
        let uppers = Array("ABCDEFGHJKLMNPQRSTUVWXYZ")
        let digits = Array("23456789")
        let symbols = Array("!@#$%^&*-_=+?")

        var pool = lowers + uppers + digits
        if includeSymbols { pool += symbols }

        var bytes = [UInt8](repeating: 0, count: max(12, length))
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)

        var chars = bytes.map { pool[Int($0) % pool.count] }
        // Guarantee at least one character from each active class
        if chars.count >= 4 {
            chars[0] = lowers[Int(bytes[0]) % lowers.count]
            chars[1] = uppers[Int(bytes[1]) % uppers.count]
            chars[2] = digits[Int(bytes[2]) % digits.count]
            if includeSymbols {
                chars[3] = symbols[Int(bytes[3]) % symbols.count]
            }
        }
        return String(chars)
    }

    public func loadCredentials() -> [VaultCredential] {
        guard let encrypted = try? Data(contentsOf: vaultURL),
              let key = try? SecurityKeyStore.loadOrCreateKey(account: "password-vault-key", fallbackURL: keyFallbackURL),
              let box = try? AES.GCM.SealedBox(combined: encrypted),
              let plaintext = try? AES.GCM.open(box, using: key),
              let items = try? JSONDecoder().decode([VaultCredential].self, from: plaintext) else {
            return []
        }
        return items.sorted { $0.updatedAt > $1.updatedAt }
    }

    public func saveCredentials(_ items: [VaultCredential]) throws {
        try FileManager.default.createDirectory(
            at: vaultURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let key = try SecurityKeyStore.loadOrCreateKey(account: "password-vault-key", fallbackURL: keyFallbackURL)
        let plaintext = try JSONEncoder().encode(items)
        let sealed = try AES.GCM.seal(plaintext, using: key)
        guard let combined = sealed.combined else {
            throw NSError(domain: "CleanMac.Vault", code: 1, userInfo: [NSLocalizedDescriptionKey: "Failed to encrypt password vault."])
        }
        try combined.write(to: vaultURL, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: vaultURL.path)
    }
}
