import Foundation

public struct SystemJunkScanner: Sendable {
    public let homeDirectory: URL

    /// Critical Apple caches that should not be blindly cleared to avoid breaking iCloud/sync/system daemons.
    private static let excludedCachePrefixes: [String] = [
        "com.apple.bird",
        "CloudKit",
        "com.apple.CloudKit",
        "com.apple.HomeKit",
        "com.apple.TCC",
        "com.apple.accountsd",
        "com.apple.akd",
        "com.apple.nsurlsessiond",
        "com.apple.Safari", // Handled separately in browser caches
        "Homebrew",         // Handled separately in developer caches
        "pip",              // Handled separately in developer caches
        "org.swift.swiftpm",// Handled separately in developer caches
        "CocoaPods"         // Handled separately in developer caches
    ]

    public init(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser) {
        self.homeDirectory = homeDirectory
    }

    public func scanAll(onProgress: (@Sendable (String) -> Void)? = nil) async -> [JunkCategoryGroup] {
        var groups: [JunkCategoryGroup] = []

        onProgress?("Scanning User App Caches…")
        let userCaches = scanUserCaches()
        if !userCaches.isEmpty {
            groups.append(JunkCategoryGroup(kind: .userCaches, items: userCaches))
        }
        if Task.isCancelled { return groups }

        onProgress?("Scanning Browser Caches…")
        let browserCaches = scanBrowserCaches()
        if !browserCaches.isEmpty {
            groups.append(JunkCategoryGroup(kind: .browserCaches, items: browserCaches))
        }
        if Task.isCancelled { return groups }

        onProgress?("Scanning Developer Caches…")
        let devCaches = scanDeveloperCaches()
        if !devCaches.isEmpty {
            groups.append(JunkCategoryGroup(kind: .developerCaches, items: devCaches))
        }
        if Task.isCancelled { return groups }

        onProgress?("Scanning User Logs…")
        let logs = scanUserLogs()
        if !logs.isEmpty {
            groups.append(JunkCategoryGroup(kind: .userLogs, items: logs))
        }
        if Task.isCancelled { return groups }

        onProgress?("Scanning Crash & Diagnostic Reports…")
        let crashes = scanCrashReports()
        if !crashes.isEmpty {
            groups.append(JunkCategoryGroup(kind: .crashReports, items: crashes))
        }
        if Task.isCancelled { return groups }

        onProgress?("Scanning Trash Bin…")
        let trash = scanTrash()
        if !trash.isEmpty {
            groups.append(JunkCategoryGroup(kind: .trash, items: trash))
        }

        return groups
    }

    public func scanUserCaches() -> [JunkItem] {
        let cachesDir = homeDirectory.appendingPathComponent("Library/Caches")
        return scanChildren(of: cachesDir, category: .userCaches) { url in
            let name = url.lastPathComponent
            if name.hasPrefix(".") { return false }
            for prefix in Self.excludedCachePrefixes {
                if name == prefix || name.hasPrefix(prefix + ".") {
                    return false
                }
            }
            return true
        }
    }

    public func scanBrowserCaches() -> [JunkItem] {
        let candidates: [(name: String, relPath: String, detail: String)] = [
            ("Safari Web Cache", "Library/Caches/com.apple.Safari", "Safari cached web data"),
            ("Google Chrome Cache", "Library/Caches/Google/Chrome", "Chrome HTTP & media cache"),
            ("Arc Browser Cache", "Library/Caches/company.thebrowser.Browser", "Arc cached web assets"),
            ("Brave Browser Cache", "Library/Caches/BraveSoftware/Brave-Browser", "Brave web cache"),
            ("Microsoft Edge Cache", "Library/Caches/Microsoft Edge", "Edge web cache"),
            ("Firefox Cache", "Library/Caches/Firefox/Profiles", "Firefox cached web data")
        ]

        return scanNamedTargets(candidates, category: .browserCaches, defaultSelected: true)
    }

    public func scanUserLogs() -> [JunkItem] {
        let logsDir = homeDirectory.appendingPathComponent("Library/Logs")
        return scanChildren(of: logsDir, category: .userLogs) { url in
            let name = url.lastPathComponent
            return !name.hasPrefix(".") && name != "DiagnosticReports"
        }
    }

    public func scanCrashReports() -> [JunkItem] {
        let diagDir = homeDirectory.appendingPathComponent("Library/Logs/DiagnosticReports")
        return scanChildren(of: diagDir, category: .crashReports) { url in
            !url.lastPathComponent.hasPrefix(".")
        }
    }

