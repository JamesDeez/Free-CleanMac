import SwiftUI
import CleanMacCore

// MARK: - Optimization View (Launch Agents & Startup Items)

struct OptimizationView: View {
    @Bindable var state: AppState
    @State private var agentToRemove: LaunchAgentItem?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Optimization")
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.96))
                    Text("Manage background LaunchAgents and clean up orphaned startup plists.")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.58))
                }
                Spacer()
                Button {
                    Task { await state.scanLaunchAgents() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .tahoeGlassPill(tint: AppTheme.accentEmerald.opacity(0.32))
                }
                .buttonStyle(.plain)
                .disabled(state.isScanningAgents)
            }
            .padding(.leading, 24)
            .padding(.trailing, 175)
            .padding(.top, 20)
            .padding(.bottom, 14)

            if state.launchAgents.isEmpty {
                ModuleHeroStage(
                    title: "Optimization",
                    subtitle: "Audit background LaunchAgents that start automatically at login and clear orphaned plists.",
                    emblemIcon: "bolt.fill",
                    accentColor: AtmosphericPalette.electricIndigo.primaryColor,
                    secondaryColor: AtmosphericPalette.orchidPulse.primaryColor,
                    features: [
                        HeroFeatureRow(icon: "gearshape.2.fill", title: "Manage Login LaunchAgents"),
                        HeroFeatureRow(icon: "exclamationmark.triangle.fill", title: "Detect Orphaned Background Items"),
                        HeroFeatureRow(icon: "speedometer", title: "Faster Login & Lighter Load")
                    ],
                    buttonTitle: "Scan",
                    isScanning: state.isScanningAgents,
                    onPrimaryAction: {
                        Task { await state.scanLaunchAgents() }
                    }
                )
            } else {
                List {
                    ForEach(state.launchAgents) { agent in
                        HStack(spacing: 12) {
                            Image(systemName: agent.isOrphaned ? "exclamationmark.triangle.fill" : "gearshape.2.fill")
                                .foregroundStyle(agent.isOrphaned ? AppTheme.accentAmber : AppTheme.accentEmerald)
                                .frame(width: 22)

                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 7) {
                                    Text(agent.label)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.95))

                                    Text(agent.domain == .user ? "User" : "System")
                                        .font(.system(size: 10, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.75))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1.5)
                                        .background(Capsule().fill(Color.white.opacity(0.10)))

                                    if agent.isOrphaned {
                                        Text("ORPHANED")
                                            .font(.system(size: 9.5, weight: .bold))
                                            .foregroundStyle(.black)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 1.5)
                                            .background(Capsule().fill(AppTheme.accentAmber))
                                    }
                                    if agent.runAtLoad {
                                        Text("RunAtLoad")
                                            .font(.system(size: 10))
                                            .foregroundStyle(AppTheme.accentSky)
                                    }
                                }

                                Text(agent.programDescription)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.5))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }

                            Spacer()

                            if agent.domain == .user {
                                Toggle("", isOn: Binding(
                                    get: { agent.isEnabled },
                                    set: { _ in Task { await state.toggleLaunchAgent(agent) } }
                                ))
                                .labelsHidden()
                                .toggleStyle(.switch)
                                .controlSize(.small)

                                Button {
                                    agentToRemove = agent
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(AppTheme.accentCoral)
                                }
                                .buttonStyle(.plain)
                                .help("Remove LaunchAgent plist")
                            } else {
                                Text("Read-only")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.white.opacity(0.42))
                            }

                            Button {
                                MacSystemHelper.revealInFinder(agent.url)
                            } label: {
                                Image(systemName: "magnifyingglass.circle")
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            .buttonStyle(.plain)
                        }
                        .padding(.vertical, 4)
                        .listRowBackground(Color.clear)
                        .listRowSeparatorTint(Color.white.opacity(0.07))
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .tahoeGlassSurface(cornerRadius: 16)
                .padding(.horizontal, 20)
                .padding(.bottom, 14)
            }
        }
        .task {
            if state.launchAgents.isEmpty {
                await state.scanLaunchAgents()
            }
        }
        .alert("Remove LaunchAgent?", isPresented: Binding(
            get: { agentToRemove != nil },
            set: { if !$0 { agentToRemove = nil } }
        )) {
            Button("Cancel", role: .cancel) { agentToRemove = nil }
            Button("Remove", role: .destructive) {
                if let item = agentToRemove {
                    agentToRemove = nil
                    Task { await state.removeLaunchAgent(item) }
                }
            }
        } message: {
            if let item = agentToRemove {
                Text("Unload and remove '\(item.label)' from ~/Library/LaunchAgents?")
            }
        }
    }
}

// MARK: - Maintenance View

