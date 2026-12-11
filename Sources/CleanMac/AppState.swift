import SwiftUI
import Observation
import CleanMacCore

enum SidebarSection: String, CaseIterable, Identifiable {
    case smartScan = "Smart Scan"
    case systemJunk = "System Junk"
    case protection = "Protection"
    case spaceLens = "Space Lens"
    case largeFiles = "Large & Old Files"
    case uninstaller = "Uninstaller"
    case optimization = "Optimization"
    case maintenance = "Maintenance"
    case systemHealth = "System Monitor"

    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .smartScan: return "sparkles"
        case .systemJunk: return "wand.and.stars"
        case .protection: return "shield.lefthalf.filled"
        case .spaceLens: return "circle.hexagongrid.fill"
        case .largeFiles: return "externaldrive.badge.timemachine"
        case .uninstaller: return "square.stack.3d.up.slash.fill"
        case .optimization: return "bolt.fill"
        case .maintenance: return "wrench.and.screwdriver.fill"
        case .systemHealth: return "waveform.path.ecg"
        }
    }

    var tint: Color {
        palette.primaryColor
    }

    var palette: AtmosphericPalette {
        switch self {
        case .smartScan:    return .coralFlame      // 1. #FF5E62
        case .systemJunk:   return .sunsetTangerine // 2. #FF9966
        case .protection:   return .solarMarigold   // 3. #FFC857
        case .spaceLens:    return .mintLeaf        // 4. #52D681
        case .largeFiles:   return .lagoonTeal      // 5. #2EC4B6
        case .uninstaller:  return .ceruleanSky     // 6. #3A86FF
        case .optimization: return .electricIndigo  // 7. #6C5CE7
        case .maintenance:  return .orchidPulse     // 8. #B565D8
        case .systemHealth: return .magentaRose     // 9. #FF5D8F
        }
    }
}

enum ProtectionTab: String, CaseIterable, Identifiable {
    case scanner = "Malware & Shredder"
    case ransomware = "Ransomware & FIM"
    case network = "Network & USB"
    case privacy = "Hardening & Vault"

    var id: String { rawValue }
}

@MainActor
@Observable
final class AppState {
    // Navigation & Global Settings
    var selectedSection: SidebarSection = .smartScan
    var deletionMode: DeletionMode = .moveToTrash
    var hasFullDiskAccess: Bool = SafetyGuard.hasFullDiskAccess()
    var bannerMessage: String?
    var bannerIsError: Bool = false

    // Smart Scan
    var isSmartScanning = false
    var smartScanStatus = ""
    var smartScanCompleted = false

    // System Junk
    var isScanningJunk = false
    var junkScanStatus = ""
    var junkGroups: [JunkCategoryGroup] = []
    var selectedJunkCategory: JunkCategoryKind?
    var lastCleanupResult: CleanupResult?

    // Space Lens
    var isScanningSpace = false
    var spaceScanStatus = ""
    var spaceRootNode: SpaceNode?
    var spaceNavigationStack: [SpaceNode] = []

    // Large & Old Files
    var isScanningLargeFiles = false
    var largeFilesStatus = ""
    var largeFilesRootURL: URL = FileManager.default.homeDirectoryForCurrentUser
    var largeFilesThresholdMB: Int = 50
    var largeFilesTypeFilter: LargeFileType = .all
    var largeFilesAgeFilter: FileAgeFilter = .any
    var largeFiles: [LargeFileItem] = []

    // App Uninstaller
    var isScanningApps = false
    var appScanStatus = ""
    var installedApps: [InstalledApp] = []
    var selectedAppID: UUID?
    var appSearchQuery = ""

    // Optimization (Launch Agents)
    var isScanningAgents = false
    var launchAgents: [LaunchAgentItem] = []

    // Maintenance
    var runningMaintenanceTask: MaintenanceTaskKind?
    var maintenanceHistory: [MaintenanceTaskResult] = []

    // Network Speed Test
    var isRunningSpeedTest = false
    var liveSpeedTestMbps: Double = 0
    var lastSpeedTestResult: SpeedTestResult?
    var speedTestError: String?

    // Protection & Antivirus Suite
    var protectionEntered = false
    var protectionTab: ProtectionTab = .scanner
    var liveShieldEnabled = true
    var autoQuarantineCritical = true
    var liveShieldEvents: [LiveShieldEvent] = []
    var liveFilesScannedCount = 0
    var liveAppsVerifiedCount = 0
    var isScanningThreats = false
    var threatScanStatus = ""
    var threatFindings: [ThreatFinding] = []
    var quarantineEntries: [QuarantineEntry] = []
    var honeypotArmed = false
    var honeypotAlerts: [HoneypotAlert] = []
    var fimEntries: [FIMEntry] = []
    var localSnapshots: [LocalSnapshotInfo] = []
    var networkSockets: [NetworkSocketItem] = []
    var lanDevices: [LANDeviceItem] = []
    var activeDNSServers: [String] = []
    var isScanningNetworkEDR = false
    var usbAutoScanEnabled = true
    var postureChecks: [SecurityPostureCheck] = []
    var isAuditingPosture = false
    var clipboardGuardEnabled = false
    var clipboardAlerts: [ClipboardSensitiveAlert] = []
    var dlpFindings: [ThreatFinding] = []
    var isScanningDLP = false
    var vaultCredentials: [VaultCredential] = []

