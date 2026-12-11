import Foundation

public enum SafetyError: LocalizedError, Sendable {
    case protectedPath(String)
    case symlinkBlocked(String)
    case fileNotFound(String)

    public var errorDescription: String? {
        switch self {
        case .protectedPath(let path):
            return "Blocked deletion of protected system or user root path: \(path)"
        case .symlinkBlocked(let path):
            return "Refused to follow symbolic link during cleanup: \(path)"
        case .fileNotFound(let path):
            return "Item no longer exists: \(path)"
        }
    }
}

/// Enforces strict filesystem safety guards and provides safe size calculation & deletion.
public enum SafetyGuard {
    /// Exact paths that must NEVER be deleted under any circumstances.
    public static func protectedExactPaths(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) -> Set<String> {
        let home = homeDirectory.standardizedFileURL.path
        return [
            "/",
            "/System",
            "/usr",
            "/bin",
            "/sbin",
            "/etc",
            "/var",
            "/private",
            "/private/etc",
            "/private/var",
            "/Library",
            "/Applications",
            "/System/Applications",
            "/Users",
            "/Volumes",
            home,
            "\(home)/Desktop",
            "\(home)/Documents",
            "\(home)/Downloads",
            "\(home)/Pictures",
            "\(home)/Music",
            "\(home)/Movies",
            "\(home)/Public",
            "\(home)/Applications",
            "\(home)/Library",
            "\(home)/Library/Caches",
            "\(home)/Library/Logs",
            "\(home)/Library/Application Support",
            "\(home)/Library/Preferences",
            "\(home)/Library/Containers",
            "\(home)/Library/Group Containers",
            "\(home)/Library/LaunchAgents",
            "\(home)/Library/Keychains",
            "\(home)/Library/Mail",
            "\(home)/Library/Safari",
            "\(home)/Library/Messages",
            "\(home)/Library/Cookies",
            "\(home)/.Trash",
            "\(home)/.ssh",
            "\(home)/.gnupg",
            "\(home)/.aws",
            "\(home)/.kube"
        ]
    }

    /// Prefixes whose contents must NEVER be touched by automated cleanup.
    public static func protectedPrefixes(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) -> [String] {
        let home = homeDirectory.standardizedFileURL.path
        return [
            "/System/",
            "/usr/",
            "/bin/",
            "/sbin/",
            "\(home)/Library/Keychains/",
            "\(home)/.ssh/",
            "\(home)/.gnupg/"
        ]
    }

    /// Validates whether a target URL is safe to move to Trash or delete.
    public static func validateDeletionTarget(
        _ url: URL,
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) throws {
        let standardized = url.standardizedFileURL
        let path = standardized.path

        if path.isEmpty || path == "/" {
            throw SafetyError.protectedPath(path)
        }

        let exactProtected = protectedExactPaths(homeDirectory: homeDirectory)
        if exactProtected.contains(path) {
            throw SafetyError.protectedPath(path)
        }

        for prefix in protectedPrefixes(homeDirectory: homeDirectory) {
            if path.hasPrefix(prefix) {
                throw SafetyError.protectedPath(path)
            }
        }

        let fm = FileManager.default
        var isDirectory: ObjCBool = false
        guard fm.fileExists(atPath: path, isDirectory: &isDirectory) else {
            throw SafetyError.fileNotFound(path)
        }

        // Check whether target itself is a symlink (we allow deleting a dead/user symlink only if not traversing outside,
        // wait: removing a symlink itself doesn't follow it, so FileManager.removeItem on a symlink only unlinks the link.
        // Still, ensure resolving symlinks on the parent doesn't land in /System or protected prefixes.)
        let resolvedParent = standardized.deletingLastPathComponent().resolvingSymlinksInPath().path
        for prefix in protectedPrefixes(homeDirectory: homeDirectory) {
            if (resolvedParent + "/").hasPrefix(prefix) {
                throw SafetyError.symlinkBlocked(path)
            }
        }
    }

    /// Computes total allocated disk size of a file or directory without following symbolic links.
    public static func allocatedSize(of url: URL) -> Int64 {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [
            .isRegularFileKey,
            .isDirectoryKey,
            .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
            .fileSizeKey
        ]

        guard let values = try? url.resourceValues(forKeys: keys) else {
            return 0
        }

        if values.isSymbolicLink == true {
            return 0
        }

        if values.isRegularFile == true {
            return Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? values.fileSize ?? 0)
        }

