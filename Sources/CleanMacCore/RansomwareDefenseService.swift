import Foundation

// MARK: - Honeypot Decoy Watcher (Ransomware Deception)

public final class HoneypotMonitor: @unchecked Sendable {
    private let lock = NSLock()
    private var sources: [DispatchSourceFileSystemObject] = []
    private var fileDescriptors: [Int32] = []
    private var canaryHashes: [URL: String] = [:]
    private let canaryDirectory: URL
    private let queue = DispatchQueue(label: "com.local.CleanMac.Honeypot", qos: .utility)

    public private(set) var isArmed: Bool = false

    public init(canaryDirectory: URL? = nil) {
        self.canaryDirectory = canaryDirectory
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/CleanMac/Canary")
    }

    public var deployedPaths: [URL] {
        lock.lock()
        defer { lock.unlock() }
        return Array(canaryHashes.keys).sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    public func arm(onAlert: @escaping @Sendable (HoneypotAlert) -> Void) throws {
        disarm()
        let fm = FileManager.default
        try fm.createDirectory(at: canaryDirectory, withIntermediateDirectories: true)

        let decoys: [(name: String, content: String)] = [
            (".cleanmac_canary_financials.csv", "Account,Balance,Notes\nDecoy-001,104200,CleanMac Ransomware Honeypot Canary - Do Not Modify\n"),
            (".cleanmac_canary_documents.txt", "CleanMac Ransomware Deception Canary File.\nUnauthorized modification triggers an immediate security alert.\n"),
            (".cleanmac_canary_backup.json", "{\"canary\":\"cleanmac\",\"status\":\"protected\",\"integrity\":\"locked\"}\n")
        ]

        var hashes: [URL: String] = [:]
        var newSources: [DispatchSourceFileSystemObject] = []
        var newFDs: [Int32] = []

        for decoy in decoys {
            let url = canaryDirectory.appendingPathComponent(decoy.name)
            let data = Data(decoy.content.utf8)
            try data.write(to: url, options: .atomic)
            let sha = MalwareScannerService.sha256Hex(of: data)
            hashes[url] = sha

            let fd = open(url.path, O_EVTONLY)
            guard fd >= 0 else { continue }
            newFDs.append(fd)

            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd,
                eventMask: [.write, .delete, .rename, .attrib],
                queue: queue
            )
            source.setEventHandler { [weak self] in
                guard let self else { return }
                let flags = source.data
                var eventDesc = "Decoy file tampered"
                if flags.contains(.delete) {
                    eventDesc = "Decoy file deleted"
                } else if flags.contains(.rename) {
                    eventDesc = "Decoy file renamed (possible ransomware encryption)"
                } else if flags.contains(.write) {
                    eventDesc = "Decoy file modified (possible ransomware encryption)"
                }

                let currentSHA = MalwareScannerService.sha256Hex(of: url)
                let expectedSHA = self.expectedHash(for: url)
                if currentSHA != expectedSHA || flags.contains(.delete) || flags.contains(.rename) {
                    let suspects = Self.lookupWriters(for: url.deletingLastPathComponent())
                    onAlert(
                        HoneypotAlert(
                            canaryPath: url.path,
                            eventDescription: eventDesc,
                            suspectProcesses: suspects
                        )
                    )
                }
            }
            source.setCancelHandler {
                close(fd)
            }
            source.resume()
            newSources.append(source)
        }

        lock.lock()
        self.canaryHashes = hashes
        self.sources = newSources
        self.fileDescriptors = newFDs
        self.isArmed = true
        lock.unlock()
    }

    public func disarm() {
        lock.lock()
        let oldSources = sources
        sources = []
        fileDescriptors = []
        canaryHashes = [:]
        isArmed = false
        lock.unlock()

        for src in oldSources {
            src.cancel()
        }
    }

    private func expectedHash(for url: URL) -> String? {
        lock.lock()
        defer { lock.unlock() }
        return canaryHashes[url]
    }