    // Live System Metrics
    var metrics: SystemMetricsSnapshot = .empty
    var cpuHistory: [Double] = Array(repeating: 0, count: 30)
    var memoryHistory: [Double] = Array(repeating: 0, count: 30)
    var networkDownloadHistory: [Double] = Array(repeating: 0, count: 36)
    var networkUploadHistory: [Double] = Array(repeating: 0, count: 36)

    private let junkScanner = SystemJunkScanner()
    private let spaceScanner = SpaceLensScanner()
    private let largeFilesScanner = LargeFilesScanner()
    private let uninstallerService = AppUninstallerService()
    private let launchAgentsService = LaunchAgentsService()
    private let maintenanceService = MaintenanceService()
    private let speedTestService = NetworkSpeedTestService()
    private let metricsCollector = SystemMetricsCollector()
    private let malwareScanner = MalwareScannerService()
    private let quarantineService = QuarantineService()
    private let honeypotMonitor = HoneypotMonitor()
    private let fimService = FileIntegrityService()
    private let snapshotService = LocalSnapshotService()
    private let networkEDR = NetworkEDRInspector()
    private let hardeningAudit = SystemHardeningAuditService()
    private let passwordVault = LocalPasswordVaultService()
    private let liveDirectoryWatcher = LiveDirectoryWatcher()
    private var metricsTask: Task<Void, Never>?
    private var speedTestTask: Task<Void, Never>?
    private var clipboardTask: Task<Void, Never>?
    private var liveProcessTask: Task<Void, Never>?
    private var usbObserver: NSObjectProtocol?
    private var appLaunchObserver: NSObjectProtocol?
    private var alertedFilelessPIDs: Set<Int32> = []
    private var lastClipboardChangeCount: Int = NSPasteboard.general.changeCount

    init() {
        startMetricsPolling()
        loadInitialSecurityData()
        startUSBMountWatcher()
        setLiveShieldEnabled(true)
    }

    // MARK: - Computed Properties

    var totalJunkSize: Int64 {
        junkGroups.reduce(0) { $0 + $1.totalSize }
    }

    var selectedJunkSize: Int64 {
        junkGroups.reduce(0) { $0 + $1.selectedSize }
    }

    var selectedJunkCount: Int {
        junkGroups.reduce(0) { $0 + $1.selectedCount }
    }

    var currentSpaceNode: SpaceNode? {
        spaceNavigationStack.last ?? spaceRootNode
    }

    var filteredLargeFiles: [LargeFileItem] {
        let now = Date()
        let minAge = largeFilesAgeFilter.minimumAgeSeconds
        return largeFiles.filter { item in
            let typeMatch = (largeFilesTypeFilter == .all || item.fileType == largeFilesTypeFilter)
            let ageMatch = minAge == 0 || now.timeIntervalSince(item.accessedDate) >= minAge
            return typeMatch && ageMatch
        }
    }

    var selectedLargeFilesSize: Int64 {
        filteredLargeFiles.filter(\.isSelected).reduce(0) { $0 + $1.size }
    }

