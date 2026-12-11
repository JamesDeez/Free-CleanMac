import Foundation

public enum LiveShieldEventKind: String, Sendable {
    case downloadScanned = "Download Scanned"
    case appLaunched = "App Verified"
    case threatBlocked = "Threat Detected"
    case quarantined = "Auto-Quarantined"
    case usbScanned = "USB Drive Scanned"
    case processAlert = "Process Alert"
}

public struct LiveShieldEvent: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let kind: LiveShieldEventKind
    public let title: String
    public let detail: String
    public let isThreat: Bool
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        kind: LiveShieldEventKind,
        title: String,
        detail: String,
        isThreat: Bool = false,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.kind = kind
        self.title = title
        self.detail = detail
        self.isThreat = isThreat
        self.timestamp = timestamp
    }
}

/// Watches one or more directories (e.g. ~/Downloads, ~/Desktop) in real time using DispatchSource
/// and invokes `onNewFile` whenever a newly completed file appears (ignoring browser partial downloads).
public final class LiveDirectoryWatcher: @unchecked Sendable {
    private let lock = NSLock()
    private var sources: [DispatchSourceFileSystemObject] = []
    private var knownFilesByDir: [URL: Set<String>] = [:]
    private let queue = DispatchQueue(label: "com.local.CleanMac.LiveDirectoryWatcher", qos: .utility)

    private static let ignoredSuffixes: [String] = [
        ".crdownload",
        ".download",
        ".part",
        ".tmp",
        ".opdownload",
        ".filepart"
    ]

    public private(set) var isRunning = false

    public init() {}

    public func start(
        watching directories: [URL],
        onNewFile: @escaping @Sendable (URL) -> Void
    ) {
        stop()

        let fm = FileManager.default
        var newSources: [DispatchSourceFileSystemObject] = []
        var initialMap: [URL: Set<String>] = [:]

        for dir in directories {
            guard fm.fileExists(atPath: dir.path) else { continue }
            let existing = Self.listRegularAndPackageNames(in: dir)
            initialMap[dir] = existing

            let fd = open(dir.path, O_EVTONLY)
            guard fd >= 0 else { continue }

            let source = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fd,
                eventMask: [.write, .extend, .rename],
                queue: queue
            )
            source.setEventHandler { [weak self] in
                guard let self else { return }
                self.checkDirectoryForNewFiles(dir, onNewFile: onNewFile)
            }
            source.setCancelHandler {
                close(fd)
            }
            source.resume()
            newSources.append(source)
        }

        lock.lock()
        self.knownFilesByDir = initialMap
        self.sources = newSources
        self.isRunning = !newSources.isEmpty
        lock.unlock()
    }

    public func stop() {
        lock.lock()
        let active = sources
        sources = []
        knownFilesByDir = [:]
        isRunning = false
        lock.unlock()

        for src in active {
            src.cancel()
        }
    }

    /// Manually triggers a diff sweep (useful as a fallback or in tests).
    public func sweepNow(onNewFile: @escaping @Sendable (URL) -> Void) {
        lock.lock()
        let dirs = Array(knownFilesByDir.keys)
        lock.unlock()
        for dir in dirs {
            checkDirectoryForNewFiles(dir, onNewFile: onNewFile)
        }
    }

    private func checkDirectoryForNewFiles(_ dir: URL, onNewFile: @escaping @Sendable (URL) -> Void) {
        let current = Self.listRegularAndPackageNames(in: dir)

        lock.lock()
        let previous = knownFilesByDir[dir] ?? []
        knownFilesByDir[dir] = current
        lock.unlock()

        let added = current.subtracting(previous)
        for name in added.sorted() {
            if Self.shouldIgnore(filename: name) { continue }
            let fileURL = dir.appendingPathComponent(name)
            onNewFile(fileURL)
        }
    }

    public static func shouldIgnore(filename: String) -> Bool {
        if filename.hasPrefix(".") { return true }
        let lower = filename.lowercased()
        for suffix in ignoredSuffixes {
            if lower.hasSuffix(suffix) { return true }
        }
        return false
    }

    private static func listRegularAndPackageNames(in directory: URL) -> Set<String> {
        guard let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else {
            return []
        }
        return Set(names.filter { !shouldIgnore(filename: $0) })
    }

    deinit {
        stop()
    }
}
