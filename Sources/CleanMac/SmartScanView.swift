import SwiftUI
import CleanMacCore

struct SmartScanView: View {
    @Bindable var state: AppState
    @State private var showConfirmClean = false

    var body: some View {
        Group {
            if state.smartScanCompleted && !state.isSmartScanning {
                resultsStage
            } else {
                ModuleHeroStage(
                    title: "Smart Scan",
                    subtitle: "Keep your Mac clean, fast, and uncluttered with a single comprehensive checkup.",
                    emblemIcon: "sparkles",
                    accentColor: AtmosphericPalette.coralFlame.primaryColor,
                    secondaryColor: AtmosphericPalette.sunsetTangerine.primaryColor,
                    features: [
                        HeroFeatureRow(icon: "wand.and.stars", title: "System & Developer Junk"),
                        HeroFeatureRow(icon: "externaldrive.badge.timemachine", title: "Large & Forgotten Files"),
                        HeroFeatureRow(icon: "bolt.fill", title: "Startup Agents & Speed")
                    ],
                    buttonTitle: "Scan",
                    isScanning: state.isSmartScanning,
                    statusText: state.smartScanStatus,
                    onPrimaryAction: {
                        Task { await state.runSmartScan() }
                    }
                )
            }
        }
        .alert("Clean Selected Junk?", isPresented: $showConfirmClean) {
            Button("Cancel", role: .cancel) {}
            Button(state.deletionMode == .moveToTrash ? "Move to Trash" : "Delete Permanently", role: .destructive) {
                Task { await state.cleanSelectedJunk() }
            }
        } message: {
            Text(
                state.deletionMode == .moveToTrash
                    ? "Move \(state.selectedJunkCount) selected junk items (\(ByteFormatter.format(state.selectedJunkSize))) to Trash? Items already in Trash will be emptied permanently."
                    : "Permanently delete \(state.selectedJunkCount) selected junk items (\(ByteFormatter.format(state.selectedJunkSize)))? This cannot be undone."
            )
        }
    }

    private var resultsStage: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 36)

            VStack(spacing: 6) {
                Text(state.selectedJunkSize > 0 ? ByteFormatter.format(state.selectedJunkSize) : "All Clean")
                    .font(.system(size: 42, weight: .light, design: .rounded))
                    .foregroundStyle(.white)
                Text(
                    state.selectedJunkSize > 0
                        ? "Ready to clean safely (\(state.deletionMode == .moveToTrash ? "Move to Trash" : "Permanent Delete"))"
                        : "Your Mac is in great shape."
                )
                .font(.system(size: 13.5))
                .foregroundStyle(.white.opacity(0.74))
            }

            Spacer(minLength: 26)

            TahoeGlassGroup(spacing: 14) {
                HStack(spacing: 14) {
                    resultCard(
                        title: "Cleanup",
                        metric: ByteFormatter.format(state.totalJunkSize),
                        subtitle: "\(state.junkGroups.count) categories found",
                        actionLabel: "Review",
                        icon: "wand.and.stars",
                        accent: AppTheme.accentEmerald
                    ) {
                        state.selectedSection = .systemJunk
                    }

                    resultCard(
                        title: "Large Files",
                        metric: "\(state.largeFiles.count) files",
                        subtitle: ByteFormatter.format(state.largeFiles.reduce(0) { $0 + $1.size }) + " over 100 MB",
                        actionLabel: "Explore",
                        icon: "externaldrive.badge.timemachine",
                        accent: AppTheme.accentMagenta
                    ) {
                        state.selectedSection = .largeFiles
                    }

                    resultCard(
                        title: "Startup Items",
                        metric: "\(state.launchAgents.count) agents",
                        subtitle: "\(state.orphanedAgentsCount) orphaned plist(s)",
                        actionLabel: "Optimize",
                        icon: "bolt.fill",
                        accent: AppTheme.accentSky
                    ) {
                        state.selectedSection = .optimization
                    }
                }
            }
            .padding(.horizontal, 36)

            Spacer(minLength: 28)

            HStack(spacing: 22) {
                Button {
                    Task { await state.runSmartScan() }
                } label: {
                    Text("Scan Again")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.88))
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .tahoeGlassPill()
                }
                .buttonStyle(.plain)

                GlossyScanButton(
                    title: state.selectedJunkSize > 0 ? "Clean" : "Done",
                    accentColor: state.selectedJunkSize > 0 ? AppTheme.accentEmerald : Color(red: 0.36, green: 0.42, blue: 0.96),
                    secondaryColor: AppTheme.accentSky,
                    isScanning: false
                ) {
                    if state.selectedJunkSize > 0 {
                        showConfirmClean = true
                    } else {
                        Task { await state.runSmartScan() }
                    }
                }

                Button {
                    state.selectedSection = .systemJunk
                } label: {
                    Text("Review Details")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(AppTheme.accentSky)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .tahoeGlassPill(tint: AppTheme.accentSky.opacity(0.18))
                }
                .buttonStyle(.plain)
            }
            .padding(.bottom, 34)
        }
    }

    private func resultCard(
        title: String,
        metric: String,
        subtitle: String,
        actionLabel: String,
        icon: String,
        accent: Color,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(accent)
                    Text(title)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.72))
                    Spacer()
                }

                Text(metric)
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(subtitle)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.62))
                    .lineLimit(1)

                Spacer(minLength: 6)

                HStack {
                    Spacer()
                    Text(actionLabel)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(AppTheme.accentSky)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 124, alignment: .topLeading)
            .tahoeGlassSurface(cornerRadius: 18, interactive: true)
        }
        .buttonStyle(.plain)
    }
}
