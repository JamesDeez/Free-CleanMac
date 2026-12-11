import Foundation

// MARK: - Malware, Heuristics & Quarantine

public enum ThreatSeverity: String, Codable, CaseIterable, Sendable, Comparable {
    case low = "Low"
    case medium = "Medium"
    case high = "High"
    case critical = "Critical"

    private var rank: Int {
        switch self {
        case .low: return 0
        case .medium: return 1
        case .high: return 2
        case .critical: return 3
        }
    }

    public static func < (lhs: ThreatSeverity, rhs: ThreatSeverity) -> Bool {
        lhs.rank < rhs.rank
    }
}

public enum ThreatCategory: String, Codable, Sendable {
    case signatureMatch = "Signature Match"
    case heuristicEntropy = "High-Entropy Packed Binary"
    case suspiciousScript = "Suspicious Script Pattern"
    case brokenSignature = "Tampered / Invalid Code Signature"
    case filelessProcess = "Suspicious In-Memory Process"
    case dlpLeak = "Sensitive Data Exposure"
}

public struct ThreatFinding: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let title: String
    public let targetPath: String
    public let url: URL?
    public let pid: Int32?
    public let category: ThreatCategory
    public let severity: ThreatSeverity
    public let detail: String
    public let sha256: String?
    public let entropy: Double?

    public init(
        id: UUID = UUID(),
        title: String,
        targetPath: String,
        url: URL? = nil,
        pid: Int32? = nil,
        category: ThreatCategory,
        severity: ThreatSeverity,
        detail: String,
        sha256: String? = nil,
        entropy: Double? = nil
    ) {
        self.id = id
        self.title = title
        self.targetPath = targetPath
        self.url = url
        self.pid = pid
        self.category = category
        self.severity = severity
        self.detail = detail
        self.sha256 = sha256
        self.entropy = entropy
    }
}

public struct QuarantineEntry: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let originalName: String
    public let originalPath: String
    public let encryptedBlobName: String
    public let sha256: String
    public let reason: String
    public let originalSize: Int64
    public let quarantinedAt: Date

    public init(
        id: UUID = UUID(),
        originalName: String,
        originalPath: String,
        encryptedBlobName: String,
        sha256: String,
        reason: String,
        originalSize: Int64,
        quarantinedAt: Date = Date()
    ) {
        self.id = id
        self.originalName = originalName
        self.originalPath = originalPath
        self.encryptedBlobName = encryptedBlobName
        self.sha256 = sha256
        self.reason = reason
        self.originalSize = originalSize
        self.quarantinedAt = quarantinedAt
    }
}

// MARK: - Ransomware Defense, Honeypots, FIM & Snapshots

public enum FIMStatus: String, Codable, Sendable {
    case intact = "Intact"
    case modified = "Modified"
    case missing = "Deleted"
    case newlyAdded = "Added"
}

public struct FIMEntry: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let path: String
    public let baselineSHA256: String
    public var currentSHA256: String?
    public var status: FIMStatus
    public let baselinedAt: Date

    public var displayName: String {
        URL(fileURLWithPath: path).lastPathComponent
    }

    public init(
        id: UUID = UUID(),
        path: String,
        baselineSHA256: String,
        currentSHA256: String? = nil,
        status: FIMStatus = .intact,
        baselinedAt: Date = Date()
    ) {
        self.id = id
        self.path = path
        self.baselineSHA256 = baselineSHA256
        self.currentSHA256 = currentSHA256
        self.status = status
        self.baselinedAt = baselinedAt
    }
}

public struct HoneypotAlert: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let canaryPath: String
    public let eventDescription: String
    public let suspectProcesses: [String]
    public let timestamp: Date

    public init(
        id: UUID = UUID(),
        canaryPath: String,
        eventDescription: String,
        suspectProcesses: [String] = [],
        timestamp: Date = Date()
    ) {
        self.id = id
        self.canaryPath = canaryPath
        self.eventDescription = eventDescription
        self.suspectProcesses = suspectProcesses
        self.timestamp = timestamp
    }
}

public struct LocalSnapshotInfo: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public let label: String
    public let sourcePath: String
    public let snapshotPath: String
    public let fileCount: Int
    public let totalBytes: Int64
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        label: String,
        sourcePath: String,
        snapshotPath: String,
        fileCount: Int,
        totalBytes: Int64,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.label = label
        self.sourcePath = sourcePath
        self.snapshotPath = snapshotPath
        self.fileCount = fileCount
        self.totalBytes = totalBytes
        self.createdAt = createdAt
    }
}

// MARK: - Network & EDR Telemetry

public struct NetworkSocketItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let pid: Int32
    public let processName: String
    public let protocolName: String
    public let endpoint: String
    public let state: String

    public init(pid: Int32, processName: String, protocolName: String, endpoint: String, state: String) {
        self.id = "\(pid)-\(protocolName)-\(endpoint)-\(state)"
        self.pid = pid
        self.processName = processName
        self.protocolName = protocolName
        self.endpoint = endpoint
        self.state = state
    }
}

public struct LANDeviceItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let hostname: String
    public let ipAddress: String
    public let macAddress: String
    public let interfaceName: String
    public let isSpoofSuspect: Bool

    public init(
        hostname: String,
        ipAddress: String,
        macAddress: String,
        interfaceName: String,
        isSpoofSuspect: Bool = false
    ) {
        self.id = "\(ipAddress)-\(macAddress)-\(interfaceName)"
        self.hostname = hostname
        self.ipAddress = ipAddress
        self.macAddress = macAddress
        self.interfaceName = interfaceName
        self.isSpoofSuspect = isSpoofSuspect
    }
}

// MARK: - System Hardening, DLP & Password Vault

public enum PostureState: String, Sendable {
    case protected = "Protected"
    case warning = "Needs Attention"
    case unknown = "Unavailable"
}

public struct SecurityPostureCheck: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let iconName: String
    public let state: PostureState
    public let summary: String
    public let recommendation: String

    public init(
        id: String,
        name: String,
        iconName: String,
        state: PostureState,
        summary: String,
        recommendation: String
    ) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.state = state
        self.summary = summary
        self.recommendation = recommendation
    }
}

public struct ClipboardSensitiveAlert: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let secretType: String
    public let redactedPreview: String
    public let detectedAt: Date

    public init(id: UUID = UUID(), secretType: String, redactedPreview: String, detectedAt: Date = Date()) {
        self.id = id
        self.secretType = secretType
        self.redactedPreview = redactedPreview
        self.detectedAt = detectedAt
    }
}

public struct VaultCredential: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var title: String
    public var username: String
    public var password: String
    public var url: String
    public var notes: String
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        username: String,
        password: String,
        url: String = "",
        notes: String = "",
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.username = username
        self.password = password
        self.url = url
        self.notes = notes
        self.updatedAt = updatedAt
    }
}
