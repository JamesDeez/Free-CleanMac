import Foundation

public enum MaintenanceTaskKind: String, CaseIterable, Identifiable, Sendable {
    case flushDNS = "Flush DNS Cache"
    case resetQuickLook = "Reset Quick Look Cache"
    case rebuildLaunchServices = "Rebuild Launch Services"
    case restartFinder = "Restart Finder"
    case restartDock = "Restart Dock"
    case diskHealthInfo = "Inspect Startup Disk Health"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .flushDNS: return "network"
        case .resetQuickLook: return "eye.fill"
        case .rebuildLaunchServices: return "arrow.triangle.2.circlepath"
        case .restartFinder: return "face.smiling"
        case .restartDock: return "dock.rectangle"
        case .diskHealthInfo: return "internaldrive.fill"
        }
    }

    public var description: String {
        switch self {
        case .flushDNS:
            return "Clears local DNS resolver cache to resolve stale hostnames and connection glitches."
        case .resetQuickLook:
            return "Clears cached Finder & Quick Look file previews to fix broken thumbnails."
        case .rebuildLaunchServices:
            return "Refreshes macOS file-type associations and removes duplicate 'Open With' entries."
        case .restartFinder:
            return "Relaunches Finder cleanly if windows freeze or sidebar volumes are stuck."
        case .restartDock:
            return "Relaunches the macOS Dock and Mission Control UI cleanly."
        case .diskHealthInfo:
            return "Queries diskutil for startup volume APFS & S.M.A.R.T. health metadata."
        }
    }
}

public struct MaintenanceTaskResult: Identifiable, Sendable {
    public let id = UUID()
    public let task: MaintenanceTaskKind
    public let succeeded: Bool
    public let output: String
    public let timestamp: Date

    public init(task: MaintenanceTaskKind, succeeded: Bool, output: String, timestamp: Date = Date()) {
        self.task = task
        self.succeeded = succeeded
        self.output = output
        self.timestamp = timestamp
    }
}

public struct MaintenanceService: Sendable {
    public init() {}

    public func run(_ task: MaintenanceTaskKind) async -> MaintenanceTaskResult {
        switch task {
        case .flushDNS:
            let res = runProcess("/usr/bin/dscacheutil", arguments: ["-flushcache"])
            if res.exitCode == 0 {
                return MaintenanceTaskResult(
                    task: task,
                    succeeded: true,
                    output: "Local DNS cache flushed via dscacheutil."
                )
            } else {
                return MaintenanceTaskResult(task: task, succeeded: false, output: res.output)
            }

        case .resetQuickLook:
            let res = runProcess("/usr/bin/qlmanage", arguments: ["-r", "cache"])
            return MaintenanceTaskResult(
                task: task,
                succeeded: res.exitCode == 0,
                output: res.output.isEmpty ? "Quick Look thumbnail cache reset." : res.output
            )

        case .rebuildLaunchServices:
            let lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
            let res = runProcess(lsregister, arguments: ["-r", "-domain", "local", "-domain", "user"])
            return MaintenanceTaskResult(
                task: task,
                succeeded: res.exitCode == 0,
                output: res.exitCode == 0
                    ? "Launch Services database refreshed for local and user domains."
                    : res.output
            )

        case .restartFinder:
            let res = runProcess("/usr/bin/killall", arguments: ["Finder"])
            return MaintenanceTaskResult(
                task: task,
                succeeded: res.exitCode == 0,
                output: res.exitCode == 0 ? "Finder relaunched successfully." : res.output
            )

        case .restartDock:
            let res = runProcess("/usr/bin/killall", arguments: ["Dock"])
            return MaintenanceTaskResult(
                task: task,
                succeeded: res.exitCode == 0,
                output: res.output.isEmpty ? "Dock relaunched successfully." : res.output
            )

        case .diskHealthInfo:
            let res = runProcess("/usr/sbin/diskutil", arguments: ["info", "/"])
            let filtered = res.output
                .split(separator: "\n")
                .filter { line in
                    let l = line.lowercased()
                    return l.contains("volume name")
                        || l.contains("file system")
                        || l.contains("smart status")
                        || l.contains("solid state")
                        || l.contains("container free space")
                        || l.contains("container total space")
                        || l.contains("filevault")
                }
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .joined(separator: "\n")
            return MaintenanceTaskResult(
                task: task,
                succeeded: res.exitCode == 0,
                output: filtered.isEmpty ? res.output : filtered
            )
        }
    }