        guard values.isDirectory == true else {
            return 0
        }

        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsPackageDescendants],
            errorHandler: { _, _ in true }
        ) else {
            return 0
        }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let itemValues = try? fileURL.resourceValues(forKeys: keys) else { continue }
            if itemValues.isSymbolicLink == true {
                enumerator.skipDescendants()
                continue
            }
            if itemValues.isRegularFile == true {
                total += Int64(itemValues.totalFileAllocatedSize ?? itemValues.fileAllocatedSize ?? itemValues.fileSize ?? 0)
            } else if itemValues.isDirectory == true && fileURL.pathExtension.lowercased() == "app" {
                // For packages skipped by .skipsPackageDescendants, compute inner size
                total += packageSize(of: fileURL)
            }
        }
        return total
    }

    /// Computes exact size inside an `.app` or bundle package without following symlinks.
    public static func packageSize(of url: URL) -> Int64 {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [
            .isRegularFileKey,
            .isSymbolicLinkKey,
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
            .fileSizeKey
        ]
        guard let enumerator = fm.enumerator(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [],
            errorHandler: { _, _ in true }
        ) else {
            return 0
        }

        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            guard let itemValues = try? fileURL.resourceValues(forKeys: keys) else { continue }
            if itemValues.isSymbolicLink == true {
                enumerator.skipDescendants()
                continue
            }
            if itemValues.isRegularFile == true {
                total += Int64(itemValues.totalFileAllocatedSize ?? itemValues.fileAllocatedSize ?? itemValues.fileSize ?? 0)
            }
        }
        return total
    }

    /// Safely deletes or trashes a list of URLs, enforcing all SafetyGuard rules.
    /// When `allowAdminElevation` is true, any validated items blocked by macOS permissions (such as `/Applications` apps owned by root)
    /// are retried in a single native macOS Administrator / Touch ID authorization prompt.
    public static func clean(
        urls: [URL],
        mode: DeletionMode,
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        trashOverrideURL: URL? = nil,
        allowAdminElevation: Bool = false
    ) -> CleanupResult {
        let fm = FileManager.default
        var freed: Int64 = 0
        var removedCount = 0
        var failures: [CleanupFailure] = []
        var permissionDeniedTargets: [(url: URL, size: Int64, alreadyInTrash: Bool)] = []
        let userTrashURL = (trashOverrideURL ?? homeDirectory.appendingPathComponent(".Trash")).standardizedFileURL
        let userTrashPath = userTrashURL.path

        for url in urls {
            do {
                try validateDeletionTarget(url, homeDirectory: homeDirectory)
                let itemSize = allocatedSize(of: url)
                let standardizedPath = url.standardizedFileURL.path

                // Items already inside ~/.Trash cannot be moved to Trash again; they require permanent removal.
                let isAlreadyInTrash = standardizedPath.hasPrefix(userTrashPath + "/")

                switch mode {
                case .moveToTrash:
                    if isAlreadyInTrash {
                        try fm.removeItem(at: url)
                    } else {
                        var resultingURL: NSURL?
                        try fm.trashItem(at: url, resultingItemURL: &resultingURL)
                    }
                case .permanentDelete:
                    try fm.removeItem(at: url)
                }

                freed += itemSize
                removedCount += 1
            } catch {
                if allowAdminElevation && isPermissionError(error) {
                    let itemSize = allocatedSize(of: url)
                    let isAlreadyInTrash = url.standardizedFileURL.path.hasPrefix(userTrashPath + "/")
                    permissionDeniedTargets.append((url, itemSize, isAlreadyInTrash))
                } else {
                    failures.append(CleanupFailure(url: url, reason: error.localizedDescription))
                }
            }
        }

        // Batch-elevate permission-denied targets in ONE native macOS Admin / Touch ID prompt
        if !permissionDeniedTargets.isEmpty {
            let elevated = cleanWithAdminPrivileges(
                targets: permissionDeniedTargets,
                mode: mode,
                userTrashURL: userTrashURL,
                homeDirectory: homeDirectory
            )
            freed += elevated.bytesFreed
            removedCount += elevated.itemsRemoved
            failures.append(contentsOf: elevated.failures)
        }

        return CleanupResult(
            bytesFreed: freed,
            itemsRemoved: removedCount,
            failures: failures,
            mode: mode
        )
    }

    private static func isPermissionError(_ error: Error) -> Bool {
        let ns = error as NSError
        if ns.domain == NSCocoaErrorDomain {
            if ns.code == NSFileWriteNoPermissionError || ns.code == NSFileReadNoPermissionError || ns.code == 513 {
                return true
            }
        }
        if ns.domain == NSPOSIXErrorDomain && (ns.code == Int(EACCES) || ns.code == Int(EPERM)) {
            return true
        }
        if let underlying = ns.userInfo[NSUnderlyingErrorKey] as? Error {
            return isPermissionError(underlying)
        }
        let desc = error.localizedDescription.lowercased()
        return desc.contains("permission") || desc.contains("not permitted") || desc.contains("denied")
    }

    private static func shellSingleQuoted(_ str: String) -> String {
        "'" + str.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func appleScriptEscaped(_ str: String) -> String {
        str.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
    }

    private static func cleanWithAdminPrivileges(
        targets: [(url: URL, size: Int64, alreadyInTrash: Bool)],
        mode: DeletionMode,
        userTrashURL: URL,
        homeDirectory: URL
    ) -> CleanupResult {
        var commands: [String] = []
        var validatedTargets: [(url: URL, size: Int64)] = []
        var failures: [CleanupFailure] = []
        let timestamp = Int(Date().timeIntervalSince1970)

        for target in targets {
            do {
                try validateDeletionTarget(target.url, homeDirectory: homeDirectory)
                let src = shellSingleQuoted(target.url.standardizedFileURL.path)

                if mode == .permanentDelete || target.alreadyInTrash {
                    commands.append("/bin/rm -rf -- \(src)")
                } else {
                    let baseName = target.url.lastPathComponent
                    var destURL = userTrashURL.appendingPathComponent(baseName)
                    if FileManager.default.fileExists(atPath: destURL.path) {
                        let stem = target.url.deletingPathExtension().lastPathComponent
                        let ext = target.url.pathExtension
                        let unique = ext.isEmpty ? "\(stem)-\(timestamp)" : "\(stem)-\(timestamp).\(ext)"
                        destURL = userTrashURL.appendingPathComponent(unique)
                    }
                    let dst = shellSingleQuoted(destURL.path)
                    commands.append("/bin/mv -- \(src) \(dst)")
                }
                validatedTargets.append((target.url, target.size))
            } catch {
                failures.append(CleanupFailure(url: target.url, reason: error.localizedDescription))
            }
        }

        guard !commands.isEmpty else {
            return CleanupResult(bytesFreed: 0, itemsRemoved: 0, failures: failures, mode: mode)
        }

        let shellScript = commands.joined(separator: " && ")
        let appleScript = "do shell script \"\(appleScriptEscaped(shellScript))\" with administrator privileges with prompt \"CleanMac needs administrator permission to remove protected application files.\""

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        proc.arguments = ["-e", appleScript]
        let errPipe = Pipe()
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = errPipe

        do {
            try proc.run()
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()

            if proc.terminationStatus == 0 {
                let freed = validatedTargets.reduce(Int64(0)) { $0 + $1.size }
                return CleanupResult(bytesFreed: freed, itemsRemoved: validatedTargets.count, failures: failures, mode: mode)
            } else {
                let errText = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "Administrator authorization cancelled."
                for item in validatedTargets {
                    failures.append(CleanupFailure(url: item.url, reason: errText))
                }
                return CleanupResult(bytesFreed: 0, itemsRemoved: 0, failures: failures, mode: mode)
            }
        } catch {
            for item in validatedTargets {
                failures.append(CleanupFailure(url: item.url, reason: error.localizedDescription))
            }
            return CleanupResult(bytesFreed: 0, itemsRemoved: 0, failures: failures, mode: mode)
        }
    }

    /// Heuristic check for whether the app appears to have Full Disk Access (e.g., can read ~/.Trash or ~/Library/Safari).
    public static func hasFullDiskAccess(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) -> Bool {
        let fm = FileManager.default
        let candidates = [
            homeDirectory.appendingPathComponent(".Trash"),
            homeDirectory.appendingPathComponent("Library/Safari"),
            homeDirectory.appendingPathComponent("Library/Mail")
        ]
        for candidate in candidates {
            if fm.fileExists(atPath: candidate.path) {
                if (try? fm.contentsOfDirectory(atPath: candidate.path)) != nil {
                    return true
                }
            }
        }
        return false
    }
}
