import SwiftUI
import CleanMacCore

struct SystemJunkView: View {
    @Bindable var state: AppState
    @State private var showCleanConfirmation = false

    private var activeGroup: JunkCategoryGroup? {
        if let selected = state.selectedJunkCategory,
           let group = state.junkGroups.first(where: { $0.kind == selected }) {
            return group
        }
        return state.junkGroups.first
    }

    var body: some View {
        Group {
            if state.junkGroups.isEmpty {
                ModuleHeroStage(
                    title: "System Junk",
                    subtitle: "Reclaim disk space by removing unneeded caches, build intermediates, logs, and Trash clutter.",
                    emblemIcon: "wand.and.stars",
                    accentColor: AtmosphericPalette.sunsetTangerine.primaryColor,
                    secondaryColor: AtmosphericPalette.solarMarigold.primaryColor,
                    features: [
                        HeroFeatureRow(icon: "archivebox.fill", title: "User & Browser Caches"),
                        HeroFeatureRow(icon: "hammer.fill", title: "Xcode, Homebrew & Dev Caches"),
                        HeroFeatureRow(icon: "trash.fill", title: "Logs, Crash Reports & Trash")
                    ],
                    buttonTitle: "Scan",
                    isScanning: state.isScanningJunk,
                    statusText: state.junkScanStatus,
                    onPrimaryAction: {
                        Task { await state.scanSystemJunk() }
                    }
                )
            } else {
                VStack(spacing: 0) {
                    header

                    HStack(spacing: 12) {
                        categoryList
                            .frame(width: 248)
                        itemList
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)

                    footerBar
                        .padding(.horizontal, 20)
                        .padding(.bottom, 14)
                }
            }
        }
        .alert("Confirm Cleanup", isPresented: $showCleanConfirmation) {
            Button("Cancel", role: .cancel) {}
            Button(
                state.deletionMode == .moveToTrash ? "Move to Trash" : "Delete Permanently",
                role: .destructive
            ) {
                Task { await state.cleanSelectedJunk() }
            }
        } message: {
            let hasTrashSelected = state.junkGroups
                .first(where: { $0.kind == .trash })?
                .selectedCount ?? 0 > 0
            if state.deletionMode == .permanentDelete {
                Text("Permanently delete \(state.selectedJunkCount) items (\(ByteFormatter.format(state.selectedJunkSize)))? This cannot be undone.")
            } else if hasTrashSelected {
                Text("Move \(state.selectedJunkCount) items (\(ByteFormatter.format(state.selectedJunkSize))) to Trash? Items already in Trash will be permanently emptied.")
            } else {
                Text("Move \(state.selectedJunkCount) items (\(ByteFormatter.format(state.selectedJunkSize))) safely to Trash? You can restore them anytime before emptying Trash.")
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("System Junk")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.96))
                Text("App caches, browser caches, logs, crash dumps & developer build caches.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.58))
            }
            Spacer()
            Button {
                Task { await state.scanSystemJunk() }
            } label: {
                Label("Scan", systemImage: "arrow.clockwise")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .tahoeGlassPill(tint: AppTheme.accentViolet.opacity(0.32))
            }
            .buttonStyle(.plain)
            .disabled(state.isScanningJunk)
        }
        .padding(.leading, 24)
        .padding(.trailing, 175)
        .padding(.top, 20)
        .padding(.bottom, 14)
    }

    private var categoryList: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 8) {
                ForEach(state.junkGroups) { group in
                    let isSelected = activeGroup?.kind == group.kind
                    Button {
                        state.selectedJunkCategory = group.kind
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: group.kind.iconName)
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(group.kind == .trash ? AppTheme.accentCoral : AppTheme.accentSky)
                                .frame(width: 22)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(group.kind.rawValue)
                                    .font(.system(size: 12.5, weight: .semibold))
                                    .foregroundStyle(.white.opacity(0.94))
                                    .lineLimit(1)
                                Text("\(group.selectedCount)/\(group.items.count) selected")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.white.opacity(0.52))
                            }

                            Spacer()

                            Text(ByteFormatter.format(group.totalSize))
                                .font(.system(size: 12, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.88))
                        }
                        .padding(11)
                        .tahoeGlassSurface(
                            cornerRadius: 14,
                            tint: isSelected ? AppTheme.accentViolet.opacity(0.28) : nil,
                            interactive: true
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
        }
    }

    private var itemList: some View {
        VStack(spacing: 0) {
            if let group = activeGroup {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(group.kind.rawValue)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.95))
                        Text(group.kind.subtitle)
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.56))
                    }
                    Spacer()
                    Button {
                        state.setAllJunkSelected(true, in: group.kind)
                    } label: {
                        Text("Select All")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(AppTheme.accentSky)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .tahoeGlassPill()
                    }
                    .buttonStyle(.plain)

                    Button {
                        state.setAllJunkSelected(false, in: group.kind)
                    } label: {
                        Text("None")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.75))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .tahoeGlassPill()
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                Rectangle()
                    .fill(Color.white.opacity(0.08))
                    .frame(height: 0.75)

                List {
                    ForEach(group.items) { item in
                        HStack(spacing: 12) {
                            Toggle("", isOn: Binding(
                                get: { item.isSelected },
                                set: { _ in state.toggleJunkItem(item.id, in: group.kind) }
                            ))
                            .labelsHidden()
                            .toggleStyle(.checkbox)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.name)
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.94))
                                Text(item.detail)
                                    .font(.system(size: 11))
                                    .foregroundStyle(.white.opacity(0.48))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }

                            Spacer()

                            Text(ByteFormatter.format(item.size))
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.86))

                            Button {
                                MacSystemHelper.revealInFinder(item.url)
                            } label: {
                                Image(systemName: "magnifyingglass.circle")
                                    .foregroundStyle(.white.opacity(0.55))
                            }
                            .buttonStyle(.plain)
                            .help("Reveal in Finder")
                        }
                        .padding(.vertical, 3)
                        .listRowBackground(Color.clear)
                        .listRowSeparatorTint(Color.white.opacity(0.07))
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .tahoeGlassSurface(cornerRadius: 16)
    }

    private var footerBar: some View {
        HStack(spacing: 14) {
            Picker("Mode:", selection: $state.deletionMode) {
                ForEach(DeletionMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .labelsHidden()
            .pickerStyle(.segmented)
            .frame(width: 310)

            Spacer()

            VStack(alignment: .trailing, spacing: 1) {
                Text("Selected: \(ByteFormatter.format(state.selectedJunkSize))")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.95))
                Text("\(state.selectedJunkCount) items")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.55))
            }

            Button {
                showCleanConfirmation = true
            } label: {
                Text(state.deletionMode == .moveToTrash ? "Move to Trash" : "Delete Permanently")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .tahoeGlassPill(
                        tint: (state.deletionMode == .moveToTrash ? AppTheme.accentEmerald : AppTheme.accentCoral).opacity(0.38)
                    )
            }
            .buttonStyle(.plain)
            .disabled(state.selectedJunkCount == 0 || state.isScanningJunk)
            .opacity(state.selectedJunkCount == 0 ? 0.45 : 1.0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .tahoeGlassSurface(cornerRadius: 16)
    }
}