    public func scanDeveloperCaches() -> [JunkItem] {
        let candidates: [(name: String, relPath: String, detail: String, selected: Bool)] = [
            ("Xcode DerivedData", "Library/Developer/Xcode/DerivedData", "Rebuildable Xcode build intermediates", true),
            ("Xcode Previews Cache", "Library/Developer/Xcode/UserData/Previews", "SwiftUI Preview caches", true),
            ("Xcode Device Support", "Library/Developer/Xcode/iOS DeviceSupport", "Old iOS debugging symbols (unchecked by default)", false),
            ("Xcode Archives", "Library/Developer/Xcode/Archives", "Archived app builds (unchecked by default)", false),
            ("Homebrew Cache", "Library/Caches/Homebrew", "Downloaded Homebrew bottles & archives", true),
            ("Swift Package Manager Cache", "Library/Caches/org.swift.swiftpm", "Cached SwiftPM repositories & artifacts", true),
            ("npm Cache", ".npm/_cacache", "Cached npm tarballs & metadata", true),
            ("Yarn Cache", "Library/Caches/Yarn", "Yarn package cache", true),
            ("pnpm Store Cache", "Library/pnpm/store", "pnpm content-addressable store (unchecked by default)", false),
            ("pip Cache", "Library/Caches/pip", "Python pip wheel & download cache", true),
            ("uv Cache", ".cache/uv", "Python uv package cache", true),
            ("Cargo Registry Cache", ".cargo/registry/cache", "Rust crate download cache", true),
            ("CocoaPods Cache", "Library/Caches/CocoaPods", "CocoaPods podspecs & tarballs", true),
            ("Gradle Cache", ".gradle/caches", "Gradle build & dependency cache", false)
        ]

        let fm = FileManager.default
        var results: [JunkItem] = []

        for item in candidates {
            if Task.isCancelled { break }
            let targetURL = homeDirectory.appendingPathComponent(item.relPath)
            guard fm.fileExists(atPath: targetURL.path) else { continue }
            let size = SafetyGuard.allocatedSize(of: targetURL)
            guard size > 0 else { continue }
            results.append(
                JunkItem(
                    name: item.name,
                    url: targetURL,
                    size: size,
                    category: .developerCaches,
                    isSelected: item.selected,
                    detail: item.detail
                )
            )
        }

        return results.sorted { $0.size > $1.size }
    }

    public func scanTrash() -> [JunkItem] {
        let trashDir = homeDirectory.appendingPathComponent(".Trash")
        return scanChildren(of: trashDir, category: .trash, defaultSelected: true) { url in
            url.lastPathComponent != ".DS_Store"
        }
    }

    private func scanNamedTargets(
        _ targets: [(name: String, relPath: String, detail: String)],
        category: JunkCategoryKind,
        defaultSelected: Bool
    ) -> [JunkItem] {
        let fm = FileManager.default
        var results: [JunkItem] = []

        for target in targets {
            if Task.isCancelled { break }
            let url = homeDirectory.appendingPathComponent(target.relPath)
            guard fm.fileExists(atPath: url.path) else { continue }
            let size = SafetyGuard.allocatedSize(of: url)
            guard size > 0 else { continue }
            results.append(
                JunkItem(
                    name: target.name,
                    url: url,
                    size: size,
                    category: category,
                    isSelected: defaultSelected,
                    detail: target.detail
                )
            )
        }
        return results.sorted { $0.size > $1.size }
    }

    private func scanChildren(
        of directory: URL,
        category: JunkCategoryKind,
        defaultSelected: Bool = true,
        filter: (URL) -> Bool
    ) -> [JunkItem] {
        let fm = FileManager.default
        guard let children = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isSymbolicLinkKey],
            options: []
        ) else {
            return []
        }

        var items: [JunkItem] = []
        for child in children {
            if Task.isCancelled { break }
            guard filter(child) else { continue }
            if let vals = try? child.resourceValues(forKeys: [.isSymbolicLinkKey]),
               vals.isSymbolicLink == true {
                continue
            }
            let size = SafetyGuard.allocatedSize(of: child)
            guard size > 0 else { continue }
            items.append(
                JunkItem(
                    name: child.lastPathComponent,
                    url: child,
                    size: size,
                    category: category,
                    isSelected: defaultSelected,
                    detail: child.path
                )
            )
        }
        return items.sorted { $0.size > $1.size }
    }
}