    private static func lookupWriters(for directory: URL) -> [String] {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/lsof")
        proc.arguments = ["+D", directory.path]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice
        guard (try? proc.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        guard let text = String(data: data, encoding: .utf8) else { return [] }
        let lines = text.split(separator: "\n").dropFirst()
        var names = Set<String>()
        for line in lines {
            let cols = line.split(omittingEmptySubsequences: true, whereSeparator: { $0.isWhitespace })
            if cols.count >= 2 {
                names.insert("\(cols[0]) (PID \(cols[1]))")
            }
        }
        return Array(names).sorted()
    }

    deinit {
        disarm()
    }
}

// MARK: - File Integrity Monitoring (FIM)

public struct FileIntegrityService: Sendable {
    public let baselineURL: URL
    public let homeDirectory: URL

    public init(
        supportDirectory: URL? = nil,
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
    ) {
        self.homeDirectory = homeDirectory
        let base = supportDirectory ?? homeDirectory.appendingPathComponent("Library/Application Support/CleanMac")
        self.baselineURL = base.appendingPathComponent("fim_baseline.json")
    }

    public func defaultWatchedFiles() -> [URL] {
        let candidates = [
            URL(fileURLWithPath: "/etc/hosts"),
            homeDirectory.appendingPathComponent(".zshrc"),
            homeDirectory.appendingPathComponent(".zprofile"),
            homeDirectory.appendingPathComponent(".ssh/authorized_keys")
        ]
        var urls = candidates.filter { FileManager.default.fileExists(atPath: $0.path) }

        // Include user LaunchAgents plists
        let agentsDir = homeDirectory.appendingPathComponent("Library/LaunchAgents")
        if let plists = try? FileManager.default.contentsOfDirectory(
            at: agentsDir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) {
            urls.append(contentsOf: plists.filter { $0.pathExtension.lowercased() == "plist" })
        }
        return urls
    }

    public func createBaseline(for urls: [URL]? = nil) throws -> [FIMEntry] {
        let targets = urls ?? defaultWatchedFiles()
        var entries: [FIMEntry] = []
        for url in targets {
            guard let sha = MalwareScannerService.sha256Hex(of: url) else { continue }
            entries.append(
                FIMEntry(path: url.path, baselineSHA256: sha, currentSHA256: sha, status: .intact)
            )
        }
        try save(entries)
        return entries
    }

    public func loadBaseline() -> [FIMEntry] {
        guard let data = try? Data(contentsOf: baselineURL),
              let entries = try? JSONDecoder().decode([FIMEntry].self, from: data) else {
            return []
        }
        return entries
    }

    public func verifyIntegrity() -> [FIMEntry] {
        let baseline = loadBaseline()
        return baseline.map { entry in
            var copy = entry
            let url = URL(fileURLWithPath: entry.path)
            if !FileManager.default.fileExists(atPath: entry.path) {
                copy.currentSHA256 = nil
                copy.status = .missing
            } else if let currentSHA = MalwareScannerService.sha256Hex(of: url) {
                copy.currentSHA256 = currentSHA
                copy.status = (currentSHA == entry.baselineSHA256) ? .intact : .modified
            } else {
                copy.status = .missing
            }
            return copy
        }
    }

    public func addFileToBaseline(_ url: URL) throws -> [FIMEntry] {
        guard let sha = MalwareScannerService.sha256Hex(of: url) else {
            throw SafetyError.fileNotFound(url.path)
        }
        var entries = loadBaseline()
        entries.removeAll { $0.path == url.path }
        entries.append(FIMEntry(path: url.path, baselineSHA256: sha, currentSHA256: sha, status: .intact))
        try save(entries)
        return entries
    }

