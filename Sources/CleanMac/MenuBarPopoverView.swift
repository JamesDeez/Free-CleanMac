import SwiftUI
import AppKit
import CleanMacCore

struct MenuBarPopoverView: View {
    @Bindable var state: AppState
    let drawerController: NetworkDrawerWindowController
    let onRequestWindow: () -> NSWindow?
    let onOpenMainWindow: () -> Void

    @State private var activeDrawer: SideDrawerKind?

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 14) {
                headerSection
                bentoGrid
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 14)

            Spacer(minLength: 0)

            Rectangle()
                .fill(Color.white.opacity(0.10))
                .frame(height: 0.75)

            footerBar
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
        }
        .frame(width: 392, height: 422)
        .background(SpectrumGlassBackdrop(material: .hudWindow))
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(AppTheme.specularRim, lineWidth: 0.9)
        )
        .preferredColorScheme(.dark)
    }

    private func toggleDrawer(_ kind: SideDrawerKind) {
        if activeDrawer == kind {
            closeDrawer()
        } else {
            openDrawer(kind)
        }
    }

    private func openDrawer(_ kind: SideDrawerKind) {
        guard let window = onRequestWindow() else { return }
        activeDrawer = kind
        drawerController.show(kind: kind, attachedTo: window, state: state) {
            activeDrawer = nil
        }
    }

    private func closeDrawer() {
        activeDrawer = nil
        drawerController.hide(animated: true)
    }

    // MARK: - Header ("Mac Health: Excellent" + Glowing Mac Icon)

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text("Mac Health:")
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.95))
                    Text(state.metrics.healthStatus.rawValue)
                        .font(.system(size: 16, weight: .semibold, design: .rounded))
                        .foregroundStyle(AppTheme.healthColor(for: state.metrics.healthStatus))
                }
                HStack(spacing: 6) {
                    Text(state.metrics.macDisplayName)
                        .font(.system(size: 12, weight: .regular))
                        .foregroundStyle(.white.opacity(0.66))
                    if state.liveShieldEnabled {
                        HStack(spacing: 3) {
                            Image(systemName: "checkmark.shield.fill")
                                .font(.system(size: 9.5))
                            Text("Shield On")
                                .font(.system(size: 10, weight: .semibold))
                        }
                        .foregroundStyle(AppTheme.accentEmerald)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(AppTheme.accentEmerald.opacity(0.16)))
                    }
                }
            }

            Spacer()

            ZStack {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [
                                AppTheme.accentSky.opacity(0.36),
                                AppTheme.accentViolet.opacity(0.10),
                                Color.clear
                            ],
                            center: .center,
                            startRadius: 2,
                            endRadius: 30
                        )
                    )
                    .frame(width: 54, height: 42)

                Image(systemName: state.metrics.batteryPercent != nil ? "laptopcomputer" : "desktopcomputer")
                    .font(.system(size: 28, weight: .light))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.white, AppTheme.accentSky],
                            startPoint: .top,
                            endPoint: .bottom
                        ),
                        AppTheme.accentSky.opacity(0.75)
                    )
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 2)
    }

    // MARK: - 2-Column Clean Bento Grid

    private var bentoGrid: some View {
        TahoeGlassGroup(spacing: 10) {
            VStack(spacing: 10) {
                HStack(spacing: 10) {
                    storageCard
                    memoryCard
                }
                HStack(spacing: 10) {
                    batteryCard
                    cpuCard
                }
                HStack(alignment: .top, spacing: 10) {
                    networkCard
                    externalDrivesCard
                }
            }
        }
    }

    private var storageCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "internaldrive.fill")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white.opacity(0.82))
                    .frame(width: 20)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Macintosh HD")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineLimit(1)
                    Text("Available: \(ByteFormatter.format(state.metrics.diskAvailableBytes))")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.76))
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                }
            }

            Spacer(minLength: 8)

            HStack {
                Spacer()
                Button {
                    state.selectedSection = .systemJunk
                    onOpenMainWindow()
                    Task { await state.scanSystemJunk() }
                } label: {
                    Text("Free Up")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(AppTheme.accentSky)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .tahoeGlassSurface(cornerRadius: 16, interactive: true)
    }

    private var memoryCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "memorychip.fill")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white.opacity(0.82))
                    .frame(width: 20)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Memory")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                    Text(String(format: "Pressure: %.0f%%", state.metrics.memoryPressurePercent))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.76))
                }
            }

            Spacer(minLength: 8)

            HStack {
                Spacer()
                Button {
                    state.selectedSection = .systemHealth
                    onOpenMainWindow()
                } label: {
                    Text("Optimize")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(AppTheme.accentSky)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, minHeight: 92, alignment: .topLeading)
        .tahoeGlassSurface(cornerRadius: 16, interactive: true)
    }

    private var batteryCard: some View {
        Button {
            toggleDrawer(.battery)
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: batteryIconName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(state.metrics.batteryIsCharging ? AppTheme.accentEmerald : .white.opacity(0.82))
                    .frame(width: 20)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text("Battery")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.95))
                        Spacer()
                        if let pct = state.metrics.batteryPercent {
                            Text("\(pct)%")
                                .font(.system(size: 12.5, weight: .semibold))
                                .monospacedDigit()
                                .foregroundStyle(.white.opacity(0.85))
                        }
                    }
                    Text(state.metrics.batteryTimeDescription)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.74))
                        .lineLimit(1)
                }
            }
            .padding(13)
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .topLeading)
            .tahoeGlassSurface(cornerRadius: 16, interactive: true)
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(activeDrawer == .battery ? AppTheme.accentEmerald.opacity(0.85) : Color.clear, lineWidth: 1.4)
                    .animation(.easeInOut(duration: 0.2), value: activeDrawer)
            )
        }
        .buttonStyle(.plain)
        .help("Click to see apps using the most battery energy")
    }

    private var cpuCard: some View {
        Button {
            state.selectedSection = .systemHealth
            onOpenMainWindow()
        } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "cpu.fill")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white.opacity(0.82))
                    .frame(width: 20)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 3) {
                    Text("CPU")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.95))
                    Text(String(format: "Load: %.0f%%", state.metrics.cpuUsagePercent))
                        .font(.system(size: 11.5))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.74))
                }
                Spacer(minLength: 0)
            }
            .padding(13)
            .frame(maxWidth: .infinity, minHeight: 68, alignment: .topLeading)
            .tahoeGlassSurface(cornerRadius: 16, interactive: true)
        }
        .buttonStyle(.plain)
    }

    private var networkCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                toggleDrawer(.network)
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: state.metrics.networkName == "Offline" ? "wifi.slash" : "wifi")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.86))
                        Text(state.metrics.networkName)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.95))
                            .lineLimit(1)
                        Spacer(minLength: 0)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.up")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.7))
                            Text(ByteFormatter.formatSpeed(state.metrics.networkOutBytesPerSec))
                                .font(.system(size: 11.5))
                                .monospacedDigit()
                                .foregroundStyle(.white.opacity(0.78))
                        }
                        HStack(spacing: 6) {
                            Image(systemName: "arrow.down")
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.7))
                            Text(ByteFormatter.formatSpeed(state.metrics.networkInBytesPerSec))
                                .font(.system(size: 11.5))
                                .monospacedDigit()
                                .foregroundStyle(.white.opacity(0.78))
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer(minLength: 4)

            HStack {
                if let result = state.lastSpeedTestResult, !state.isRunningSpeedTest, activeDrawer != .network {
                    Text(String(format: "%.0f Mbps", result.downloadMbps))
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(AppTheme.accentEmerald)
                }
                Spacer()
                Button {
                    if state.isRunningSpeedTest {
                        state.stopNetworkSpeedTest()
                    } else {
                        openDrawer(.network)
                        state.runNetworkSpeedTest()
                    }
                } label: {
                    Text(state.isRunningSpeedTest ? "Stop" : "Test Speed")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(AppTheme.accentSky)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
        .tahoeGlassSurface(cornerRadius: 16, interactive: true)
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(activeDrawer == .network ? AppTheme.accentSky.opacity(0.85) : Color.clear, lineWidth: 1.4)
                .animation(.easeInOut(duration: 0.2), value: activeDrawer)
        )
    }

    private var externalDrivesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("External Drives")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.95))

            if state.metrics.externalDrives.isEmpty {
                Text("No devices connected")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.68))
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(state.metrics.externalDrives.prefix(2)) { drive in
                        HStack(spacing: 6) {
                            VStack(alignment: .leading, spacing: 1) {
                                Text(drive.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.9))
                                    .lineLimit(1)
                                Text("\(ByteFormatter.format(drive.availableBytes)) free")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.white.opacity(0.58))
                            }
                            Spacer(minLength: 4)
                            Button {
                                _ = MacSystemHelper.ejectVolume(drive.url)
                            } label: {
                                Image(systemName: "eject.fill")
                                    .font(.system(size: 10))
                                    .foregroundStyle(.white.opacity(0.75))
                            }
                            .buttonStyle(.plain)
                            .help("Eject \(drive.name)")
                        }
                    }
                }
            }

            Spacer(minLength: 0)
        }
        .padding(13)
        .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
        .tahoeGlassSurface(cornerRadius: 16, interactive: false)
    }

    // MARK: - Minimalist Glass Footer

    private var footerBar: some View {
        HStack {
            footerIconButton(systemName: "sparkles", helpText: "Run Smart Scan") {
                state.selectedSection = .smartScan
                onOpenMainWindow()
                Task { await state.runSmartScan() }
            }

            Spacer()

            Button {
                onOpenMainWindow()
            } label: {
                Text("Open CleanMac")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.horizontal, 18)
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Spacer()

            HStack(spacing: 6) {
                footerIconButton(systemName: "circle.hexagongrid.fill", helpText: "Open Space Lens") {
                    state.selectedSection = .spaceLens
                    onOpenMainWindow()
                }

                Menu {
                    Button("Open CleanMac") {
                        onOpenMainWindow()
                    }
                    Button("Run Smart Scan") {
                        state.selectedSection = .smartScan
                        onOpenMainWindow()
                        Task { await state.runSmartScan() }
                    }
                    Button("Empty Trash…") {
                        state.selectedSection = .systemJunk
                        onOpenMainWindow()
                        Task { await state.scanSystemJunk() }
                    }
                    Divider()
                    Button("Full Disk Access Settings…") {
                        MacSystemHelper.openFullDiskAccessSettings()
                    }
                    Divider()
                    Button("Quit CleanMac") {
                        NSApp.terminate(nil)
                    }
                } label: {
                    ZStack {
                        Color.clear
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white.opacity(0.9))
                    }
                    .frame(width: 28, height: 26)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .menuIndicator(.hidden)
                .frame(width: 28, height: 26)
                .tahoeGlassSurface(cornerRadius: 8, interactive: true)
                .help("Settings & Quit")
            }
        }
    }

    private func footerIconButton(systemName: String, helpText: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.86))
                .frame(width: 28, height: 26)
                .tahoeGlassSurface(cornerRadius: 8, interactive: true)
        }
        .buttonStyle(.plain)
        .help(helpText)
    }

    private var batteryIconName: String {
        if state.metrics.batteryIsCharging {
            return "battery.100.bolt"
        }
        guard let pct = state.metrics.batteryPercent else { return "powerplug.fill" }
        switch pct {
        case 80...100: return "battery.100"
        case 55..<80: return "battery.75"
        case 30..<55: return "battery.50"
        default: return "battery.25"
        }
    }
}
