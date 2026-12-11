import Foundation

public struct LaunchAgentsService: Sendable {
    public let homeDirectory: URL
    public let includeSystemAgents: Bool

    public init(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        includeSystemAgents: Bool = true
    ) {
        self.homeDirectory = homeDirectory
        self.includeSystemAgents = includeSystemAgents
    }

    public func scanLaunchAgents() -> [LaunchAgentItem] {
        var results: [LaunchAgentItem] = []

        let userDir = homeDirectory.appendingPathComponent("Library/LaunchAgents")
        results.append(contentsOf: scanDirectory(userDir, domain: .user))

        if includeSystemAgents {
            let systemDir = URL(fileURLWithPath: "/Library/LaunchAgents")
            results.append(contentsOf: scanDirectory(systemDir, domain: .system))
        }

        return results.sorted { lhs, rhs in
            if lhs.domain != rhs.domain {
                return lhs.domain == .user
            }
            return lhs.label.localizedCaseInsensitiveCompare(rhs.label) == .orderedAscending
        }
    }

    private func scanDirectory(_ directory: URL, domain: LaunchAgentDomain) -> [LaunchAgentItem] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        var items: [LaunchAgentItem] = []
        for file in files where file.pathExtension.lowercased() == "plist" {
            guard let data = try? Data(contentsOf: file),
                  let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
                continue
            }

            let label = (plist["Label"] as? String) ?? file.deletingPathExtension().lastPathComponent
            let runAtLoad = (plist["RunAtLoad"] as? Bool) ?? false
            let keepAlive: Bool
            if let kaBool = plist["KeepAlive"] as? Bool {
                keepAlive = kaBool
            } else if plist["KeepAlive"] is [String: Any] {
                keepAlive = true
            } else {
                keepAlive = false
            }

            let disabled = (plist["Disabled"] as? Bool) ?? false
            var programPath: String?
            if let prog = plist["Program"] as? String {
                programPath = prog
            } else if let args = plist["ProgramArguments"] as? [String], let first = args.first {
                programPath = first
            }

            let isOrphaned: Bool
            if let path = programPath, path.hasPrefix("/") {
                isOrphaned = !fm.fileExists(atPath: path)
            } else {
                isOrphaned = false
            }

            items.append(
                LaunchAgentItem(
                    label: label,
                    url: file,
                    domain: domain,
                    programDescription: programPath ?? "Unknown executable",
                    runAtLoad: runAtLoad,
                    keepAlive: keepAlive,
                    isEnabled: !disabled,
                    isOrphaned: isOrphaned
                )
            )
        }
        return items
    }

    /// Enables or disables a user LaunchAgent via `launchctl` and updates its plist `Disabled` key.
    public func setEnabled(_ enabled: Bool, for item: LaunchAgentItem) throws {
        guard item.domain == .user else {
            throw NSError(
                domain: "CleanMac.LaunchAgents",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "System-wide LaunchAgents in /Library/LaunchAgents require administrator privileges to modify."]
            )
        }

        let uid = getuid()
        let targetDomain = "gui/\(uid)"
        let serviceTarget = "\(targetDomain)/\(item.label)"

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        proc.arguments = enabled
            ? ["enable", serviceTarget]
            : ["disable", serviceTarget]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try? proc.run()
        proc.waitUntilExit()

        // Also bootout when disabling or bootstrap when enabling
        let lifecycle = Process()
        lifecycle.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        lifecycle.arguments = enabled
            ? ["bootstrap", targetDomain, item.url.path]
            : ["bootout", serviceTarget]
        lifecycle.standardOutput = FileHandle.nullDevice
        lifecycle.standardError = FileHandle.nullDevice
        try? lifecycle.run()
        lifecycle.waitUntilExit()

        // Update plist Disabled key so the state persists cleanly
        let data = try Data(contentsOf: item.url)
        var format = PropertyListSerialization.PropertyListFormat.xml
        guard var plist = try PropertyListSerialization.propertyList(from: data, options: .mutableContainersAndLeaves, format: &format) as? [String: Any] else {
            return
        }
        plist["Disabled"] = !enabled
        let updated = try PropertyListSerialization.data(fromPropertyList: plist, format: format, options: 0)
        try updated.write(to: item.url, options: .atomic)
    }

    /// Safely moves a user LaunchAgent plist to Trash (unloading it first).
    public func removeUserAgent(_ item: LaunchAgentItem, mode: DeletionMode) -> CleanupResult {
        guard item.domain == .user else {
            return CleanupResult(
                bytesFreed: 0,
                itemsRemoved: 0,
                failures: [CleanupFailure(url: item.url, reason: "System LaunchAgents cannot be deleted without admin rights.")],
                mode: mode
            )
        }

        let uid = getuid()
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        proc.arguments = ["bootout", "gui/\(uid)/\(item.label)"]
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try? proc.run()
        proc.waitUntilExit()

        return SafetyGuard.clean(urls: [item.url], mode: mode, homeDirectory: homeDirectory)
    }
}
