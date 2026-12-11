import Foundation
import AppKit

public struct AppUninstallerService: Sendable {
    public let applicationDirectories: [URL]
    public let homeDirectory: URL

    public init(
        applicationDirectories: [URL]? = nil,
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) {
        self.homeDirectory = homeDirectory
        self.applicationDirectories = applicationDirectories ?? [
            URL(fileURLWithPath: "/Applications"),
            homeDirectory.appendingPathComponent("Applications")
        ]
    }

    public func scanInstalledApps(onProgress: (@Sendable (String) -> Void)? = nil) async -> [InstalledApp] {
        let fm = FileManager.default
        let runningBundleIDs = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        var appURLs: [URL] = []

        for dir in applicationDirectories {
            guard let contents = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.isDirectoryKey, .isSymbolicLinkKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for item in contents where item.pathExtension.lowercased() == "app" {
                if let vals = try? item.resourceValues(forKeys: [.isSymbolicLinkKey]),
                   vals.isSymbolicLink == true {
                    continue
                }
                appURLs.append(item)
            }
        }

        // Pre-index user ~/Library subdirectories once for fast leftover discovery
        let libraryIndex = indexLibraryLocations()

        var apps: [InstalledApp] = []
        for (idx, appURL) in appURLs.enumerated() {
            if Task.isCancelled { break }
            let bundle = Bundle(url: appURL)
            let info = bundle?.infoDictionary
            let bundleID = bundle?.bundleIdentifier
            let displayName = (info?["CFBundleDisplayName"] as? String)
                ?? (info?["CFBundleName"] as? String)
                ?? appURL.deletingPathExtension().lastPathComponent
            let version = (info?["CFBundleShortVersionString"] as? String)
                ?? (info?["CFBundleVersion"] as? String)
                ?? "—"

            if idx % 3 == 0 {
                onProgress?("Inspecting \(displayName) (\(idx + 1)/\(appURLs.count))…")
            }

            let appSize = SafetyGuard.packageSize(of: appURL)
            let leftovers = findLeftovers(
                appName: displayName,
                bundleIdentifier: bundleID,
                libraryIndex: libraryIndex
            )
            let isRunning = bundleID.map { runningBundleIDs.contains($0) } ?? false

            apps.append(
                InstalledApp(
                    name: displayName,
                    bundleIdentifier: bundleID,
                    version: version,
                    url: appURL,
                    appSize: appSize,
                    leftovers: leftovers,
                    isRunning: isRunning
                )
            )
        }

        return apps.sorted { $0.totalSize > $1.totalSize }
    }

    /// Uninstalls an app + selected leftovers, or performs a "Reset" (only leftovers, keeping the `.app`).
    public func removeApp(
        _ app: InstalledApp,
        resetOnly: Bool,
        mode: DeletionMode,
        allowAdminElevation: Bool = false
    ) -> CleanupResult {
        var targets: [URL] = app.leftovers.filter(\.isSelected).map(\.url)
        if !resetOnly {
            targets.insert(app.url, at: 0)
        }
        return SafetyGuard.clean(
            urls: targets,
            mode: mode,
            homeDirectory: homeDirectory,
            allowAdminElevation: allowAdminElevation
        )
    }

    // MARK: - Leftover Discovery

    private struct LibraryBucket {
        let kind: LeftoverKind
        let entries: [URL]
    }

    private func indexLibraryLocations() -> [LibraryBucket] {
        let locations: [(LeftoverKind, String)] = [
            (.applicationSupport, "Library/Application Support"),
            (.cache, "Library/Caches"),
            (.preferences, "Library/Preferences"),
            (.container, "Library/Containers"),
            (.groupContainer, "Library/Group Containers"),
            (.savedState, "Library/Saved Application State"),
            (.logs, "Library/Logs"),
            (.httpStorage, "Library/HTTPStorages"),
            (.webKit, "Library/WebKit"),
            (.launchAgent, "Library/LaunchAgents")
        ]

        let fm = FileManager.default
        return locations.compactMap { kind, relPath in
            let dir = homeDirectory.appendingPathComponent(relPath)
            guard let entries = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.isSymbolicLinkKey],
                options: [.skipsHiddenFiles]
            ) else {
                return nil
            }
            return LibraryBucket(kind: kind, entries: entries)
        }
    }

    private func findLeftovers(
        appName: String,
        bundleIdentifier: String?,
        libraryIndex: [LibraryBucket]
    ) -> [AppLeftover] {
        let cleanedName = appName.trimmingCharacters(in: .whitespacesAndNewlines)
        let lowerName = cleanedName.lowercased()
        let lowerBundleID = bundleIdentifier?.lowercased()

        // Guard against matching super-generic short names like "App" or "Go"
        let allowNameMatch = lowerName.count >= 4

        var matched: [AppLeftover] = []
        var seenPaths = Set<String>()

        for bucket in libraryIndex {
            for entry in bucket.entries {
                let fileName = entry.lastPathComponent
                let lowerFileName = fileName.lowercased()

                var isMatch = false

                if let bid = lowerBundleID, !bid.isEmpty {
                    if lowerFileName == bid
                        || lowerFileName == "\(bid).plist"
                        || lowerFileName == "\(bid).savedstate"
                        || lowerFileName.hasPrefix("\(bid).")
                        || (bucket.kind == .groupContainer && lowerFileName.contains(bid))
                        || (bucket.kind == .launchAgent && lowerFileName.contains(bid)) {
                        isMatch = true
                    }
                }

                if !isMatch && allowNameMatch {
                    // Only allow exact folder/file name match (not substring) for app name to prevent false positives
                    let stem = entry.deletingPathExtension().lastPathComponent.lowercased()
                    if lowerFileName == lowerName || stem == lowerName {
                        // Never match critical Apple folders by name
                        if !lowerFileName.hasPrefix("com.apple.") && lowerFileName != "apple" {
                            isMatch = true
                        }
                    }
                }

                if isMatch && seenPaths.insert(entry.path).inserted {
                    let size = SafetyGuard.allocatedSize(of: entry)
                    matched.append(
                        AppLeftover(
                            name: fileName,
                            url: entry,
                            size: size,
                            kind: bucket.kind,
                            isSelected: true
                        )
                    )
                }
            }
        }

        return matched.sorted { $0.size > $1.size }
    }
}