struct MaintenanceView: View {
    @Bindable var state: AppState

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Maintenance")
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.96))
                    Text("Safe macOS maintenance tasks to clear DNS, refresh thumbnails, repair Open With, and inspect disk health.")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.58))
                }

                TahoeGlassGroup(spacing: 12) {
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        ForEach(MaintenanceTaskKind.allCases) { task in
                            GlassCard(padding: 15, cornerRadius: 16, interactive: true) {
                                VStack(alignment: .leading, spacing: 9) {
                                    HStack {
                                        Image(systemName: task.iconName)
                                            .font(.system(size: 16, weight: .medium))
                                            .foregroundStyle(AppTheme.accentSky)
                                            .frame(width: 28, height: 28)

                                        Spacer()

                                        Button {
                                            Task { await state.runMaintenanceTask(task) }
                                        } label: {
                                            if state.runningMaintenanceTask == task {
                                                ProgressView().controlSize(.small)
                                            } else {
                                                Text("Run")
                                                    .font(.system(size: 12, weight: .semibold))
                                                    .foregroundStyle(AppTheme.accentSky)
                                                    .padding(.horizontal, 12)
                                                    .padding(.vertical, 4)
                                                    .tahoeGlassPill(tint: AppTheme.accentSky.opacity(0.16))
                                            }
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(state.runningMaintenanceTask != nil)
                                    }

                                    Text(task.rawValue)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.95))

                                    Text(task.description)
                                        .font(.system(size: 11.5))
                                        .foregroundStyle(.white.opacity(0.6))
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                }

                GlassCard(padding: 15, cornerRadius: 16) {
                    HStack(spacing: 12) {
                        Image(systemName: state.hasFullDiskAccess ? "checkmark.shield.fill" : "lock.shield.fill")
                            .font(.system(size: 20))
                            .foregroundStyle(state.hasFullDiskAccess ? AppTheme.accentEmerald : AppTheme.accentAmber)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(state.hasFullDiskAccess ? "Full Disk Access Active" : "Full Disk Access Recommended")
                                .font(.system(size: 13.5, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.95))
                            Text("Lets CleanMac inspect and empty ~/.Trash, Safari caches, and protected containers.")
                                .font(.system(size: 11.5))
                                .foregroundStyle(.white.opacity(0.6))
                        }
                        Spacer()
                        Button {
                            MacSystemHelper.openFullDiskAccessSettings()
                        } label: {
                            Text("Open Settings")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(AppTheme.accentSky)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .tahoeGlassPill()
                        }
                        .buttonStyle(.plain)
                    }
                }

                if !state.maintenanceHistory.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Recent Output")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.88))

                        ForEach(state.maintenanceHistory.prefix(6)) { entry in
                            GlassCard(padding: 13, cornerRadius: 14) {
                                VStack(alignment: .leading, spacing: 5) {
                                    HStack {
                                        Image(systemName: entry.succeeded ? "checkmark.circle.fill" : "xmark.octagon.fill")
                                            .foregroundStyle(entry.succeeded ? AppTheme.accentEmerald : AppTheme.accentCoral)
                                        Text(entry.task.rawValue)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(.white.opacity(0.95))
                                        Spacer()
                                        Text(entry.timestamp, style: .time)
                                            .font(.system(size: 11))
                                            .foregroundStyle(.white.opacity(0.48))
                                    }
                                    Text(entry.output)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.78))
                                        .textSelection(.enabled)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.leading, 24)
            .padding(.trailing, 24)
            .padding(.top, 52)
            .padding(.bottom, 24)
        }
    }
}

// MARK: - System Health Monitor View