    private func runProcess(_ path: String, arguments: [String]) -> (exitCode: Int32, output: String) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: path)
        proc.arguments = arguments

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        do {
            try proc.run()
            let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()

            let stdout = String(data: outData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let stderr = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let combined = [stdout, stderr].filter { !$0.isEmpty }.joined(separator: "\n")
            return (proc.terminationStatus, combined)
        } catch {
            return (-1, error.localizedDescription)
        }
    }
}

// MARK: - Native macOS Network Speed Test (Apple networkQuality)

public struct SpeedTestResult: Sendable, Equatable {
    public let downloadMbps: Double
    public let uploadMbps: Double
    public let responsivenessRPM: Int?
    public let timestamp: Date

    public init(
        downloadMbps: Double,
        uploadMbps: Double,
        responsivenessRPM: Int? = nil,
        timestamp: Date = Date()
    ) {
        self.downloadMbps = downloadMbps
        self.uploadMbps = uploadMbps
        self.responsivenessRPM = responsivenessRPM
        self.timestamp = timestamp
    }
}

public enum SpeedTestError: LocalizedError, Sendable {
    case toolUnavailable
    case failed(String)
    case invalidOutput

    public var errorDescription: String? {
        switch self {
        case .toolUnavailable:
            return "macOS networkQuality tool is unavailable."
        case .failed(let msg):
            return msg.isEmpty ? "Speed test failed. Check your internet connection." : msg
        case .invalidOutput:
            return "Could not parse speed test results."
        }
    }
}

public struct NetworkSpeedTestService: Sendable {
    public init() {}

    public func runSpeedTest(maxSeconds: Int = 10) async throws -> SpeedTestResult {
        let toolPath = "/usr/bin/networkQuality"
        guard FileManager.default.isExecutableFile(atPath: toolPath) else {
            throw SpeedTestError.toolUnavailable
        }

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: toolPath)
        proc.arguments = ["-c", "-M", "\(maxSeconds)"]

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    do {
                        try proc.run()
                        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
                        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
                        proc.waitUntilExit()

                        if Task.isCancelled {
                            continuation.resume(throwing: CancellationError())
                            return
                        }

                        guard proc.terminationStatus == 0 else {
                            let errText = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                            continuation.resume(throwing: SpeedTestError.failed(errText))
                            return
                        }

                        let parsed = try Self.parseNetworkQualityJSON(outData)
                        continuation.resume(returning: parsed)
                    } catch {
                        continuation.resume(throwing: error)
                    }
                }
            }
        } onCancel: {
            if proc.isRunning {
                proc.terminate()
            }
        }
    }

    public static func parseNetworkQualityJSON(_ data: Data) throws -> SpeedTestResult {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw SpeedTestError.invalidOutput
        }
        guard let dlBps = obj["dl_throughput"] as? Double,
              let ulBps = obj["ul_throughput"] as? Double else {
            throw SpeedTestError.invalidOutput
        }
        let rpm: Int?
        if let r = obj["responsiveness"] as? Double {
            rpm = Int(round(r))
        } else if let r = obj["responsiveness"] as? Int {
            rpm = r
        } else {
            rpm = nil
        }
        return SpeedTestResult(
            downloadMbps: dlBps / 1_000_000.0,
            uploadMbps: ulBps / 1_000_000.0,
            responsivenessRPM: rpm
        )
    }
}
