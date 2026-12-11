import SwiftUI
import AppKit
import CleanMacCore

struct ProtectionView: View {
    @Bindable var state: AppState
    @State private var itemToShred: URL?
    @State private var showWiFiCutOffConfirm = false
    @State private var customHashInput = ""
    @State private var customHashLabel = ""
    @State private var newCredTitle = ""
    @State private var newCredUsername = ""
    @State private var newCredPassword = LocalPasswordVaultService.generateStrongPassword()
    @State private var newCredURL = ""
    @State private var revealedCredIDs: Set<UUID> = []

    var body: some View {
        Group {
            if !state.protectionEntered {
                ModuleHeroStage(
                    title: "Protection",
                    subtitle: "Defend your Mac with local signature & heuristic scanning, ransomware honeypots, file integrity checks, network EDR, and encrypted storage.",
                    emblemIcon: "shield.lefthalf.filled",
                    accentColor: AtmosphericPalette.solarMarigold.primaryColor,
                    secondaryColor: AtmosphericPalette.sunsetTangerine.primaryColor,
                    features: [
                        HeroFeatureRow(icon: "checkmark.shield.fill", title: "Live Shield Dome (Downloads, Apps & USB)"),
                        HeroFeatureRow(icon: "ladybug.fill", title: "Malware, Entropy & Fileless Scanner"),
                        HeroFeatureRow(icon: "lock.doc.fill", title: "Auto-Quarantine, Honeypots, FIM & Vault")
                    ],
                    buttonTitle: "Scan",
                    secondaryButtonTitle: "Open Security Suite",
                    isScanning: state.isScanningThreats,
                    statusText: state.threatScanStatus,
                    onPrimaryAction: {
                        Task { await state.scanThreats() }
                    },
                    onSecondaryAction: {
                        state.protectionEntered = true
                        Task {
                            if state.postureChecks.isEmpty { await state.runHardeningAudit() }
                            if state.networkSockets.isEmpty { await state.refreshNetworkEDR() }
                        }
                    }
                )
            } else {
                VStack(spacing: 0) {
                    topBar
                    tabSelector
                        .padding(.horizontal, 24)
                        .padding(.bottom, 12)

                    Group {
                        switch state.protectionTab {
                        case .scanner:
                            malwareAndShredderTab
                        case .ransomware:
                            ransomwareAndFIMTab
                        case .network:
                            networkAndUSBTab
                        case .privacy:
                            hardeningAndVaultTab
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .alert("Securely Shred Permanently?", isPresented: Binding(
            get: { itemToShred != nil },
            set: { if !$0 { itemToShred = nil } }
        )) {
            Button("Cancel", role: .cancel) { itemToShred = nil }
            Button("Shred (3-Pass)", role: .destructive) {
                if let url = itemToShred {
                    itemToShred = nil
                    Task { await state.shredItem(at: url) }
                }
            }
        } message: {
            if let url = itemToShred {
                Text("Overwrite '\(url.lastPathComponent)' with 3 cryptographic passes and permanently erase it? This cannot be recovered.")
            }
        }
        .alert("Emergency Network Isolation?", isPresented: $showWiFiCutOffConfirm) {
            Button("Cancel", role: .cancel) {}
            Button("Disable Wi-Fi Now", role: .destructive) {
                state.setEmergencyWiFiIsolation(true)
            }
        } message: {
            Text("This will immediately power off your Mac's Wi-Fi interface (en0) to sever active network connections. You can re-enable Wi-Fi anytime.")
        }
    }

    // MARK: - Header & Tab Bar

    private var topBar: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("Protection Suite")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.96))
                Text("Local endpoint security: malware heuristics, ransomware decoys, network EDR, hardening & encrypted vault.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.62))
            }
            Spacer()
        }
        .padding(.leading, 24)
        .padding(.trailing, 185)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    private var tabSelector: some View {
        HStack(spacing: 8) {
            ForEach(ProtectionTab.allCases) { tab in
                let isSelected = state.protectionTab == tab
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        state.protectionTab = tab
                    }
                    if tab == .network && state.networkSockets.isEmpty {
                        Task { await state.refreshNetworkEDR() }
                    } else if tab == .privacy && state.postureChecks.isEmpty {
                        Task { await state.runHardeningAudit() }
                    }
                } label: {
                    Text(tab.rawValue)
                        .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .white : .white.opacity(0.72))
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .tahoeGlassPill(tint: isSelected ? AppTheme.accentCyan.opacity(0.32) : nil)
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }

    // MARK: - Tab 1: Malware, Heuristics, Quarantine & Shredder

    private var malwareAndShredderTab: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                // Real-Time Live Shield Dome Card
                GlassCard(padding: 16, cornerRadius: 16) {
                    VStack(alignment: .leading, spacing: 11) {
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill((state.liveShieldEnabled ? AppTheme.accentEmerald : AppTheme.accentAmber).opacity(0.22))
                                    .frame(width: 36, height: 36)
                                Image(systemName: state.liveShieldEnabled ? "checkmark.shield.fill" : "shield.slash.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(state.liveShieldEnabled ? AppTheme.accentEmerald : AppTheme.accentAmber)
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 8) {
                                    Text("Live Shield Dome")
                                        .font(.system(size: 15, weight: .semibold))
                                        .foregroundStyle(.white)
                                    Text(state.liveShieldEnabled ? "ACTIVE" : "PAUSED")
                                        .font(.system(size: 9.5, weight: .bold))
                                        .foregroundStyle(state.liveShieldEnabled ? .black : .white)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(state.liveShieldEnabled ? AppTheme.accentEmerald : AppTheme.accentAmber))
                                }
                                Text("Watches ~/Downloads & ~/Desktop in real time, verifies every launched app's code signature, and monitors running processes.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.white.opacity(0.65))
                            }

                            Spacer()

                            Toggle("", isOn: Binding(
                                get: { state.liveShieldEnabled },
                                set: { state.setLiveShieldEnabled($0) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                        }

                        HStack(spacing: 14) {
                            domePill(label: "Downloads & Desktop", active: state.liveShieldEnabled, count: state.liveFilesScannedCount)
                            domePill(label: "App Launch Check", active: state.liveShieldEnabled, count: state.liveAppsVerifiedCount)
                            domePill(label: "USB Auto-Scan", active: state.usbAutoScanEnabled, count: nil)
                            domePill(label: "Honeypots", active: state.honeypotArmed, count: nil)
                            Spacer()
                            Toggle("Auto-Quarantine Critical", isOn: $state.autoQuarantineCritical)
                                .toggleStyle(.checkbox)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.88))
                        }

                        if !state.liveShieldEvents.isEmpty {
                            VStack(alignment: .leading, spacing: 5) {
                                Text("Live Activity")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.55))

                                ForEach(state.liveShieldEvents.prefix(5)) { ev in
                                    HStack(spacing: 8) {
                                        Circle()
                                            .fill(ev.isThreat ? AppTheme.accentCoral : AppTheme.accentEmerald)
                                            .frame(width: 6, height: 6)
                                        Text(ev.kind.rawValue)
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(ev.isThreat ? AppTheme.accentCoral : AppTheme.accentSky)
                                        Text(ev.title)
                                            .font(.system(size: 11.5, weight: .medium))
                                            .foregroundStyle(.white.opacity(0.92))
                                            .lineLimit(1)
                                        Text("• \(ev.detail)")
                                            .font(.system(size: 11))
                                            .foregroundStyle(.white.opacity(0.58))
                                            .lineLimit(1)
                                            .truncationMode(.tail)
                                        Spacer()
                                        Text(ev.timestamp, style: .time)
                                            .font(.system(size: 10))
                                            .foregroundStyle(.white.opacity(0.45))
                                    }
                                }
                            }
                            .padding(.top, 4)
                        }
                    }
                }

                // Scanner Action Card
                GlassCard(padding: 16, cornerRadius: 16) {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Signature, Heuristic & Fileless Scanner")
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text(
                                    state.isScanningThreats
                                        ? (state.threatScanStatus.isEmpty ? "Scanning…" : state.threatScanStatus)
                                        : "SHA-256 signatures, Shannon entropy packer checks, codesign validation & in-memory script process scan."
                                )
                                .font(.system(size: 11.5))
                                .foregroundStyle(state.isScanningThreats ? AppTheme.accentCyan : .white.opacity(0.62))
                            }
                            Spacer()
                            if state.isScanningThreats {
                                ProgressView().controlSize(.small)
                            }
                        }

                        HStack(spacing: 10) {
                            Button {
                                Task { await state.scanThreats() }
                            } label: {
                                Label("Quick Scan", systemImage: "shield.lefthalf.filled")
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 7)
                                    .tahoeGlassPill(tint: AppTheme.accentCyan.opacity(0.35))
                            }
                            .buttonStyle(.plain)
                            .disabled(state.isScanningThreats)

                            Button {
                                if let picked = MacSystemHelper.pickFileOrFolder(prompt: "Scan Target") {
                                    Task { await state.scanThreats(in: [picked], includeProcesses: false) }
                                }
                            } label: {
                                Label("Scan File/Folder…", systemImage: "folder.badge.questionmark")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.9))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .tahoeGlassPill()
                            }
                            .buttonStyle(.plain)
                            .disabled(state.isScanningThreats)

                            Button {
                                state.createEICARTestSample()
                            } label: {
                                Label("Create EICAR Test", systemImage: "testtube.2")
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundStyle(AppTheme.accentSky)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .tahoeGlassPill()
                            }
                            .buttonStyle(.plain)

                            Spacer()

                            Button {
                                if let picked = MacSystemHelper.pickFileOrFolder(prompt: "Select File to Shred") {
                                    itemToShred = picked
                                }
                            } label: {
                                Label("Secure Shredder…", systemImage: "flame.fill")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(AppTheme.accentCoral)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .tahoeGlassPill(tint: AppTheme.accentCoral.opacity(0.22))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                // Findings List
                GlassCard(padding: 16, cornerRadius: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Detected Findings (\(state.threatFindings.count))")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            if state.threatFindings.isEmpty {
                                Label("No active threats", systemImage: "checkmark.circle.fill")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(AppTheme.accentEmerald)
                            }
                        }

                        ForEach(state.threatFindings) { finding in
                            HStack(spacing: 12) {
                                severityBadge(finding.severity)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(finding.title)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(.white)
                                    Text("\(finding.category.rawValue) • \(finding.targetPath)")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.white.opacity(0.58))
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Text(finding.detail)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.white.opacity(0.75))
                                }
                                Spacer()
                                if let url = finding.url {
                                    Button {
                                        MacSystemHelper.revealInFinder(url)
                                    } label: {
                                        Image(systemName: "magnifyingglass.circle")
                                            .foregroundStyle(.white.opacity(0.68))
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        state.quarantineFinding(finding)
                                    } label: {
                                        Text("Quarantine")
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(.white)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .tahoeGlassPill(tint: AppTheme.accentCoral.opacity(0.38))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                // Encrypted Quarantine Vault + Custom SHA-256 IoC
                HStack(alignment: .top, spacing: 12) {
                    GlassCard(padding: 15, cornerRadius: 16) {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Label("Encrypted Quarantine Vault (\(state.quarantineEntries.count))", systemImage: "lock.fill")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                Spacer()
                                Text("AES-256-GCM")
                                    .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                    .foregroundStyle(AppTheme.accentCyan)
                            }

                            if state.quarantineEntries.isEmpty {
                                Text("Quarantined threats are encrypted and stripped of execute permissions here.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.white.opacity(0.58))
                            } else {
                                ForEach(state.quarantineEntries) { entry in
                                    HStack(spacing: 8) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(entry.originalName)
                                                .font(.system(size: 12.5, weight: .semibold))
                                                .foregroundStyle(.white)
                                            Text("\(entry.reason) • \(ByteFormatter.format(entry.originalSize))")
                                                .font(.system(size: 10.5))
                                                .foregroundStyle(.white.opacity(0.58))
                                        }
                                        Spacer()
                                        Button {
                                            state.restoreQuarantineEntry(entry)
                                        } label: {
                                            Text("Restore")
                                                .font(.system(size: 11, weight: .medium))
                                                .foregroundStyle(AppTheme.accentSky)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .tahoeGlassPill()
                                        }
                                        .buttonStyle(.plain)

                                        Button {
                                            state.shredQuarantineEntry(entry)
                                        } label: {
                                            Text("Shred")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundStyle(AppTheme.accentCoral)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 4)
                                                .tahoeGlassPill(tint: AppTheme.accentCoral.opacity(0.22))
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }

                    GlassCard(padding: 15, cornerRadius: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Add Custom SHA-256 IoC", systemImage: "plus.circle.fill")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.white)

                            TextField("Threat name (e.g. Known Dropper)", text: $customHashLabel)
                                .textFieldStyle(.roundedBorder)
                            TextField("64-char SHA-256 hex digest", text: $customHashInput)
                                .textFieldStyle(.roundedBorder)

                            Button {
                                state.addCustomThreatHash(sha256: customHashInput, name: customHashLabel)
                                customHashInput = ""
                                customHashLabel = ""
                            } label: {
                                Text("Add Signature")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .tahoeGlassPill(tint: AppTheme.accentSky.opacity(0.28))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(width: 280)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Tab 2: Ransomware Honeypots, FIM & Rollback Snapshots

    private var ransomwareAndFIMTab: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                // Honeypot Decoys Card
                GlassCard(padding: 16, cornerRadius: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Label("Ransomware Deception Honeypots", systemImage: "exclamationmark.shield.fill")
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text("Deploys hidden canary files and watches them in real time via macOS DispatchSource; any tampering triggers an alert and inspects writer processes.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.white.opacity(0.62))
                            }
                            Spacer()
                            Toggle("", isOn: Binding(
                                get: { state.honeypotArmed },
                                set: { state.setHoneypotArmed($0) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.switch)
                        }

                        if !state.honeypotAlerts.isEmpty {
                            ForEach(state.honeypotAlerts.prefix(5)) { alert in
                                HStack {
                                    Image(systemName: "exclamationmark.triangle.fill")
                                        .foregroundStyle(AppTheme.accentCoral)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(alert.eventDescription)
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundStyle(.white)
                                        Text("\(alert.canaryPath) • Suspects: \(alert.suspectProcesses.isEmpty ? "None captured" : alert.suspectProcesses.joined(separator: ", "))")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.white.opacity(0.65))
                                    }
                                    Spacer()
                                    Text(alert.timestamp, style: .time)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.white.opacity(0.55))
                                }
                                .padding(8)
                                .background(RoundedRectangle(cornerRadius: 10).fill(AppTheme.accentCoral.opacity(0.18)))
                            }
                        }
                    }
                }

                // File Integrity Monitoring (FIM)
                GlassCard(padding: 16, cornerRadius: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Label("File Integrity Monitoring (FIM)", systemImage: "checkmark.seal.fill")
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text("Baselines /etc/hosts, shell profiles, SSH keys, LaunchAgents & custom files with SHA-256 hashes.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.white.opacity(0.62))
                            }
                            Spacer()
                            Button {
                                state.createFIMBaseline()
                            } label: {
                                Text("Create Baseline")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .tahoeGlassPill(tint: AppTheme.accentCyan.opacity(0.28))
                            }
                            .buttonStyle(.plain)

                            Button {
                                if let file = MacSystemHelper.pickFileOrFolder(prompt: "Add File to FIM") {
                                    state.addFIMFile(file)
                                }
                            } label: {
                                Text("Add File…")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.88))
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .tahoeGlassPill()
                            }
                            .buttonStyle(.plain)

                            Button {
                                state.verifyFIMIntegrity()
                            } label: {
                                Text("Verify Now")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(AppTheme.accentEmerald)
                                    .padding(.horizontal, 11)
                                    .padding(.vertical, 6)
                                    .tahoeGlassPill(tint: AppTheme.accentEmerald.opacity(0.22))
                            }
                            .buttonStyle(.plain)
                            .disabled(state.fimEntries.isEmpty)
                        }

                        if state.fimEntries.isEmpty {
                            Text("No FIM baseline created yet. Click 'Create Baseline' to snapshot critical macOS files.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.58))
                        } else {
                            ForEach(state.fimEntries) { entry in
                                HStack(spacing: 10) {
                                    Text(entry.status.rawValue)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(entry.status == .intact ? .black : .white)
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(entry.status == .intact ? AppTheme.accentEmerald : AppTheme.accentCoral))

                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(entry.displayName)
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundStyle(.white)
                                        Text(entry.path)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.white.opacity(0.55))
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    Spacer()
                                    Text(String(entry.baselineSHA256.prefix(12)) + "…")
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.6))
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }

                // Local Rollback Snapshots
                GlassCard(padding: 16, cornerRadius: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Label("Local Rollback Snapshots", systemImage: "clock.arrow.circlepath")
                                    .font(.system(size: 14.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text("Maintain local protected backups of key folders to roll back altered or encrypted files.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.white.opacity(0.62))
                            }
                            Spacer()
                            Button {
                                if let folder = MacSystemHelper.pickFolder() {
                                    Task { await state.createLocalSnapshot(of: folder) }
                                }
                            } label: {
                                Label("Snapshot Folder…", systemImage: "camera.aperture")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .tahoeGlassPill(tint: AppTheme.accentSky.opacity(0.28))
                            }
                            .buttonStyle(.plain)
                        }

                        if state.localSnapshots.isEmpty {
                            Text("No local rollback snapshots saved yet.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.58))
                        } else {
                            ForEach(state.localSnapshots) { snap in
                                HStack {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(snap.label)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(.white)
                                        Text("\(snap.fileCount) files • \(ByteFormatter.format(snap.totalBytes)) • \(snap.sourcePath)")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.white.opacity(0.58))
                                            .lineLimit(1)
                                            .truncationMode(.middle)
                                    }
                                    Spacer()
                                    Button {
                                        Task { await state.restoreLocalSnapshot(snap) }
                                    } label: {
                                        Text("Rollback")
                                            .font(.system(size: 11.5, weight: .semibold))
                                            .foregroundStyle(AppTheme.accentSky)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 5)
                                            .tahoeGlassPill()
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        state.deleteLocalSnapshot(snap)
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(AppTheme.accentCoral)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Tab 3: Network EDR, ARP Spoofing & USB Control

    private var networkAndUSBTab: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                GlassCard(padding: 15, cornerRadius: 16) {
                    HStack(spacing: 14) {
                        VStack(alignment: .leading, spacing: 2) {
                            Label("USB Auto-Scan & Emergency Network Cut-Off", systemImage: "externaldrive.badge.checkmark")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                            Text("Automatically scans newly mounted USB/external drives for signatures & malicious scripts.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.62))
                        }
                        Spacer()
                        Toggle("USB Auto-Scan", isOn: $state.usbAutoScanEnabled)
                            .toggleStyle(.switch)
                            .font(.system(size: 12))

                        Button {
                            showWiFiCutOffConfirm = true
                        } label: {
                            Label("Isolate Wi-Fi", systemImage: "wifi.slash")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .tahoeGlassPill(tint: AppTheme.accentCoral.opacity(0.35))
                        }
                        .buttonStyle(.plain)

                        Button {
                            Task { await state.refreshNetworkEDR() }
                        } label: {
                            Label("Refresh", systemImage: "arrow.clockwise")
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(AppTheme.accentSky)
                                .padding(.horizontal, 11)
                                .padding(.vertical, 6)
                                .tahoeGlassPill()
                        }
                        .buttonStyle(.plain)
                    }
                }

                // LAN Devices & ARP Spoofing Check + DNS Servers
                HStack(alignment: .top, spacing: 12) {
                    GlassCard(padding: 15, cornerRadius: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Label("LAN Devices & ARP Spoof Audit (\(state.lanDevices.count))", systemImage: "wifi.router.fill")
                                    .font(.system(size: 13.5, weight: .semibold))
                                    .foregroundStyle(.white)
                                Spacer()
                            }
                            if state.lanDevices.isEmpty {
                                Text("Click Refresh to inspect local subnet ARP table.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.white.opacity(0.58))
                            } else {
                                ForEach(state.lanDevices.prefix(12)) { dev in
                                    HStack {
                                        VStack(alignment: .leading, spacing: 1) {
                                            HStack(spacing: 6) {
                                                Text(dev.ipAddress)
                                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                                    .foregroundStyle(.white)
                                                if dev.isSpoofSuspect {
                                                    Text("DUPLICATE MAC")
                                                        .font(.system(size: 9.5, weight: .bold))
                                                        .foregroundStyle(.white)
                                                        .padding(.horizontal, 5)
                                                        .padding(.vertical, 1.5)
                                                        .background(Capsule().fill(AppTheme.accentCoral))
                                                }
                                            }
                                            Text("\(dev.hostname) • \(dev.macAddress)")
                                                .font(.system(size: 10.5, design: .monospaced))
                                                .foregroundStyle(.white.opacity(0.58))
                                        }
                                        Spacer()
                                        Text(dev.interfaceName)
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.white.opacity(0.5))
                                    }
                                    .padding(.vertical, 2)
                                }
                            }
                        }
                    }

                    GlassCard(padding: 15, cornerRadius: 16) {
                        VStack(alignment: .leading, spacing: 8) {
                            Label("Active DNS Resolvers", systemImage: "server.rack")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.white)
                            if state.activeDNSServers.isEmpty {
                                Text("No resolvers queried yet.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.white.opacity(0.58))
                            } else {
                                ForEach(state.activeDNSServers, id: \.self) { dns in
                                    Text(dns)
                                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                                        .foregroundStyle(AppTheme.accentSky)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(Capsule().fill(Color.white.opacity(0.08)))
                                }
                            }
                            Spacer(minLength: 0)
                        }
                    }
                    .frame(width: 240)
                }

                // Active Process Sockets & Listening Ports
                GlassCard(padding: 15, cornerRadius: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Active Process Network Sockets (\(state.networkSockets.count))", systemImage: "point.3.connected.trianglepath.dotted")
                            .font(.system(size: 13.5, weight: .semibold))
                            .foregroundStyle(.white)

                        if state.isScanningNetworkEDR {
                            ProgressView("Querying sockets…").controlSize(.small)
                        } else if state.networkSockets.isEmpty {
                            Text("Click Refresh to inspect listening ports and outbound connections.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.58))
                        } else {
                            ForEach(state.networkSockets.prefix(25)) { sock in
                                HStack(spacing: 10) {
                                    Text(sock.processName)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.white)
                                        .frame(width: 110, alignment: .leading)
                                        .lineLimit(1)
                                    Text("PID \(sock.pid)")
                                        .font(.system(size: 10.5, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.48))
                                        .frame(width: 68, alignment: .leading)
                                    Text(sock.endpoint)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.82))
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    Text(sock.state)
                                        .font(.system(size: 10, weight: .semibold))
                                        .foregroundStyle(sock.state == "LISTEN" ? AppTheme.accentAmber : AppTheme.accentCyan)
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    // MARK: - Tab 4: macOS Hardening, Clipboard/DLP Guard & Local Encrypted Password Vault

    private var hardeningAndVaultTab: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                // macOS Posture Audit
                GlassCard(padding: 15, cornerRadius: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("macOS System Hardening & Patch Posture", systemImage: "checkmark.shield.fill")
                                .font(.system(size: 14.5, weight: .semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            Button {
                                Task { await state.runHardeningAudit() }
                            } label: {
                                Label("Re-Audit", systemImage: "arrow.clockwise")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(AppTheme.accentSky)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .tahoeGlassPill()
                            }
                            .buttonStyle(.plain)
                        }

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(state.postureChecks) { check in
                                HStack(alignment: .top, spacing: 10) {
                                    Image(systemName: check.iconName)
                                        .foregroundStyle(
                                            check.state == .protected ? AppTheme.accentEmerald :
                                            check.state == .warning ? AppTheme.accentAmber : .white.opacity(0.6)
                                        )
                                        .frame(width: 22)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack {
                                            Text(check.name)
                                                .font(.system(size: 12.5, weight: .semibold))
                                                .foregroundStyle(.white)
                                            Spacer()
                                            Text(check.state.rawValue)
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(
                                                    check.state == .protected ? AppTheme.accentEmerald : AppTheme.accentAmber
                                                )
                                        }
                                        Text(check.summary)
                                            .font(.system(size: 11))
                                            .foregroundStyle(.white.opacity(0.68))
                                    }
                                }
                                .padding(10)
                                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.05)))
                            }
                        }
                    }
                }

                // Clipboard Guard & DLP Folder Scanner
                GlassCard(padding: 15, cornerRadius: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Label("Clipboard Sensitive-Data Guard & DLP Scanner", systemImage: "doc.on.clipboard.fill")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white)
                                Text("Detects payment cards (Luhn), AWS/API tokens & private keys in clipboard (auto-clears in 30s) or unencrypted files.")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(.white.opacity(0.62))
                            }
                            Spacer()
                            Toggle("Clipboard Guard", isOn: Binding(
                                get: { state.clipboardGuardEnabled },
                                set: { state.setClipboardGuardEnabled($0) }
                            ))
                            .toggleStyle(.switch)
                            .font(.system(size: 12))
                        }

                        HStack(spacing: 10) {
                            Button {
                                state.clearClipboardNow()
                            } label: {
                                Text("Clear Clipboard Now")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.9))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .tahoeGlassPill()
                            }
                            .buttonStyle(.plain)

                            Button {
                                if let folder = MacSystemHelper.pickFolder() {
                                    Task { await state.scanDLPFolder(folder) }
                                }
                            } label: {
                                Label(state.isScanningDLP ? "Scanning…" : "DLP Scan Folder…", systemImage: "doc.text.magnifyingglass")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(AppTheme.accentSky)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .tahoeGlassPill(tint: AppTheme.accentSky.opacity(0.2))
                            }
                            .buttonStyle(.plain)
                            .disabled(state.isScanningDLP)
                        }

                        ForEach(state.dlpFindings.prefix(8)) { leak in
                            HStack {
                                severityBadge(leak.severity)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(leak.title)
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(.white)
                                    Text(leak.detail)
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.white.opacity(0.65))
                                }
                                Spacer()
                                if let url = leak.url {
                                    Button {
                                        MacSystemHelper.revealInFinder(url)
                                    } label: {
                                        Image(systemName: "magnifyingglass.circle")
                                            .foregroundStyle(.white.opacity(0.65))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }

                // Local Encrypted Password Generator & Vault
                GlassCard(padding: 15, cornerRadius: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Label("Local Encrypted Password Vault (AES-256-GCM + Keychain)", systemImage: "key.fill")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            Button {
                                newCredPassword = LocalPasswordVaultService.generateStrongPassword()
                            } label: {
                                Label("Generate Strong Password", systemImage: "wand.and.stars")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(AppTheme.accentSky)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .tahoeGlassPill()
                            }
                            .buttonStyle(.plain)
                        }

                        HStack(spacing: 8) {
                            TextField("Site / Label", text: $newCredTitle)
                                .textFieldStyle(.roundedBorder)
                            TextField("Username / Email", text: $newCredUsername)
                                .textFieldStyle(.roundedBorder)
                            TextField("Password", text: $newCredPassword)
                                .textFieldStyle(.roundedBorder)
                            Button {
                                guard !newCredTitle.trimmingCharacters(in: .whitespaces).isEmpty else { return }
                                state.saveVaultCredential(
                                    VaultCredential(
                                        title: newCredTitle.trimmingCharacters(in: .whitespaces),
                                        username: newCredUsername.trimmingCharacters(in: .whitespaces),
                                        password: newCredPassword,
                                        url: newCredURL
                                    )
                                )
                                newCredTitle = ""
                                newCredUsername = ""
                                newCredPassword = LocalPasswordVaultService.generateStrongPassword()
                            } label: {
                                Text("Save")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 6)
                                    .tahoeGlassPill(tint: AppTheme.accentEmerald.opacity(0.32))
                            }
                            .buttonStyle(.plain)
                        }

                        if !state.vaultCredentials.isEmpty {
                            ForEach(state.vaultCredentials) { cred in
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(cred.title)
                                            .font(.system(size: 12.5, weight: .semibold))
                                            .foregroundStyle(.white)
                                        Text(cred.username)
                                            .font(.system(size: 11))
                                            .foregroundStyle(.white.opacity(0.58))
                                    }
                                    Spacer()
                                    Text(revealedCredIDs.contains(cred.id) ? cred.password : "••••••••••••")
                                        .font(.system(size: 11.5, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.85))
                                    Button {
                                        if revealedCredIDs.contains(cred.id) {
                                            revealedCredIDs.remove(cred.id)
                                        } else {
                                            revealedCredIDs.insert(cred.id)
                                        }
                                    } label: {
                                        Image(systemName: revealedCredIDs.contains(cred.id) ? "eye.slash" : "eye")
                                            .foregroundStyle(.white.opacity(0.68))
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        NSPasteboard.general.clearContents()
                                        NSPasteboard.general.setString(cred.password, forType: .string)
                                        state.showBanner("Copied password for '\(cred.title)'.")
                                    } label: {
                                        Image(systemName: "doc.on.doc")
                                            .foregroundStyle(AppTheme.accentSky)
                                    }
                                    .buttonStyle(.plain)

                                    Button {
                                        state.deleteVaultCredential(cred)
                                    } label: {
                                        Image(systemName: "trash")
                                            .foregroundStyle(AppTheme.accentCoral)
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(.vertical, 3)
                            }
                        }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 24)
        }
    }

    private func domePill(label: String, active: Bool, count: Int?) -> some View {
        HStack(spacing: 5) {
            Circle()
                .fill(active ? AppTheme.accentEmerald : Color.white.opacity(0.28))
                .frame(width: 6, height: 6)
            Text(count.map { "\(label) (\($0))" } ?? label)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(active ? 0.9 : 0.5))
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.white.opacity(0.08)))
    }

    private func severityBadge(_ severity: ThreatSeverity) -> some View {
        let color: Color = {
            switch severity {
            case .critical: return AppTheme.accentCoral
            case .high: return Color.orange
            case .medium: return AppTheme.accentAmber
            case .low: return AppTheme.accentSky
            }
        }()
        return Text(severity.rawValue.uppercased())
            .font(.system(size: 9.5, weight: .bold))
            .foregroundStyle(severity == .medium ? .black : .white)
            .padding(.horizontal, 7)
            .padding(.vertical, 2.5)
            .background(Capsule().fill(color))
    }
}
