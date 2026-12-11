import Foundation

// MARK: - Space Lens Scanner

public struct SpaceLensScanner: Sendable {
    public init() {}

    /// Scans a directory and computes sizes of its immediate children, returning a sorted `SpaceNode`.
    public func scanDirectory(
        _ rootURL: URL,
        maxDepth: Int = 2,
        onProgress: (@Sendable (String) -> Void)? = nil
    ) async -> SpaceNode {
        buildNode(at: rootURL, currentDepth: 0, maxDepth: maxDepth, onProgress: onProgress)
    }

    private func buildNode(
        at url: URL,
        currentDepth: Int,
        maxDepth: Int,
        onProgress: (@Sendable (String) -> Void)?
    ) -> SpaceNode {
        let fm = FileManager.default
        let keys: Set<URLResourceKey> = [
            .isDirectoryKey,
            .isSymbolicLinkKey,
            .isPackageKey,
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
            .fileSizeKey
        ]

        guard let values = try? url.resourceValues(forKeys: keys) else {
            return SpaceNode(name: url.lastPathComponent, url: url, size: 0, isDirectory: false)
        }

        if values.isSymbolicLink == true {
            return SpaceNode(name: url.lastPathComponent, url: url, size: 0, isDirectory: false)
        }

        let isDir = values.isDirectory == true
        let isPackage = values.isPackage == true

        if !isDir || isPackage {
            let size: Int64 = isPackage
                ? SafetyGuard.packageSize(of: url)
                : Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? values.fileSize ?? 0)
            return SpaceNode(name: url.lastPathComponent, url: url, size: size, isDirectory: false)
        }

        if currentDepth >= maxDepth {
            let size = SafetyGuard.allocatedSize(of: url)
            let count = (try? fm.contentsOfDirectory(atPath: url.path).count) ?? 0
            return SpaceNode(
                name: url.lastPathComponent,
                url: url,
                size: size,
                isDirectory: true,
                childCount: count,
                children: []
            )
        }

        guard let contents = try? fm.contentsOfDirectory(
            at: url,
            includingPropertiesForKeys: Array(keys),
            options: [.skipsHiddenFiles]
        ) else {
            return SpaceNode(name: url.lastPathComponent, url: url, size: 0, isDirectory: true)
        }

        var children: [SpaceNode] = []
        var totalSize: Int64 = 0

        for childURL in contents {
            if Task.isCancelled { break }
            if currentDepth == 0 {
                onProgress?("Analyzing \(childURL.lastPathComponent)…")
            }
            let childNode = buildNode(
                at: childURL,
                currentDepth: currentDepth + 1,
                maxDepth: maxDepth,
                onProgress: nil
            )
            if childNode.size > 0 || childNode.isDirectory {
                children.append(childNode)
                totalSize += childNode.size
            }
        }

        children.sort { $0.size > $1.size }
        return SpaceNode(
            name: url.lastPathComponent.isEmpty ? url.path : url.lastPathComponent,
            url: url,
            size: totalSize,
            isDirectory: true,
            childCount: children.count,
            children: children
        )
    }
}

// MARK: - Large & Old Files Scanner

public struct LargeFilesScanner: Sendable {
    public init() {}

    /// Scans `rootURL` recursively for files >= `minimumSizeBytes` (default 50 MB).
    /// Skips `Library`, hidden directories, `.app` packages, and symlinks by default so results stay clean and user-actionable.
    public func scan(
        in rootURL: URL,
        minimumSizeBytes: Int64 = 50 * 1024 * 1024,
        includeLibrary: Bool = false,
        maxResults: Int = 500,
        onProgress: (@Sendable (String) -> Void)? = nil
    ) async -> [LargeFileItem] {
        scanSync(
            in: rootURL,
            minimumSizeBytes: minimumSizeBytes,
            includeLibrary: includeLibrary,
            maxResults: maxResults,
            onProgress: onProgress
        )
    }

    private func scanSync(
        in rootURL: URL,
        minimumSizeBytes: Int64,
        includeLibrary: Bool,
        maxResults: Int,
        onProgress: (@Sendable (String) -> Void)?
    ) -> [LargeFileItem] {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [
            .isRegularFileKey,
            .isDirectoryKey,
            .isSymbolicLinkKey,
            .isPackageKey,
            .totalFileAllocatedSizeKey,
            .fileAllocatedSizeKey,
            .fileSizeKey,
            .contentModificationDateKey,
            .contentAccessDateKey
        ]

        guard let enumerator = fm.enumerator(
            at: rootURL,
            includingPropertiesForKeys: keys,
            options: [.skipsPackageDescendants, .skipsHiddenFiles],
            errorHandler: { _, _ in true }
        ) else {
            return []
        }

        var found: [LargeFileItem] = []
        var visited = 0

        for case let fileURL as URL in enumerator {
            if Task.isCancelled { break }
            visited += 1
            if visited % 400 == 0 {
                onProgress?("Scanned \(visited) items • Found \(found.count) large files…")
            }

            guard let values = try? fileURL.resourceValues(forKeys: Set(keys)) else { continue }

            if values.isSymbolicLink == true {
                enumerator.skipDescendants()
                continue
            }

            if values.isDirectory == true {
                let name = fileURL.lastPathComponent
                if !includeLibrary && name == "Library" {
                    enumerator.skipDescendants()
                    continue
                }
                if name == ".git" || name == "node_modules" || name == ".Trash" {
                    enumerator.skipDescendants()
                    continue
                }
                continue
            }

            guard values.isRegularFile == true else { continue }

            let size = Int64(values.totalFileAllocatedSize ?? values.fileAllocatedSize ?? values.fileSize ?? 0)
            guard size >= minimumSizeBytes else { continue }

            let modDate = values.contentModificationDate ?? Date()
            let accDate = values.contentAccessDate ?? modDate
            let type = LargeFileType.classify(extension: fileURL.pathExtension)

            found.append(
                LargeFileItem(
                    name: fileURL.lastPathComponent,
                    url: fileURL,
                    size: size,
                    modifiedDate: modDate,
                    accessedDate: accDate,
                    fileType: type,
                    isSelected: false
                )
            )
        }

        found.sort { $0.size > $1.size }
        if found.count > maxResults {
            return Array(found.prefix(maxResults))
        }
        return found
    }
}