    var filteredInstalledApps: [InstalledApp] {
        let query = appSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return installedApps }
        return installedApps.filter { app in
            app.name.localizedCaseInsensitiveContains(query)
                || (app.bundleIdentifier?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    var selectedApp: InstalledApp? {
        guard let id = selectedAppID else { return filteredInstalledApps.first }
        return installedApps.first { $0.id == id }
    }

    var orphanedAgentsCount: Int {
        launchAgents.filter(\.isOrphaned).count
    }

    // MARK: - Banner Notification

    func showBanner(_ message: String, isError: Bool = false) {
        bannerMessage = message
        bannerIsError = isError
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            if self?.bannerMessage == message {
                self?.bannerMessage = nil
            }
        }
    }

    func refreshFullDiskAccessStatus() {
        hasFullDiskAccess = SafetyGuard.hasFullDiskAccess()
    }

    // MARK: - Live System Metrics

    func startMetricsPolling() {
        guard metricsTask == nil else { return }
        metricsTask = Task.detached(priority: .utility) { [weak self] in
            guard let self else { return }
            // Initial warmup sample so CPU delta is ready quickly
            _ = self.metricsCollector.sample(includeTopProcesses: false)
            try? await Task.sleep(for: .milliseconds(400))

            while !Task.isCancelled {
                let snap = self.metricsCollector.sample(includeTopProcesses: true)
                let isTesting = await MainActor.run { () -> Bool in
                    self.metrics = snap
                    self.cpuHistory.append(snap.cpuUsagePercent)
                    if self.cpuHistory.count > 30 { self.cpuHistory.removeFirst() }
                    self.memoryHistory.append(snap.memoryUsedPercent)
                    if self.memoryHistory.count > 30 { self.memoryHistory.removeFirst() }

                    self.networkDownloadHistory.append(snap.networkInBytesPerSec)
                    if self.networkDownloadHistory.count > 36 { self.networkDownloadHistory.removeFirst() }
                    self.networkUploadHistory.append(snap.networkOutBytesPerSec)
                    if self.networkUploadHistory.count > 36 { self.networkUploadHistory.removeFirst() }

                    if self.isRunningSpeedTest {
                        let liveMbps = (snap.networkInBytesPerSec * 8.0) / 1_000_000.0
                        // Smoothly blend real-time observed download throughput onto the live gauge
                        self.liveSpeedTestMbps = self.liveSpeedTestMbps * 0.35 + liveMbps * 0.65
                    }
                    return self.isRunningSpeedTest
                }
                try? await Task.sleep(for: isTesting ? .milliseconds(550) : .seconds(2))
            }
        }
    }

    // MARK: - Smart Scan

    func runSmartScan() async {
        guard !isSmartScanning else { return }
        isSmartScanning = true
        smartScanCompleted = false
        smartScanStatus = "Checking System Junk & Caches…"
        refreshFullDiskAccessStatus()

        let scanner = junkScanner
        let agentsSvc = launchAgentsService

        let groups = await Task.detached(priority: .userInitiated) {
            await scanner.scanAll { status in
                Task { @MainActor [weak self] in
                    self?.smartScanStatus = status
                }
            }
        }.value

        self.junkGroups = groups
        if self.selectedJunkCategory == nil {
            self.selectedJunkCategory = groups.first?.kind
        }

        smartScanStatus = "Auditing Launch Agents & Startup Items…"
        let agents = await Task.detached(priority: .userInitiated) {
            agentsSvc.scanLaunchAgents()
        }.value
        self.launchAgents = agents

        smartScanStatus = "Finding Large Files (> 100 MB)…"
        let root = largeFilesRootURL
        let lfScanner = largeFilesScanner
        let large = await Task.detached(priority: .userInitiated) {
            await lfScanner.scan(in: root, minimumSizeBytes: 100 * 1024 * 1024, maxResults: 200)
        }.value
        self.largeFiles = large
        self.largeFilesThresholdMB = 100

        isSmartScanning = false
        smartScanCompleted = true
        smartScanStatus = "Smart Scan complete"
    }

    // MARK: - System Junk

    func scanSystemJunk() async {
        guard !isScanningJunk else { return }
        isScanningJunk = true
        junkScanStatus = "Starting scan…"
        refreshFullDiskAccessStatus()

        let scanner = junkScanner
        let groups = await Task.detached(priority: .userInitiated) {
            await scanner.scanAll { status in
                Task { @MainActor [weak self] in
                    self?.junkScanStatus = status
                }
            }
        }.value

        self.junkGroups = groups
        if selectedJunkCategory == nil || !groups.contains(where: { $0.kind == selectedJunkCategory }) {
            selectedJunkCategory = groups.first?.kind
        }
        isScanningJunk = false
        junkScanStatus = ""
    }

    func toggleJunkItem(_ itemID: UUID, in category: JunkCategoryKind) {
        guard let gIdx = junkGroups.firstIndex(where: { $0.kind == category }),
              let iIdx = junkGroups[gIdx].items.firstIndex(where: { $0.id == itemID }) else { return }
        junkGroups[gIdx].items[iIdx].isSelected.toggle()
    }

    func setAllJunkSelected(_ selected: Bool, in category: JunkCategoryKind) {
        guard let gIdx = junkGroups.firstIndex(where: { $0.kind == category }) else { return }
        for idx in junkGroups[gIdx].items.indices {
            junkGroups[gIdx].items[idx].isSelected = selected
        }
    }

    func cleanSelectedJunk(overrideMode: DeletionMode? = nil) async {
        let mode = overrideMode ?? deletionMode
        let selectedURLs = junkGroups
            .flatMap(\.items)
            .filter(\.isSelected)
            .map(\.url)

        guard !selectedURLs.isEmpty else { return }

        let result = await Task.detached(priority: .userInitiated) {
            SafetyGuard.clean(urls: selectedURLs, mode: mode)
        }.value

        lastCleanupResult = result
        let actionWord = mode == .moveToTrash ? "moved to Trash" : "permanently deleted"
        if result.failures.isEmpty {
            showBanner("Freed \(ByteFormatter.format(result.bytesFreed)) (\(result.itemsRemoved) items \(actionWord)).")
        } else {
            showBanner(
                "Freed \(ByteFormatter.format(result.bytesFreed)); \(result.failures.count) item(s) could not be removed (in use or permission denied).",
                isError: true
            )
        }
        await scanSystemJunk()
    }

    func emptyTrashNow() async {
        let trashItems = await Task.detached(priority: .userInitiated) {
            self.junkScanner.scanTrash()
        }.value

        guard !trashItems.isEmpty else {
            showBanner("Trash is already empty.")
            return
        }

        let urls = trashItems.map(\.url)
        let result = await Task.detached(priority: .userInitiated) {
            SafetyGuard.clean(urls: urls, mode: .permanentDelete)
        }.value

        if result.failures.isEmpty {
            showBanner("Emptied Trash — freed \(ByteFormatter.format(result.bytesFreed)).")
        } else {
            showBanner("Emptied \(result.itemsRemoved) Trash items; \(result.failures.count) item(s) need Full Disk Access.", isError: true)
        }
        await scanSystemJunk()
    }

    // MARK: - Space Lens

    func scanSpaceLens(at url: URL? = nil) async {
        guard !isScanningSpace else { return }
        let target = url ?? spaceNavigationStack.last?.url ?? FileManager.default.homeDirectoryForCurrentUser
        isScanningSpace = true
        spaceScanStatus = "Measuring \(target.lastPathComponent)…"

        let scanner = spaceScanner
        let node = await Task.detached(priority: .userInitiated) {
            await scanner.scanDirectory(target, maxDepth: 2) { status in
                Task { @MainActor [weak self] in
                    self?.spaceScanStatus = status
                }
            }
        }.value

        if url != nil || spaceRootNode == nil {
            spaceRootNode = node
            spaceNavigationStack = [node]
        } else if !spaceNavigationStack.isEmpty {
            spaceNavigationStack[spaceNavigationStack.count - 1] = node
        }
        isScanningSpace = false
        spaceScanStatus = ""
    }

    func drillIntoSpaceNode(_ node: SpaceNode) async {
        guard node.isDirectory else { return }
        if !node.children.isEmpty {
            spaceNavigationStack.append(node)
        } else {
            isScanningSpace = true
            spaceScanStatus = "Scanning \(node.name)…"
            let scanner = spaceScanner
            let expanded = await Task.detached(priority: .userInitiated) {
                await scanner.scanDirectory(node.url, maxDepth: 2)
            }.value
            spaceNavigationStack.append(expanded)
            isScanningSpace = false
            spaceScanStatus = ""
        }
    }

    func popSpaceLens(to index: Int) {
        guard index >= 0 && index < spaceNavigationStack.count else { return }
        spaceNavigationStack = Array(spaceNavigationStack.prefix(index + 1))
    }

    func trashSpaceNode(_ node: SpaceNode) async {
        let mode = deletionMode
        let result = await Task.detached(priority: .userInitiated) {
            SafetyGuard.clean(urls: [node.url], mode: mode)
        }.value

        if result.failures.isEmpty {
            showBanner("Removed \(node.name) (\(ByteFormatter.format(result.bytesFreed))).")
            await scanSpaceLens(at: currentSpaceNode?.url)
        } else {
            showBanner(result.failures.first?.reason ?? "Could not remove item.", isError: true)
        }
    }

    // MARK: - Large & Old Files

    func scanLargeFiles() async {
        guard !isScanningLargeFiles else { return }
        isScanningLargeFiles = true
        largeFilesStatus = "Scanning \(largeFilesRootURL.lastPathComponent)…"

        let root = largeFilesRootURL
        let thresholdBytes = Int64(largeFilesThresholdMB) * 1024 * 1024
        let scanner = largeFilesScanner

        let results = await Task.detached(priority: .userInitiated) {
            await scanner.scan(in: root, minimumSizeBytes: thresholdBytes) { status in
                Task { @MainActor [weak self] in
                    self?.largeFilesStatus = status
                }
            }
        }.value

        largeFiles = results
        isScanningLargeFiles = false
        largeFilesStatus = ""
    }

    func toggleLargeFile(_ id: UUID) {
        guard let idx = largeFiles.firstIndex(where: { $0.id == id }) else { return }
        largeFiles[idx].isSelected.toggle()
    }

    func cleanSelectedLargeFiles() async {
        let selectedURLs = filteredLargeFiles.filter(\.isSelected).map(\.url)
        guard !selectedURLs.isEmpty else { return }
        let mode = deletionMode

        let result = await Task.detached(priority: .userInitiated) {
            SafetyGuard.clean(urls: selectedURLs, mode: mode)
        }.value

        if result.failures.isEmpty {
            showBanner("Cleaned \(result.itemsRemoved) large file(s) — freed \(ByteFormatter.format(result.bytesFreed)).")
        } else {
            showBanner("Cleaned \(result.itemsRemoved) file(s); \(result.failures.count) failed.", isError: true)
        }
        await scanLargeFiles()
    }

    // MARK: - App Uninstaller

    func scanInstalledApps() async {
        guard !isScanningApps else { return }
        isScanningApps = true
        appScanStatus = "Discovering installed applications…"

        let service = uninstallerService
        let apps = await Task.detached(priority: .userInitiated) {
            await service.scanInstalledApps { status in
                Task { @MainActor [weak self] in
                    self?.appScanStatus = status
                }
            }
        }.value

        installedApps = apps
        if selectedAppID == nil || !apps.contains(where: { $0.id == selectedAppID }) {
            selectedAppID = apps.first?.id
        }
        isScanningApps = false
        appScanStatus = ""
    }

    func toggleAppLeftover(_ leftoverID: UUID, for appID: UUID) {
        guard let aIdx = installedApps.firstIndex(where: { $0.id == appID }),
              let lIdx = installedApps[aIdx].leftovers.firstIndex(where: { $0.id == leftoverID }) else { return }
        installedApps[aIdx].leftovers[lIdx].isSelected.toggle()
    }

    func removeApp(_ app: InstalledApp, resetOnly: Bool) async {
        // If uninstalling a currently running app, gently ask it to quit first
        if !resetOnly, app.isRunning, let bid = app.bundleIdentifier {
            _ = MacSystemHelper.quitRunningApp(bundleIdentifier: bid)
            try? await Task.sleep(for: .milliseconds(500))
        }

        let service = uninstallerService
        let mode = deletionMode
        let result = await Task.detached(priority: .userInitiated) {
            service.removeApp(app, resetOnly: resetOnly, mode: mode, allowAdminElevation: true)
        }.value

        let verb = resetOnly ? "Reset" : "Uninstalled"
        if result.failures.isEmpty {
            showBanner("\(verb) \(app.name) — freed \(ByteFormatter.format(result.bytesFreed)).")
        } else {
            showBanner("\(verb) partially completed (\(result.failures.count) item(s) skipped: \(result.failures.first?.reason ?? "")).", isError: true)
        }
        await scanInstalledApps()
    }

    // MARK: - Launch Agents

    func scanLaunchAgents() async {
        guard !isScanningAgents else { return }
        isScanningAgents = true
        let service = launchAgentsService
        let items = await Task.detached(priority: .userInitiated) {
            service.scanLaunchAgents()
        }.value
        launchAgents = items
        isScanningAgents = false
    }

    func toggleLaunchAgent(_ item: LaunchAgentItem) async {
        let service = launchAgentsService
        let nextState = !item.isEnabled
        do {
            try await Task.detached(priority: .userInitiated) {
                try service.setEnabled(nextState, for: item)
            }.value
            showBanner("\(nextState ? "Enabled" : "Disabled") \(item.label).")
            await scanLaunchAgents()
        } catch {
            showBanner(error.localizedDescription, isError: true)
        }
    }

    func removeLaunchAgent(_ item: LaunchAgentItem) async {
        let service = launchAgentsService
        let mode = deletionMode
        let result = await Task.detached(priority: .userInitiated) {
            service.removeUserAgent(item, mode: mode)
        }.value
        if result.failures.isEmpty {
            showBanner("Removed LaunchAgent \(item.label).")
            await scanLaunchAgents()
        } else {
            showBanner(result.failures.first?.reason ?? "Failed to remove agent.", isError: true)
        }
    }

    // MARK: - Maintenance

    func runMaintenanceTask(_ task: MaintenanceTaskKind) async {
        guard runningMaintenanceTask == nil else { return }
        runningMaintenanceTask = task
        let service = maintenanceService
        let result = await Task.detached(priority: .userInitiated) {
            await service.run(task)
        }.value
        maintenanceHistory.insert(result, at: 0)
        runningMaintenanceTask = nil
        showBanner(
            result.succeeded ? "\(task.rawValue) completed." : "\(task.rawValue) failed: \(result.output)",
            isError: !result.succeeded
        )
    }

    // MARK: - Network Speed Test

    func runNetworkSpeedTest() {
        guard !isRunningSpeedTest else { return }
        isRunningSpeedTest = true
        speedTestError = nil
        liveSpeedTestMbps = 0

        let service = speedTestService
        speedTestTask = Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await service.runSpeedTest(maxSeconds: 10)
                if Task.isCancelled { return }
                self.lastSpeedTestResult = result
                self.liveSpeedTestMbps = result.downloadMbps
                self.isRunningSpeedTest = false
                self.speedTestTask = nil
                self.showBanner(
                    String(format: "Speed Test: ↓ %.1f Mbps  •  ↑ %.1f Mbps", result.downloadMbps, result.uploadMbps)
                )
            } catch is CancellationError {
                self.isRunningSpeedTest = false
                self.speedTestTask = nil
            } catch {
                self.speedTestError = error.localizedDescription
                self.isRunningSpeedTest = false
                self.speedTestTask = nil
                self.showBanner(error.localizedDescription, isError: true)
            }
        }
    }

    func stopNetworkSpeedTest() {
        speedTestTask?.cancel()
        speedTestTask = nil
        isRunningSpeedTest = false
    }

    // MARK: - Protection & Antivirus Suite

    private func loadInitialSecurityData() {
        quarantineEntries = quarantineService.listEntries()
        fimEntries = fimService.loadBaseline()
        localSnapshots = snapshotService.listSnapshots()
        vaultCredentials = passwordVault.loadCredentials()
    }

    private func startUSBMountWatcher() {
        usbObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didMountNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let volumeURL = notification.userInfo?[NSWorkspace.volumeURLUserInfoKey] as? URL else { return }
            Task { @MainActor [weak self] in
                guard let self, self.usbAutoScanEnabled else { return }
                self.recordLiveEvent(
                    LiveShieldEvent(
                        kind: .usbScanned,
                        title: "USB Mounted: \(volumeURL.lastPathComponent)",
                        detail: "Auto-scanning newly mounted external drive…"
                    )
                )
                self.showBanner("External drive '\(volumeURL.lastPathComponent)' mounted — scanning for threats…")
                await self.scanThreats(in: [volumeURL], includeProcesses: false)
            }
        }
    }

    // MARK: - Real-Time Live Shield Dome (Downloads, Desktop, App Launches & Fileless Processes)

    func setLiveShieldEnabled(_ enabled: Bool) {
        liveShieldEnabled = enabled
        liveDirectoryWatcher.stop()
        liveProcessTask?.cancel()
        liveProcessTask = nil
        if let appLaunchObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(appLaunchObserver)
            self.appLaunchObserver = nil
        }

        guard enabled else {
            showBanner("Live Shield Dome paused.")
            return
        }

        let home = FileManager.default.homeDirectoryForCurrentUser
        let watchedDirs = [
            home.appendingPathComponent("Downloads"),
            home.appendingPathComponent("Desktop")
        ]

        liveDirectoryWatcher.start(watching: watchedDirs) { [weak self] newFileURL in
            Task { @MainActor [weak self] in
                await self?.handleLiveNewFile(newFileURL)
            }
        }

        // Watch every app launched on macOS and verify its code signature in real time
        appLaunchObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
                  let bundleURL = app.bundleURL,
                  app.bundleIdentifier != Bundle.main.bundleIdentifier else { return }
            let appName = app.localizedName ?? bundleURL.lastPathComponent
            Task { @MainActor [weak self] in
                await self?.handleLiveAppLaunch(name: appName, bundleURL: bundleURL)
            }
        }

        // Background fileless script process monitor (every 12s) + directory sweep fallback
        liveProcessTask = Task.detached(priority: .utility) { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(12))
                guard let self, !Task.isCancelled else { break }

                self.liveDirectoryWatcher.sweepNow { [weak self] newFileURL in
                    Task { @MainActor [weak self] in
                        await self?.handleLiveNewFile(newFileURL)
                    }
                }

                let procFindings = self.malwareScanner.scanRunningProcesses()
                if !procFindings.isEmpty {
                    await MainActor.run {
                        for finding in procFindings {
                            if let pid = finding.pid, self.alertedFilelessPIDs.insert(pid).inserted {
                                self.threatFindings.insert(finding, at: 0)
                                self.recordLiveEvent(
                                    LiveShieldEvent(
                                        kind: .processAlert,
                                        title: finding.title,
                                        detail: finding.detail,
                                        isThreat: true
                                    )
                                )
                                self.showBanner("Live Shield: \(finding.title)", isError: true)
                                self.postSystemNotification(title: "CleanMac Live Shield Alert", body: finding.title)
                            }
                        }
                    }
                }
            }
        }
    }

    private func handleLiveNewFile(_ url: URL) async {
        // Brief settle delay so macOS finishes flushing newly written download metadata
        try? await Task.sleep(for: .milliseconds(350))
        guard FileManager.default.fileExists(atPath: url.path) else { return }

        let scanner = malwareScanner
        let findings: [ThreatFinding] = await Task.detached(priority: .userInitiated) {
            if url.pathExtension.lowercased() == "app" {
                return scanner.verifyAppBundleSignature(url).map { [$0] } ?? []
            }
            return scanner.inspectFile(url)
        }.value

        liveFilesScannedCount += 1

        if findings.isEmpty {
            recordLiveEvent(
                LiveShieldEvent(
                    kind: .downloadScanned,
                    title: url.lastPathComponent,
                    detail: "Scanned automatically — No threats detected"
                )
            )
            return
        }

        for finding in findings {
            if !threatFindings.contains(where: { $0.targetPath == finding.targetPath && $0.title == finding.title }) {
                threatFindings.insert(finding, at: 0)
            }

            if autoQuarantineCritical && finding.severity == .critical, let fileURL = finding.url {
                do {
                    _ = try quarantineService.quarantine(fileURL: fileURL, reason: "Live Shield: \(finding.title)")
                    quarantineEntries = quarantineService.listEntries()
                    threatFindings.removeAll { $0.id == finding.id }
                    recordLiveEvent(
                        LiveShieldEvent(
                            kind: .quarantined,
                            title: "Quarantined \(url.lastPathComponent)",
                            detail: "\(finding.title) — Encrypted in AES-256 Quarantine Vault",
                            isThreat: true
                        )
                    )
                    showBanner("Live Shield auto-quarantined '\(url.lastPathComponent)' (\(finding.title))!", isError: true)
                    postSystemNotification(
                        title: "Threat Quarantined by CleanMac",
                        body: "\(url.lastPathComponent) matched \(finding.title) and was locked in Quarantine."
                    )
                    continue
                } catch {
                    // Fall through to normal threat alert if quarantine failed
                }
            }

            recordLiveEvent(
                LiveShieldEvent(
                    kind: .threatBlocked,
                    title: "\(finding.title) — \(url.lastPathComponent)",
                    detail: finding.detail,
                    isThreat: true
                )
            )
            showBanner("Live Shield detected '\(finding.title)' in \(url.lastPathComponent)!", isError: true)
            postSystemNotification(
                title: "CleanMac Live Shield Warning",
                body: "\(finding.title) detected in \(url.lastPathComponent)."
            )
        }
    }

    private func handleLiveAppLaunch(name: String, bundleURL: URL) async {
        // Skip Apple's sealed /System/Applications bundles to keep noise low
        if bundleURL.path.hasPrefix("/System/") { return }

        let scanner = malwareScanner
        let finding = await Task.detached(priority: .utility) {
            scanner.verifyAppBundleSignature(bundleURL)
        }.value

        liveAppsVerifiedCount += 1

        if let finding, finding.severity >= .high {
            if !threatFindings.contains(where: { $0.targetPath == finding.targetPath }) {
                threatFindings.insert(finding, at: 0)
            }
            recordLiveEvent(
                LiveShieldEvent(
                    kind: .threatBlocked,
                    title: "Tampered App Launched: \(name)",
                    detail: finding.detail,
                    isThreat: true
                )
            )
            showBanner("Live Shield Warning: '\(name)' has a tampered code signature!", isError: true)
            postSystemNotification(
                title: "CleanMac App Launch Alert",
                body: "\(name) failed macOS code-signature verification."
            )
        } else {
            recordLiveEvent(
                LiveShieldEvent(
                    kind: .appLaunched,
                    title: name,
                    detail: finding == nil ? "Code signature verified on launch" : "Launched (unsigned developer/local app)"
                )
            )
        }
    }

    private func recordLiveEvent(_ event: LiveShieldEvent) {
        liveShieldEvents.insert(event, at: 0)
        if liveShieldEvents.count > 40 {
            liveShieldEvents = Array(liveShieldEvents.prefix(40))
        }
    }

    private func postSystemNotification(title: String, body: String) {
        let escapedTitle = title.replacingOccurrences(of: "\"", with: "\\\"")
        let escapedBody = body.replacingOccurrences(of: "\"", with: "\\\"")
        let script = "display notification \"\(escapedBody)\" with title \"\(escapedTitle)\" sound name \"Submarine\""
        Task.detached(priority: .utility) {
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
            proc.arguments = ["-e", script]
            proc.standardOutput = FileHandle.nullDevice
            proc.standardError = FileHandle.nullDevice
            try? proc.run()
        }
    }

    func scanThreats(in customDirectories: [URL]? = nil, includeProcesses: Bool = true) async {
        guard !isScanningThreats else { return }
        protectionEntered = true
        isScanningThreats = true
        threatScanStatus = "Scanning files & signatures…"

        let home = FileManager.default.homeDirectoryForCurrentUser
        let targets = customDirectories ?? [
            home.appendingPathComponent("Downloads"),
            home.appendingPathComponent("Desktop"),
            home.appendingPathComponent("Library/LaunchAgents"),
            URL(fileURLWithPath: "/tmp")
        ]

        let scanner = malwareScanner
        let fileFindings = await Task.detached(priority: .userInitiated) {
            await scanner.scanDirectories(targets, maxFiles: 3500) { status in
                Task { @MainActor [weak self] in
                    self?.threatScanStatus = status
                }
            }
        }.value

        var combined = fileFindings
        if includeProcesses {
            threatScanStatus = "Inspecting running processes for fileless scripts…"
            let procFindings = await Task.detached(priority: .userInitiated) {
                scanner.scanRunningProcesses()
            }.value
            combined.append(contentsOf: procFindings)
        }

        threatFindings = combined.sorted { $0.severity > $1.severity }
        isScanningThreats = false
        threatScanStatus = ""

        if threatFindings.isEmpty {
            showBanner("Protection scan complete — no threats detected.")
        } else {
            showBanner("Detected \(threatFindings.count) security finding(s) for review.", isError: true)
        }
    }

    func createEICARTestSample() {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Downloads")
        let fallback = FileManager.default.temporaryDirectory
        do {
            let created = try malwareScanner.createEICARTestFile(in: FileManager.default.isWritableFile(atPath: dir.path) ? dir : fallback)
            showBanner("Created harmless EICAR test file at \(created.lastPathComponent). Click Scan to test detection!")
        } catch {
            showBanner("Could not create test file: \(error.localizedDescription)", isError: true)
        }
    }

    func quarantineFinding(_ finding: ThreatFinding) {
        guard let url = finding.url else { return }
        do {
            _ = try quarantineService.quarantine(fileURL: url, reason: finding.title)
            quarantineEntries = quarantineService.listEntries()
            threatFindings.removeAll { $0.id == finding.id }
            showBanner("Encrypted and quarantined '\(url.lastPathComponent)'.")
        } catch {
            showBanner("Quarantine failed: \(error.localizedDescription)", isError: true)
        }
    }

    func restoreQuarantineEntry(_ entry: QuarantineEntry) {
        do {
            let restored = try quarantineService.restore(entry)
            quarantineEntries = quarantineService.listEntries()
            showBanner("Restored '\(restored.lastPathComponent)' to original location.")
        } catch {
            showBanner("Restore failed: \(error.localizedDescription)", isError: true)
        }
    }

    func shredQuarantineEntry(_ entry: QuarantineEntry) {
        do {
            try quarantineService.deletePermanently(entry)
            quarantineEntries = quarantineService.listEntries()
            showBanner("Securely shredded quarantined item '\(entry.originalName)'.")
        } catch {
            showBanner("Shred failed: \(error.localizedDescription)", isError: true)
        }
    }

    func shredItem(at url: URL) async {
        do {
            let freed = try await Task.detached(priority: .userInitiated) {
                try SecureFileShredder.shred(url: url, passes: 3)
            }.value
            showBanner("Securely shredded '\(url.lastPathComponent)' (3-pass overwrite, \(ByteFormatter.format(freed))).")
        } catch {
            showBanner("Shred blocked: \(error.localizedDescription)", isError: true)
        }
    }

    func addCustomThreatHash(sha256: String, name: String) {
        let clean = sha256.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count == 64 else {
            showBanner("SHA-256 signature must be exactly 64 hex characters.", isError: true)
            return
        }
        do {
            try malwareScanner.addCustomSignature(sha256: clean, name: name.isEmpty ? "Custom IoC" : name)
            showBanner("Added custom SHA-256 signature '\(name.isEmpty ? "Custom IoC" : name)'.")
        } catch {
            showBanner(error.localizedDescription, isError: true)
        }
    }

    // MARK: - Honeypot, FIM & Rollback Snapshots

    func setHoneypotArmed(_ armed: Bool) {
        if armed {
            do {
                try honeypotMonitor.arm { [weak self] alert in
                    Task { @MainActor [weak self] in
                        self?.honeypotAlerts.insert(alert, at: 0)
                        self?.showBanner("RANSOMWARE HONEYPOT ALERT: \(alert.eventDescription)!", isError: true)
                    }
                }
                honeypotArmed = true
                showBanner("Honeypot decoy files deployed & armed.")
            } catch {
                honeypotArmed = false
                showBanner("Could not arm honeypots: \(error.localizedDescription)", isError: true)
            }
        } else {
            honeypotMonitor.disarm()
            honeypotArmed = false
            showBanner("Honeypot decoy watcher disarmed.")
        }
    }

    func createFIMBaseline() {
        do {
            fimEntries = try fimService.createBaseline()
            showBanner("Baselined \(fimEntries.count) critical system & startup files.")
        } catch {
            showBanner("FIM baseline failed: \(error.localizedDescription)", isError: true)
        }
    }

    func verifyFIMIntegrity() {
        fimEntries = fimService.verifyIntegrity()
        let tampered = fimEntries.filter { $0.status != .intact }.count
        if tampered == 0 {
            showBanner("File Integrity verified — all \(fimEntries.count) watched files intact.")
        } else {
            showBanner("Integrity alert: \(tampered) watched file(s) changed or missing!", isError: true)
        }
    }

    func addFIMFile(_ url: URL) {
        do {
            fimEntries = try fimService.addFileToBaseline(url)
            showBanner("Added '\(url.lastPathComponent)' to File Integrity baseline.")
        } catch {
            showBanner(error.localizedDescription, isError: true)
        }
    }

    func createLocalSnapshot(of folderURL: URL) async {
        let svc = snapshotService
        do {
            let snap = try await Task.detached(priority: .userInitiated) {
                try svc.createSnapshot(of: folderURL)
            }.value
            localSnapshots = svc.listSnapshots()
            showBanner("Protected snapshot created for '\(snap.label)' (\(snap.fileCount) files).")
        } catch {
            showBanner("Snapshot failed: \(error.localizedDescription)", isError: true)
        }
    }

    func restoreLocalSnapshot(_ info: LocalSnapshotInfo) async {
        let svc = snapshotService
        do {
            let count = try await Task.detached(priority: .userInitiated) {
                try svc.restoreSnapshot(info)
            }.value
            showBanner("Rolled back \(count) file(s) from snapshot '\(info.label)'.")
        } catch {
            showBanner("Rollback failed: \(error.localizedDescription)", isError: true)
        }
    }

    func deleteLocalSnapshot(_ info: LocalSnapshotInfo) {
        do {
            try snapshotService.deleteSnapshot(info)
            localSnapshots = snapshotService.listSnapshots()
            showBanner("Removed snapshot '\(info.label)'.")
        } catch {
            showBanner(error.localizedDescription, isError: true)
        }
    }

    // MARK: - Network EDR, Hardening, Clipboard/DLP & Password Vault

    func refreshNetworkEDR() async {
        guard !isScanningNetworkEDR else { return }
        isScanningNetworkEDR = true
        let edr = networkEDR
        let (sockets, devices, dns) = await Task.detached(priority: .userInitiated) {
            (edr.scanActiveSockets(), edr.scanLANDevices(), edr.activeDNSServers())
        }.value
        networkSockets = sockets
        lanDevices = devices
        activeDNSServers = dns
        isScanningNetworkEDR = false
    }

    func setEmergencyWiFiIsolation(_ isolated: Bool) {
        let res = networkEDR.setWiFiEnabled(!isolated)
        showBanner(res.message, isError: !res.succeeded)
    }

    func runHardeningAudit() async {
        guard !isAuditingPosture else { return }
        isAuditingPosture = true
        let svc = hardeningAudit
        postureChecks = await Task.detached(priority: .userInitiated) {
            await svc.runPostureAudit()
        }.value
        isAuditingPosture = false
    }

    func setClipboardGuardEnabled(_ enabled: Bool) {
        clipboardGuardEnabled = enabled
        clipboardTask?.cancel()
        clipboardTask = nil
        guard enabled else { return }

        lastClipboardChangeCount = NSPasteboard.general.changeCount
        clipboardTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1.5))
                await MainActor.run {
                    guard let self, self.clipboardGuardEnabled else { return }
                    let pb = NSPasteboard.general
                    if pb.changeCount != self.lastClipboardChangeCount {
                        self.lastClipboardChangeCount = pb.changeCount
                        if let text = pb.string(forType: .string),
                           let hit = DLPScanner.detectSensitiveData(in: text) {
                            let alert = ClipboardSensitiveAlert(
                                secretType: hit.secretType,
                                redactedPreview: hit.redactedPreview
                            )
                            self.clipboardAlerts.insert(alert, at: 0)
                            self.showBanner("Sensitive \(hit.secretType) detected in clipboard — auto-clearing in 30s.", isError: true)
                            let capturedCount = pb.changeCount
                            Task {
                                try? await Task.sleep(for: .seconds(30))
                                if NSPasteboard.general.changeCount == capturedCount {
                                    NSPasteboard.general.clearContents()
                                    self.showBanner("Cleared sensitive \(hit.secretType) from clipboard.")
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    func clearClipboardNow() {
        NSPasteboard.general.clearContents()
        lastClipboardChangeCount = NSPasteboard.general.changeCount
        showBanner("Clipboard cleared.")
    }

    func scanDLPFolder(_ folderURL: URL) async {
        guard !isScanningDLP else { return }
        isScanningDLP = true
        let results = await Task.detached(priority: .userInitiated) {
            DLPScanner.scanFolder(folderURL)
        }.value
        dlpFindings = results
        isScanningDLP = false
        showBanner(
            results.isEmpty
                ? "No unencrypted secrets found in '\(folderURL.lastPathComponent)'."
                : "DLP scan found \(results.count) file(s) with sensitive data.",
            isError: !results.isEmpty
        )
    }

    func saveVaultCredential(_ cred: VaultCredential) {
        var list = vaultCredentials
        if let idx = list.firstIndex(where: { $0.id == cred.id }) {
            list[idx] = cred
        } else {
            list.insert(cred, at: 0)
        }
        do {
            try passwordVault.saveCredentials(list)
            vaultCredentials = passwordVault.loadCredentials()
            showBanner("Encrypted credential '\(cred.title)' saved to local vault.")
        } catch {
            showBanner("Vault save failed: \(error.localizedDescription)", isError: true)
        }
    }

    func deleteVaultCredential(_ cred: VaultCredential) {
        var list = vaultCredentials
        list.removeAll { $0.id == cred.id }
        do {
            try passwordVault.saveCredentials(list)
            vaultCredentials = passwordVault.loadCredentials()
            showBanner("Deleted '\(cred.title)' from local vault.")
        } catch {
            showBanner(error.localizedDescription, isError: true)
        }
    }
}
