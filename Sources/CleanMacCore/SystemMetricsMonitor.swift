import Foundation
import Darwin
import IOKit
import IOKit.ps
import AppKit
import CoreWLAN

/// Collects real-time macOS CPU, RAM, Pressure, Disk, Battery, Network, External Drives, and top process metrics.
public final class SystemMetricsCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var previousCPUTicks: (user: UInt64, system: UInt64, idle: UInt64, nice: UInt64)?
    private var previousNetworkSample: (bytesIn: UInt64, bytesOut: UInt64, time: Date)?
    private let cachedMacName: String

    public init() {
        self.cachedMacName = Self.detectMacModelName()
    }

    public func sample(includeTopProcesses: Bool = true) -> SystemMetricsSnapshot {
        let now = Date()
        let cpu = sampleCPU()
        let memory = sampleMemory()
        let disk = sampleDisk()
        let battery = sampleBattery()
        let batteryDetails = sampleBatteryHardwareDetails(batteryPercent: battery.percent, isCharging: battery.isCharging)
        let network = sampleNetwork(now: now)
        let netInfo = sampleNetworkInfo()
        let drives = sampleExternalDrives()
        let (processes, energyConsumers) = includeTopProcesses
            ? sampleProcessesAndEnergy(batteryDetails: batteryDetails)
            : ([], [])

        return SystemMetricsSnapshot(
            timestamp: now,
            cpuUsagePercent: cpu.total,
            cpuUserPercent: cpu.user,
            cpuSystemPercent: cpu.system,
            memoryTotalBytes: memory.total,
            memoryUsedBytes: memory.used,
            memoryActiveBytes: memory.active,
            memoryWiredBytes: memory.wired,
            memoryCompressedBytes: memory.compressed,
            memoryPressurePercent: memory.pressurePercent,
            diskTotalBytes: disk.total,
            diskAvailableBytes: disk.available,
            diskUsedBytes: disk.used,
            batteryPercent: battery.percent,
            batteryIsCharging: battery.isCharging,
            batteryTimeDescription: battery.timeDescription,
            batteryDetails: batteryDetails,
            topEnergyConsumers: energyConsumers,
            networkName: netInfo.name,
            networkConnectionType: netInfo.connectionType,
            wifiSecurityLabel: netInfo.securityLabel,
            wifiSecurityRating: netInfo.securityRating,
            networkInBytesPerSec: network.inPerSec,
            networkOutBytesPerSec: network.outPerSec,
            networkTotalInBytes: network.totalIn,
            networkTotalOutBytes: network.totalOut,
            externalDrives: drives,
            macDisplayName: cachedMacName,
            topProcesses: processes
        )
    }

    // MARK: - Mac Model Name

    private static func detectMacModelName() -> String {
        if let hostName = Host.current().localizedName, !hostName.isEmpty {
            // Strip Bonjour duplicate suffix like " (2)" if present
            let cleaned = hostName.replacingOccurrences(
                of: #"\s*\(\d+\)$"#,
                with: "",
                options: .regularExpression
            )
            return cleaned
        }
        return "Your Mac"
    }

    // MARK: - CPU (Mach host_processor_info)

    private func sampleCPU() -> (total: Double, user: Double, system: Double) {
        var numCPUs: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &numCPUs,
            &cpuInfo,
            &numCPUInfo
        )
        guard result == KERN_SUCCESS, let info = cpuInfo else {
            return (0, 0, 0)
        }
        defer {
            let size = vm_size_t(numCPUInfo) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), size)
        }

        var user: UInt64 = 0
        var system: UInt64 = 0
        var idle: UInt64 = 0
        var nice: UInt64 = 0

        let stride = Int(CPU_STATE_MAX)
        for cpu in 0..<Int(numCPUs) {
            let base = cpu * stride
            user += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_USER)]))
            system += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_SYSTEM)]))
            idle += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_IDLE)]))
            nice += UInt64(UInt32(bitPattern: info[base + Int(CPU_STATE_NICE)]))
        }

        lock.lock()
        let prev = previousCPUTicks
        previousCPUTicks = (user, system, idle, nice)
        lock.unlock()

        guard let prev else {
            return (0, 0, 0)
        }

        let dUser = user >= prev.user ? user - prev.user : 0
        let dSystem = system >= prev.system ? system - prev.system : 0
        let dIdle = idle >= prev.idle ? idle - prev.idle : 0
        let dNice = nice >= prev.nice ? nice - prev.nice : 0

        let totalTicks = Double(dUser + dSystem + dIdle + dNice)
        guard totalTicks > 0 else { return (0, 0, 0) }

        let userPct = (Double(dUser + dNice) / totalTicks) * 100.0
        let sysPct = (Double(dSystem) / totalTicks) * 100.0
        return (min(100, userPct + sysPct), min(100, userPct), min(100, sysPct))
    }

    // MARK: - Memory & Memory Pressure (sysctl + host_statistics64)

    private func sampleMemory() -> (total: UInt64, used: UInt64, active: UInt64, wired: UInt64, compressed: UInt64, pressurePercent: Double) {
        let total = ProcessInfo.processInfo.physicalMemory

        var vmStats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride)

        let kr = withUnsafeMutablePointer(to: &vmStats) { ptr in
            ptr.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { intPtr in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, intPtr, &count)
            }
        }
        guard kr == KERN_SUCCESS else {
            return (total, 0, 0, 0, 0, 0)
        }

        let pageSize = UInt64(vm_kernel_page_size)
        let active = UInt64(vmStats.active_count) * pageSize
        let wired = UInt64(vmStats.wire_count) * pageSize
        let compressed = UInt64(vmStats.compressor_page_count) * pageSize
        let internalApp = UInt64(vmStats.internal_page_count) * pageSize
        let purgeable = UInt64(vmStats.purgeable_count) * pageSize

        let appMemory = internalApp >= purgeable ? internalApp - purgeable : active
        let used = min(total, appMemory + wired + compressed)

        // macOS reports free-memory pressure percentage via kern.memorystatus_vm_pressure_level / vm_page_free_target.
        // Wired + compressed vs total memory closely mirrors Activity Monitor's Memory Pressure percentage on Apple Silicon.
        let pressureBytes = wired + compressed
        var freePct: Int32 = 0
        var freeSize = MemoryLayout<Int32>.size
        let pressurePercent: Double
        if sysctlbyname("vm.page_free_wanted", &freePct, &freeSize, nil, 0) == 0, total > 0 {
            let baseRatio = (Double(pressureBytes) / Double(total)) * 100.0
            let swapWeight = Double(vmStats.swapouts) > 0 ? min(15.0, Double(compressed) / Double(total) * 40.0) : 0
            pressurePercent = min(100, max(1, baseRatio + swapWeight))
        } else if total > 0 {
            pressurePercent = min(100, (Double(pressureBytes) / Double(total)) * 100.0)
        } else {
            pressurePercent = 0
        }

        return (total, used, active, wired, compressed, pressurePercent)
    }

    // MARK: - Disk

    private func sampleDisk() -> (total: Int64, available: Int64, used: Int64) {
        let rootURL = URL(fileURLWithPath: "/")
        let keys: Set<URLResourceKey> = [
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey
        ]
        guard let values = try? rootURL.resourceValues(forKeys: keys) else {
            return (0, 0, 0)
        }
        let total = Int64(values.volumeTotalCapacity ?? 0)
        let available: Int64
        if let important = values.volumeAvailableCapacityForImportantUsage {
            available = important
        } else {
            available = Int64(values.volumeAvailableCapacity ?? 0)
        }
        let used = max(0, total - available)
        return (total, available, used)
    }

    // MARK: - External Drives

    private func sampleExternalDrives() -> [ExternalDriveInfo] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeIsInternalKey,
            .volumeIsRemovableKey,
            .volumeIsEjectableKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityKey
        ]
        guard let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else {
            return []
        }

        var drives: [ExternalDriveInfo] = []
        for url in urls {
            if url.path == "/" { continue }
            guard let vals = try? url.resourceValues(forKeys: Set(keys)) else { continue }
            let isExternal = (vals.volumeIsInternal == false) || (vals.volumeIsRemovable == true) || (vals.volumeIsEjectable == true)
            guard isExternal else { continue }
            let name = vals.volumeName ?? url.lastPathComponent
            let total = Int64(vals.volumeTotalCapacity ?? 0)
            let avail = Int64(vals.volumeAvailableCapacity ?? 0)
            drives.append(ExternalDriveInfo(name: name, url: url, availableBytes: avail, totalBytes: total))
        }
        return drives
    }

    // MARK: - Battery (IOKit)

    private func sampleBattery() -> (percent: Int?, isCharging: Bool, timeDescription: String) {
        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] else {
            return (nil, false, "AC Power")
        }

        for ps in list {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, ps)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            guard let type = desc[kIOPSTypeKey as String] as? String,
                  type == (kIOPSInternalBatteryType as String) else {
                continue
            }
            let current = desc[kIOPSCurrentCapacityKey as String] as? Int
            let maxCap = desc[kIOPSMaxCapacityKey as String] as? Int
            let isCharging = (desc[kIOPSIsChargingKey as String] as? Bool) ?? false
            let isCharged = (desc[kIOPSIsChargedKey as String] as? Bool) ?? false
            let powerState = desc[kIOPSPowerSourceStateKey as String] as? String

            let timeText: String
            if isCharged || (current == maxCap && powerState == (kIOPSACPowerValue as String)) {
                timeText = "Fully Charged"
            } else if isCharging {
                if let mins = desc[kIOPSTimeToFullChargeKey as String] as? Int, mins > 0 {
                    timeText = formatMinutes(mins, suffix: "to full")
                } else {
                    timeText = "Charging"
                }
            } else {
                if let mins = desc[kIOPSTimeToEmptyKey as String] as? Int, mins > 0 {
                    timeText = formatMinutes(mins, suffix: "remaining")
                } else {
                    let est = IOPSGetTimeRemainingEstimate()
                    if est > 0 {
                        timeText = formatMinutes(Int(est / 60), suffix: "remaining")
                    } else if powerState == (kIOPSACPowerValue as String) {
                        timeText = "Power Adapter"
                    } else {
                        timeText = "Calculating…"
                    }
                }
            }

            if let current, let maxCap, maxCap > 0 {
                let pct = Int(round((Double(current) / Double(maxCap)) * 100.0))
                return (min(100, max(0, pct)), isCharging, timeText)
            }
        }
        return (nil, false, "AC Power")
    }

    private func formatMinutes(_ minutes: Int, suffix: String) -> String {
        let h = minutes / 60
        let m = minutes % 60
        if h > 0 {
            return "\(h)h \(m)m \(suffix)"
        }
        return "\(m)m \(suffix)"
    }

    // MARK: - Network Name, Security & Throughput

    private func sampleNetworkInfo() -> (name: String, connectionType: String, securityLabel: String, securityRating: String) {
        if let wifi = CWWiFiClient.shared().interface(), wifi.powerOn() {
            let ssid = wifi.ssid()
            let sec = wifi.security()
            let (secLabel, rating): (String, String) = {
                switch sec {
                case .wpa3Personal, .wpa3Transition:
                    return ("WPA3 Personal", "Excellent")
                case .wpa3Enterprise:
                    return ("WPA3 Enterprise", "Excellent")
                case .wpa2Personal:
                    return ("WPA2 Personal", "Good")
                case .wpa2Enterprise:
                    return ("WPA2 Enterprise", "Good")
                case .wpaPersonal, .wpaPersonalMixed:
                    return ("WPA Personal", "Fair")
                case .wpaEnterprise, .wpaEnterpriseMixed:
                    return ("WPA Enterprise", "Fair")
                case .none:
                    return ("Open (Unencrypted)", "Weak")
                case .dynamicWEP, .WEP:
                    return ("WEP (Legacy)", "Weak")
                default:
                    return ("Protected Wi-Fi", "Good")
                }
            }()
            if ssid != nil || wifi.wlanChannel() != nil || sec != .unknown {
                return (ssid ?? "Wi-Fi", "Wi-Fi connection", secLabel, rating)
            }
        }

        // Fallback via getifaddrs
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else {
            return ("Offline", "No active connection", "Disconnected", "Offline")
        }
        defer { freeifaddrs(firstAddr) }

        var hasEn0 = false
        var hasOther = false
        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let addr = cursor {
            defer { cursor = addr.pointee.ifa_next }
            guard let sa = addr.pointee.ifa_addr,
                  sa.pointee.sa_family == UInt8(AF_INET) else { continue }
            let flags = Int32(addr.pointee.ifa_flags)
            if (flags & IFF_LOOPBACK) != 0 || (flags & IFF_UP) == 0 { continue }
            let name = String(cString: addr.pointee.ifa_name)
            if name == "en0" {
                hasEn0 = true
            } else if name.hasPrefix("en") {
                hasOther = true
            }
        }
        if hasEn0 { return ("Wi-Fi", "Wi-Fi connection", "Protected Wi-Fi", "Good") }
        if hasOther { return ("Ethernet", "Wired connection", "Wired Network", "Good") }
        return ("Offline", "No active connection", "Disconnected", "Offline")
    }

    private func sampleNetwork(now: Date) -> (inPerSec: Double, outPerSec: Double, totalIn: UInt64, totalOut: UInt64) {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let firstAddr = ifaddr else {
            return (0, 0, 0, 0)
        }
        defer { freeifaddrs(firstAddr) }

        var totalIn: UInt64 = 0
        var totalOut: UInt64 = 0

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let addr = cursor {
            defer { cursor = addr.pointee.ifa_next }
            guard let sa = addr.pointee.ifa_addr, sa.pointee.sa_family == UInt8(AF_LINK) else {
                continue
            }
            let flags = Int32(addr.pointee.ifa_flags)
            if (flags & IFF_LOOPBACK) != 0 || (flags & IFF_UP) == 0 {
                continue
            }
            if let data = addr.pointee.ifa_data?.assumingMemoryBound(to: if_data.self) {
                totalIn += UInt64(data.pointee.ifi_ibytes)
                totalOut += UInt64(data.pointee.ifi_obytes)
            }
        }

        lock.lock()
        let prev = previousNetworkSample
        previousNetworkSample = (totalIn, totalOut, now)
        lock.unlock()

        guard let prev else { return (0, 0, totalIn, totalOut) }
        let dt = now.timeIntervalSince(prev.time)
        guard dt > 0.1 else { return (0, 0, totalIn, totalOut) }

        let dIn = totalIn >= prev.bytesIn ? Double(totalIn - prev.bytesIn) : 0
        let dOut = totalOut >= prev.bytesOut ? Double(totalOut - prev.bytesOut) : 0
        return (dIn / dt, dOut / dt, totalIn, totalOut)
    }

    // MARK: - AppleSmartBattery Hardware Power Details (IOKit)

    private func sampleBatteryHardwareDetails(batteryPercent: Int?, isCharging: Bool) -> BatteryHealthDetails {
        let matching = IOServiceMatching("AppleSmartBattery")
        let service = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard service != 0 else {
            let pct = Double(batteryPercent ?? 100) / 100.0
            let fullWh = 70.0
            return BatteryHealthDetails(
                powerDrawWatts: 10.0,
                remainingWh: fullWh * pct,
                fullCapacityWh: fullWh,
                cycleCount: nil,
                healthPercent: nil,
                isExternalPower: isCharging
            )
        }
        defer { IOObjectRelease(service) }

        var propsRef: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(service, &propsRef, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = propsRef?.takeRetainedValue() as? [String: Any] else {
            return .empty
        }

        let voltageMV = (dict["Voltage"] as? NSNumber)?.doubleValue ?? 11_400.0
        let voltageV = max(9.0, voltageMV / 1000.0)

        let rawAmperage = (dict["InstantAmperage"] as? NSNumber)?.int64Value
            ?? (dict["Amperage"] as? NSNumber)?.int64Value
            ?? 0
        let externalConnected = (dict["ExternalConnected"] as? Bool) ?? isCharging

        // While discharging, Amperage is negative; abs(mA) * V / 1000 = real system draw in Watts
        let measuredWatts: Double
        if !externalConnected && rawAmperage < 0 {
            measuredWatts = min(140.0, max(2.5, (Double(-rawAmperage) / 1000.0) * voltageV))
        } else if rawAmperage != 0 && !externalConnected {
            measuredWatts = min(140.0, max(2.5, (Double(abs(rawAmperage)) / 1000.0) * voltageV))
        } else {
            // While plugged into AC, estimate typical active power draw from battery capacity/idle baseline
            measuredWatts = 11.5
        }

        let rawCurrentMAh = (dict["AppleRawCurrentCapacity"] as? NSNumber)?.doubleValue
            ?? (dict["CurrentCapacity"] as? NSNumber)?.doubleValue
            ?? 4_500.0
        let rawMaxMAh = (dict["AppleRawMaxCapacity"] as? NSNumber)?.doubleValue
            ?? (dict["MaxCapacity"] as? NSNumber)?.doubleValue
            ?? 6_000.0
        let designMAh = (dict["DesignCapacity"] as? NSNumber)?.doubleValue

        let remainingWh = (rawCurrentMAh > 150 ? (rawCurrentMAh / 1000.0) * voltageV : 70.0 * (Double(batteryPercent ?? 100) / 100.0))
        let fullWh = (rawMaxMAh > 150 ? (rawMaxMAh / 1000.0) * voltageV : 70.0)

        let cycleCount = (dict["CycleCount"] as? NSNumber)?.intValue
        let healthPercent: Int?
        if let design = designMAh, design > 150, rawMaxMAh > 150 {
            healthPercent = min(100, max(1, Int(round((rawMaxMAh / design) * 100.0))))
        } else {
            healthPercent = nil
        }

        return BatteryHealthDetails(
            powerDrawWatts: measuredWatts,
            remainingWh: remainingWh,
            fullCapacityWh: fullWh,
            cycleCount: cycleCount,
            healthPercent: healthPercent,
            isExternalPower: externalConnected
        )
    }

    // MARK: - Top Processes & Per-App Energy Impact

    public static func normalizeAppGroupName(fromExecutablePath path: String) -> String {
        // If inside a `.app` bundle, extract the top-level `.app` name (groups Chrome Helpers -> Google Chrome!)
        if let appRange = path.range(of: ".app/") {
            let prefix = String(path[..<appRange.lowerBound])
            let appName = URL(fileURLWithPath: prefix).lastPathComponent
            if !appName.isEmpty {
                return appName
            }
        }
        let base = URL(fileURLWithPath: path).lastPathComponent
        // Group common helper suffixes cleanly
        for suffix in [" Helper (Renderer)", " Helper (GPU)", " Helper (Plugin)", " Helper", " Networking", " Web Content"] {
            if base.hasSuffix(suffix) {
                let trimmed = String(base.dropLast(suffix.count))
                if !trimmed.isEmpty { return trimmed }
            }
        }
        return base
    }

    /// Computes each app's estimated Watt draw and how many hours of battery life it consumes.
    public static func computeEnergyConsumers(
        groupedCPU: [(name: String, cpu: Double, count: Int, bundleID: String?, appURL: URL?, canQuit: Bool)],
        batteryDetails: BatteryHealthDetails,
        limit: Int = 8
    ) -> [EnergyConsumerItem] {
        let activeItems = groupedCPU.filter { $0.cpu >= 0.3 }.sorted { $0.cpu > $1.cpu }
        guard !activeItems.isEmpty else { return [] }

        let totalCPU = activeItems.reduce(0.0) { $0 + $1.cpu }
        let totalSystemWatts = max(4.5, batteryDetails.powerDrawWatts)
        // Roughly 62% of active laptop draw scales with CPU/GPU app workload; ~38% is display & SoC idle baseline
        let baselineWatts = max(2.8, totalSystemWatts * 0.38)
        let workloadWatts = max(1.5, totalSystemWatts - baselineWatts)
        let referenceWh = batteryDetails.remainingWh > 2.0 ? batteryDetails.remainingWh : max(50.0, batteryDetails.fullCapacityWh)

        let projectedCurrentHours = referenceWh / totalSystemWatts

        return activeItems.prefix(limit).map { entry in
            let share = totalCPU > 0 ? (entry.cpu / totalCPU) : 0
            // Also dampen share when overall system CPU is nearly idle (< 25%) so idle apps don't claim huge Watts
            let activityFactor = min(1.0, totalCPU / 35.0)
            let appWatts = workloadWatts * share * activityFactor
            let wattsWithoutApp = max(baselineWatts, totalSystemWatts - appWatts)
            let hoursWithoutApp = referenceWh / wattsWithoutApp
            let hoursCost = max(0, hoursWithoutApp - projectedCurrentHours)

            return EnergyConsumerItem(
                appName: entry.name,
                bundleIdentifier: entry.bundleID,
                appURL: entry.appURL,
                cpuPercent: entry.cpu,
                energySharePercent: min(100, share * 100.0),
                estimatedWatts: appWatts,
                estimatedBatteryHoursImpact: hoursCost,
                processCount: entry.count,
                canQuit: entry.canQuit
            )
        }
    }

    private func sampleProcessesAndEnergy(
        batteryDetails: BatteryHealthDetails,
        limit: Int = 8
    ) -> ([ProcessSnapshot], [EnergyConsumerItem]) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/ps")
        proc.arguments = ["-Arcwwwxo", "pid=,pcpu=,rss=,comm="]

        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = FileHandle.nullDevice

        // Map running GUI apps by display name for icons & Quit button support
        var guiAppsByName: [String: (bundleID: String?, url: URL?)] = [:]
        let ownBundleID = Bundle.main.bundleIdentifier
        for app in NSWorkspace.shared.runningApplications where app.activationPolicy == .regular {
            let name = app.localizedName ?? app.bundleURL?.deletingPathExtension().lastPathComponent
            if let name {
                guiAppsByName[name.lowercased()] = (app.bundleIdentifier, app.bundleURL)
            }
        }

        do {
            try proc.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            proc.waitUntilExit()
            guard let text = String(data: data, encoding: .utf8) else { return ([], []) }

            var topProcs: [ProcessSnapshot] = []
            var grouped: [String: (displayName: String, cpu: Double, count: Int)] = [:]

            for line in text.split(separator: "\n") {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                let parts = trimmed.split(maxSplits: 3, omittingEmptySubsequences: true, whereSeparator: { $0.isWhitespace })
                guard parts.count == 4,
                      let pid = Int32(parts[0]),
                      let cpu = Double(parts[1]),
                      let rssKB = Double(parts[2]) else {
                    continue
                }
                let rawComm = String(parts[3])
                let procName = URL(fileURLWithPath: rawComm).lastPathComponent

                if topProcs.count < limit {
                    topProcs.append(
                        ProcessSnapshot(
                            id: pid,
                            name: procName,
                            cpuPercent: cpu,
                            memoryMB: rssKB / 1024.0
                        )
                    )
                }

                if cpu >= 0.1 {
                    let groupName = Self.normalizeAppGroupName(fromExecutablePath: rawComm)
                    let key = groupName.lowercased()
                    if let existing = grouped[key] {
                        grouped[key] = (existing.displayName, existing.cpu + cpu, existing.count + 1)
                    } else {
                        grouped[key] = (groupName, cpu, 1)
                    }
                }
            }

            let groupedList: [(name: String, cpu: Double, count: Int, bundleID: String?, appURL: URL?, canQuit: Bool)] =
                grouped.values.map { item in
                    let match = guiAppsByName[item.displayName.lowercased()]
                    let canQuit = (match?.bundleID != nil) && (match?.bundleID != ownBundleID) && (match?.bundleID != "com.apple.finder")
                    return (item.displayName, item.cpu, item.count, match?.bundleID, match?.url, canQuit)
                }

            let energy = Self.computeEnergyConsumers(
                groupedCPU: groupedList,
                batteryDetails: batteryDetails,
                limit: 7
            )
            return (topProcs, energy)
        } catch {
            return ([], [])
        }
    }
}