    private func save(_ entries: [FIMEntry]) throws {
        try FileManager.default.createDirectory(
            at: baselineURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let data = try JSONEncoder().encode(entries)
        try data.write(to: baselineURL, options: .atomic)
    }
}

// MARK: - Local Rollback Snapshots (Ransomware Recovery)

public struct LocalSnapshotService: Sendable {
    public let snapshotsDirectory: URL
    private let indexURL: URL

    public init(snapshotsDirectory: URL? = nil) {
        let base = snapshotsDirectory
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support/CleanMac/Snapshots")
        self.snapshotsDirectory = base
        self.indexURL = base.appendingPathComponent("snapshots_index.json")
    }

    public func listSnapshots() -> [LocalSnapshotInfo] {
        guard let data = try? Data(contentsOf: indexURL),
              let items = try? JSONDecoder().decode([LocalSnapshotInfo].self, from: data) else {
            return []
        }
        return items.sorted { $0.createdAt > $1.createdAt }
    }

    public func createSnapshot(of folderURL: URL) throws -> LocalSnapshotInfo {
        let fm = FileManager.default
        try fm.createDirectory(at: snapshotsDirectory, withIntermediateDirectories: true)

        let id = UUID()
        let dest = snapshotsDirectory.appendingPathComponent("\(id.uuidString)-\(folderURL.lastPathComponent)")
        try fm.copyItem(at: folderURL, to: dest)

        var fileCount = 0
        if let enumerator = fm.enumerator(at: dest, includingPropertiesForKeys: [.isRegularFileKey]) {
            for case let file as URL in enumerator {
                if (try? file.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true {
                    fileCount += 1
                }
            }
        }
        let size = SafetyGuard.allocatedSize(of: dest)

        let info = LocalSnapshotInfo(
            id: id,
            label: folderURL.lastPathComponent,
            sourcePath: folderURL.path,
            snapshotPath: dest.path,
            fileCount: fileCount,
            totalBytes: size
        )
        var list = listSnapshots()
        list.insert(info, at: 0)
        try save(list)
        return info
    }

    /// Restores files from a protected snapshot back into its original folder.
    public func restoreSnapshot(_ info: LocalSnapshotInfo) throws -> Int {
        let fm = FileManager.default
        let sourceSnap = URL(fileURLWithPath: info.snapshotPath)
        let targetDir = URL(fileURLWithPath: info.sourcePath)
        try fm.createDirectory(at: targetDir, withIntermediateDirectories: true)

        var restoredCount = 0
        guard let enumerator = fm.enumerator(
            at: sourceSnap,
            includingPropertiesForKeys: [.isRegularFileKey, .isDirectoryKey]
        ) else {
            return 0
        }

        let basePath = sourceSnap.standardizedFileURL.path
        for case let itemURL as URL in enumerator {
            guard let vals = try? itemURL.resourceValues(forKeys: [.isRegularFileKey]),
                  vals.isRegularFile == true else { continue }
            let full = itemURL.standardizedFileURL.path
            guard full.hasPrefix(basePath + "/") else { continue }
            let rel = String(full.dropFirst(basePath.count + 1))
            let destFile = targetDir.appendingPathComponent(rel)
            try fm.createDirectory(at: destFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            if fm.fileExists(atPath: destFile.path) {
                try fm.removeItem(at: destFile)
            }
            try fm.copyItem(at: itemURL, to: destFile)
            restoredCount += 1
        }
        return restoredCount
    }

    public func deleteSnapshot(_ info: LocalSnapshotInfo) throws {
        let snapURL = URL(fileURLWithPath: info.snapshotPath)
        if FileManager.default.fileExists(atPath: snapURL.path) {
            try FileManager.default.removeItem(at: snapURL)
        }
        var list = listSnapshots()
        list.removeAll { $0.id == info.id }
        try save(list)
    }

    private func save(_ list: [LocalSnapshotInfo]) throws {
        try FileManager.default.createDirectory(at: snapshotsDirectory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(list)
        try data.write(to: indexURL, options: .atomic)
    }
}