struct SystemHealthView: View {
    @Bindable var state: AppState

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("System Monitor")
                            .font(.system(size: 24, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.96))
                        Text("Real-time CPU, Memory Pressure, Storage, Network, Battery & Top Consumers.")
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.58))
                    }
                    Spacer()
                    HStack(spacing: 5) {
                        Text("Health:")
                            .foregroundStyle(.white.opacity(0.6))
                        Text(state.metrics.healthStatus.rawValue)
                            .fontWeight(.semibold)
                            .foregroundStyle(AppTheme.healthColor(for: state.metrics.healthStatus))
                    }
                    .font(.system(size: 12.5))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .tahoeGlassPill(interactive: false)
                }

                TahoeGlassGroup(spacing: 12) {
                    VStack(spacing: 12) {
                        HStack(spacing: 12) {
                            GlassCard(padding: 16, cornerRadius: 18) {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        Label("CPU Load", systemImage: "cpu.fill")
                                            .font(.system(size: 13.5, weight: .semibold))
                                            .foregroundStyle(.white.opacity(0.92))
                                        Spacer()
                                        Text(String(format: "%.1f%%", state.metrics.cpuUsagePercent))
                                            .font(.system(size: 19, weight: .semibold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.accentSky)
                                    }
                                    SparklineChart(values: state.cpuHistory, color: AppTheme.accentSky)
                                        .frame(height: 58)
                                    HStack {
                                        Text(String(format: "User: %.1f%%", state.metrics.cpuUserPercent))
                                        Spacer()
                                        Text(String(format: "System: %.1f%%", state.metrics.cpuSystemPercent))
                                    }
                                    .font(.system(size: 11))
                                    .foregroundStyle(.white.opacity(0.56))
                                }
                            }

                            GlassCard(padding: 16, cornerRadius: 18) {
                                VStack(alignment: .leading, spacing: 10) {
                                    HStack {
                                        Label("Memory", systemImage: "memorychip.fill")
                                            .font(.system(size: 13.5, weight: .semibold))
                                            .foregroundStyle(.white.opacity(0.92))
                                        Spacer()
                                        Text(String(format: "Pressure %.0f%%", state.metrics.memoryPressurePercent))
                                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(AppTheme.accentViolet)
                                    }
                                    SparklineChart(values: state.memoryHistory, color: AppTheme.accentViolet)
                                        .frame(height: 58)
                                    HStack {
                                        Text("Used: \(ByteFormatter.format(Int64(state.metrics.memoryUsedBytes))) / \(ByteFormatter.format(Int64(state.metrics.memoryTotalBytes)))")
                                        Spacer()
                                        Text("Compressed: \(ByteFormatter.format(Int64(state.metrics.memoryCompressedBytes)))")
                                    }
                                    .font(.system(size: 11))
                                    .foregroundStyle(.white.opacity(0.56))
                                }
                            }
                        }

                        HStack(spacing: 12) {
                            GlassCard(padding: 15, cornerRadius: 16) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Label("Macintosh HD", systemImage: "internaldrive.fill")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.92))
                                    Text("\(ByteFormatter.format(state.metrics.diskAvailableBytes)) Free")
                                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                                        .foregroundStyle(AppTheme.accentSky)
                                    Text("of \(ByteFormatter.format(state.metrics.diskTotalBytes)) total")
                                        .font(.system(size: 11))
                                        .foregroundStyle(.white.opacity(0.55))
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            GlassCard(padding: 15, cornerRadius: 16) {
                                VStack(alignment: .leading, spacing: 6) {
                                    HStack {
                                        Label(state.metrics.networkName, systemImage: "wifi")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(.white.opacity(0.92))
                                        Spacer()
                                        Button {
                                            Task { await state.runMaintenanceTask(.flushDNS) }
                                        } label: {
                                            Text("Flush DNS")
                                                .font(.system(size: 11, weight: .semibold))
                                                .foregroundStyle(AppTheme.accentSky)
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .tahoeGlassPill(tint: AppTheme.accentSky.opacity(0.14))
                                        }
                                        .buttonStyle(.plain)
                                        .disabled(state.runningMaintenanceTask != nil)
                                    }
                                    HStack(spacing: 12) {
                                        Label(ByteFormatter.formatSpeed(state.metrics.networkInBytesPerSec), systemImage: "arrow.down")
                                            .foregroundStyle(AppTheme.accentEmerald)
                                        Label(ByteFormatter.formatSpeed(state.metrics.networkOutBytesPerSec), systemImage: "arrow.up")
                                            .foregroundStyle(AppTheme.accentSky)
                                    }
                                    .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                    if let speed = state.lastSpeedTestResult {
                                        Text(String(format: "Last test: ↓ %.1f / ↑ %.1f Mbps", speed.downloadMbps, speed.uploadMbps))
                                            .font(.system(size: 11))
                                            .foregroundStyle(.white.opacity(0.62))
                                    } else {
                                        Text("Live throughput")
                                            .font(.system(size: 11))
                                            .foregroundStyle(.white.opacity(0.55))
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            GlassCard(padding: 15, cornerRadius: 16) {
                                VStack(alignment: .leading, spacing: 6) {
                                    Label("Battery", systemImage: state.metrics.batteryIsCharging ? "battery.100.bolt" : "battery.75")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.92))
                                    Text(state.metrics.batteryPercent.map { "\($0)%" } ?? "AC Power")
                                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                                        .foregroundStyle(AppTheme.accentEmerald)
                                    Text(state.metrics.batteryTimeDescription)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.white.opacity(0.55))
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }

                        GlassCard(padding: 16, cornerRadius: 18) {
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Top CPU Consumers")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.94))

                                ForEach(state.metrics.topProcesses) { proc in
                                    HStack {
                                        Text(proc.name)
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundStyle(.white.opacity(0.92))
                                        Text("PID \(proc.id)")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.42))
                                        Spacer()
                                        Text(String(format: "%.1f%% CPU", proc.cpuPercent))
                                            .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                            .foregroundStyle(proc.cpuPercent > 40 ? AppTheme.accentCoral : AppTheme.accentSky)
                                            .frame(width: 88, alignment: .trailing)
                                        Text(String(format: "%.0f MB", proc.memoryMB))
                                            .font(.system(size: 12, design: .monospaced))
                                            .foregroundStyle(.white.opacity(0.7))
                                            .frame(width: 72, alignment: .trailing)
                                    }
                                    .padding(.vertical, 2.5)
                                }
                            }
                        }
                    }
                }
            }
            .padding(.leading, 24)
            .padding(.trailing, 24)
            .padding(.top, 52)
            .padding(.bottom, 24)
        }
    }
}
