import SwiftUI
import CleanMacCore

// MARK: - Space Lens View

struct SpaceLensView: View {
    @Bindable var state: AppState
    @State private var nodeToTrash: SpaceNode?

    private let bubblePalette: [Color] = [
        AppTheme.accentSky,
        AppTheme.accentViolet,
        AppTheme.accentMagenta,
        AppTheme.accentEmerald,
        AppTheme.accentAmber,
        AppTheme.accentCoral
    ]

    var body: some View {
        Group {
            if let current = state.currentSpaceNode, !state.isScanningSpace {
                VStack(spacing: 0) {
                    header
                    breadcrumbBar
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)

                    HStack(spacing: 12) {
                        bubbleMap(for: current)
                            .frame(minWidth: 320, maxWidth: .infinity)
                            .tahoeGlassSurface(cornerRadius: 18)

                        childrenTable(for: current)
                            .frame(width: 340)
                            .tahoeGlassSurface(cornerRadius: 18)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 14)
                }
            } else {
                ModuleHeroStage(
                    title: "Space Lens",
                    subtitle: "Build an instant visual map of your folders to spot what takes up the most space on your Mac.",
                    emblemIcon: "circle.hexagongrid.fill",
                    accentColor: AtmosphericPalette.mintLeaf.primaryColor,
                    secondaryColor: AtmosphericPalette.lagoonTeal.primaryColor,
                    features: [
                        HeroFeatureRow(icon: "circle.grid.2x2.fill", title: "Proportional Bubble Explorer"),
                        HeroFeatureRow(icon: "folder.fill", title: "Drill Into Any Directory"),
                        HeroFeatureRow(icon: "trash.fill", title: "Safe Move-to-Trash Removal")
                    ],
                    buttonTitle: "Scan",
                    secondaryButtonTitle: "Choose Any Folder…",
                    isScanning: state.isScanningSpace,
                    statusText: state.spaceScanStatus,
                    onPrimaryAction: {
                        Task { await state.scanSpaceLens(at: FileManager.default.homeDirectoryForCurrentUser) }
                    },
                    onSecondaryAction: {
                        if let picked = MacSystemHelper.pickFolder() {
                            Task { await state.scanSpaceLens(at: picked) }
                        }
                    }
                )
            }
        }
        .alert("Remove Item?", isPresented: Binding(
            get: { nodeToTrash != nil },
            set: { if !$0 { nodeToTrash = nil } }
        )) {
            Button("Cancel", role: .cancel) { nodeToTrash = nil }
            Button(state.deletionMode == .moveToTrash ? "Move to Trash" : "Delete Permanently", role: .destructive) {
                if let target = nodeToTrash {
                    nodeToTrash = nil
                    Task { await state.trashSpaceNode(target) }
                }
            }
        } message: {
            if let target = nodeToTrash {
                Text("\(state.deletionMode == .moveToTrash ? "Move" : "Permanently delete") '\(target.name)' (\(ByteFormatter.format(target.size)))?")
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("Space Lens")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.96))
                Text("Click any folder bubble to drill down and inspect what consumes disk space.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.58))
            }
            Spacer()

            Button {
                if let picked = MacSystemHelper.pickFolder(startingAt: state.currentSpaceNode?.url) {
                    Task { await state.scanSpaceLens(at: picked) }
                }
            } label: {
                Text("Folder…")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .tahoeGlassPill()
            }
            .buttonStyle(.plain)

            Button {
                Task {
                    await state.scanSpaceLens(
                        at: state.currentSpaceNode?.url ?? FileManager.default.homeDirectoryForCurrentUser
                    )
                }
            } label: {
                Label("Rescan", systemImage: "arrow.clockwise")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .tahoeGlassPill(tint: AppTheme.accentMagenta.opacity(0.32))
            }
            .buttonStyle(.plain)
            .disabled(state.isScanningSpace)
        }
        .padding(.leading, 24)
        .padding(.trailing, 175)
        .padding(.top, 20)
        .padding(.bottom, 14)
    }

    private var breadcrumbBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(Array(state.spaceNavigationStack.enumerated()), id: \.element.id) { idx, node in
                    if idx > 0 {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.38))
                    }
                    Button {
                        state.popSpaceLens(to: idx)
                    } label: {
                        HStack(spacing: 5) {
                            Image(systemName: idx == 0 ? "house.fill" : "folder.fill")
                                .font(.system(size: 10.5))
                            Text(node.name)
                                .font(.system(size: 12, weight: idx == state.spaceNavigationStack.count - 1 ? .semibold : .regular))
                        }
                        .foregroundStyle(idx == state.spaceNavigationStack.count - 1 ? AppTheme.accentSky : .white.opacity(0.76))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .tahoeGlassPill()
                    }
                    .buttonStyle(.plain)
                }

                Spacer()

                if let current = state.currentSpaceNode {
                    Text("Total: \(ByteFormatter.format(current.size))")
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.75))
                        .padding(.leading, 10)
                }
            }
        }
    }

    private func bubbleMap(for node: SpaceNode) -> some View {
        let topChildren = Array(node.children.prefix(12))
        let maxSize = max(1, topChildren.first?.size ?? 1)

        return ScrollView(showsIndicators: false) {
            if topChildren.isEmpty {
                Text("Empty or inaccessible folder")
                    .foregroundStyle(.white.opacity(0.55))
                    .padding(.top, 80)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 14)], spacing: 14) {
                    ForEach(Array(topChildren.enumerated()), id: \.element.id) { idx, child in
                        let ratio = sqrt(Double(max(1, child.size)) / Double(maxSize))
                        let diameter = max(76, min(136, 72 + CGFloat(ratio) * 64))
                        let color = bubblePalette[idx % bubblePalette.count]

                        Button {
                            if child.isDirectory {
                                Task { await state.drillIntoSpaceNode(child) }
                            } else {
                                MacSystemHelper.revealInFinder(child.url)
                            }
                        } label: {
                            VStack(spacing: 6) {
                                ZStack {
                                    Circle()
                                        .fill(
                                            RadialGradient(
                                                colors: [color.opacity(0.55), color.opacity(0.16)],
                                                center: .topLeading,
                                                startRadius: 6,
                                                endRadius: diameter * 0.72
                                            )
                                        )
                                        .frame(width: diameter, height: diameter)
                                        .tahoeGlassCircle(tint: color.opacity(0.24), interactive: true)

                                    VStack(spacing: 3) {
                                        Image(systemName: child.isDirectory ? "folder.fill" : "doc.fill")
                                            .font(.system(size: diameter > 106 ? 17 : 13))
                                            .foregroundStyle(.white.opacity(0.92))
                                        Text(ByteFormatter.format(child.size))
                                            .font(.system(size: diameter > 106 ? 12.5 : 11, weight: .semibold, design: .rounded))
                                            .foregroundStyle(.white)
                                    }
                                }
                                .frame(height: 140)

                                Text(child.name)
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.86))
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help(child.isDirectory ? "Open \(child.name)" : "Reveal \(child.name) in Finder")
                    }
                }
                .padding(18)
            }
        }
    }

    private func childrenTable(for node: SpaceNode) -> some View {
        let total = max(1, node.size)
        return List {
            ForEach(node.children) { child in
                let fraction = Double(child.size) / Double(total)
                HStack(spacing: 10) {
                    Image(systemName: child.isDirectory ? "folder.fill" : "doc.fill")
                        .foregroundStyle(child.isDirectory ? AppTheme.accentSky : .white.opacity(0.68))
                        .frame(width: 18)

                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(child.name)
                                .font(.system(size: 12.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.94))
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Text(ByteFormatter.format(child.size))
                                .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.86))
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.white.opacity(0.10))
                                Capsule()
                                    .fill(AppTheme.heroGradient)
                                    .frame(width: max(4, geo.size.width * CGFloat(fraction)))
                            }
                        }
                        .frame(height: 4)
                    }

                    if child.isDirectory {
                        Button {
                            Task { await state.drillIntoSpaceNode(child) }
                        } label: {
                            Image(systemName: "arrow.right.circle")
                                .foregroundStyle(AppTheme.accentSky)
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        MacSystemHelper.revealInFinder(child.url)
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    .buttonStyle(.plain)

                    Button {
                        nodeToTrash = child
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(AppTheme.accentCoral.opacity(0.85))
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
    }
}

// MARK: - Large & Old Files View

struct LargeFilesView: View {
    @Bindable var state: AppState
    @State private var showConfirmRemove = false

    private let thresholds = [10, 50, 100, 250, 500]
    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateStyle = .medium
        df.timeStyle = .none
        return df
    }()

    var body: some View {
        Group {
            if state.largeFiles.isEmpty {
                ModuleHeroStage(
                    title: "Large & Old Files",
                    subtitle: "Quickly locate oversized videos, disk images, archives, and forgotten files eating up storage.",
                    emblemIcon: "externaldrive.badge.timemachine",
                    accentColor: AtmosphericPalette.lagoonTeal.primaryColor,
                    secondaryColor: AtmosphericPalette.ceruleanSky.primaryColor,
                    features: [
                        HeroFeatureRow(icon: "film.fill", title: "Videos, Archives & .dmg Installers"),
                        HeroFeatureRow(icon: "slider.horizontal.3", title: "Filter by Size, Type & Age"),
                        HeroFeatureRow(icon: "trash.fill", title: "Recoverable Trash Cleanup")
                    ],
                    buttonTitle: "Scan",
                    secondaryButtonTitle: "Choose Folder…",
                    isScanning: state.isScanningLargeFiles,
                    statusText: state.largeFilesStatus,
                    onPrimaryAction: {
                        Task { await state.scanLargeFiles() }
                    },
                    onSecondaryAction: {
                        if let picked = MacSystemHelper.pickFolder(startingAt: state.largeFilesRootURL) {
                            state.largeFilesRootURL = picked
                            Task { await state.scanLargeFiles() }
                        }
                    }
                )
            } else {
                VStack(spacing: 0) {
                    header
                    filterBar
                        .padding(.horizontal, 20)
                        .padding(.bottom, 10)

                    List {
                        ForEach(state.filteredLargeFiles) { item in
                            HStack(spacing: 12) {
                                Toggle("", isOn: Binding(
                                    get: { item.isSelected },
                                    set: { _ in state.toggleLargeFile(item.id) }
                                ))
                                .labelsHidden()
                                .toggleStyle(.checkbox)

                                Image(systemName: item.fileType.iconName)
                                    .foregroundStyle(AppTheme.accentAmber)
                                    .frame(width: 22)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                        .font(.system(size: 13, weight: .medium))
                                        .foregroundStyle(.white.opacity(0.95))
                                    Text(item.url.deletingLastPathComponent().path)
                                        .font(.system(size: 11))
                                        .foregroundStyle(.white.opacity(0.48))
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }

                                Spacer()

                                VStack(alignment: .trailing, spacing: 2) {
                                    Text(ByteFormatter.format(item.size))
                                        .font(.system(size: 12.5, weight: .semibold, design: .monospaced))
                                        .foregroundStyle(.white.opacity(0.92))
                                    Text("Modified \(Self.dateFormatter.string(from: item.modifiedDate))")
                                        .font(.system(size: 10))
                                        .foregroundStyle(.white.opacity(0.52))
                                }

                                Button {
                                    MacSystemHelper.revealInFinder(item.url)
                                } label: {
                                    Image(systemName: "magnifyingglass.circle")
                                        .foregroundStyle(.white.opacity(0.58))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 3)
                            .listRowBackground(Color.clear)
                            .listRowSeparatorTint(Color.white.opacity(0.07))
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                    .tahoeGlassSurface(cornerRadius: 16)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 12)

                    footer
                        .padding(.horizontal, 20)
                        .padding(.bottom, 14)
                }
            }
        }
        .alert("Remove Selected Files?", isPresented: $showConfirmRemove) {
            Button("Cancel", role: .cancel) {}
            Button(state.deletionMode == .moveToTrash ? "Move to Trash" : "Delete Permanently", role: .destructive) {
                Task { await state.cleanSelectedLargeFiles() }
            }
        } message: {
            Text("\(state.deletionMode == .moveToTrash ? "Move" : "Permanently delete") selected large files totaling \(ByteFormatter.format(state.selectedLargeFilesSize))?")
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text("Large & Old Files")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.96))
                Text("Folder: \(state.largeFilesRootURL.path)")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.56))
            }
            Spacer()

            Button {
                if let picked = MacSystemHelper.pickFolder(startingAt: state.largeFilesRootURL) {
                    state.largeFilesRootURL = picked
                    Task { await state.scanLargeFiles() }
                }
            } label: {
                Text("Folder…")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .tahoeGlassPill()
            }
            .buttonStyle(.plain)

            Button {
                Task { await state.scanLargeFiles() }
            } label: {
                Label("Scan", systemImage: "arrow.clockwise")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .tahoeGlassPill(tint: AppTheme.accentAmber.opacity(0.32))
            }
            .buttonStyle(.plain)
            .disabled(state.isScanningLargeFiles)
        }
        .padding(.leading, 24)
        .padding(.trailing, 175)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    private var filterBar: some View {
        HStack(spacing: 12) {
            Picker("Min Size", selection: $state.largeFilesThresholdMB) {
                ForEach(thresholds, id: \.self) { mb in
                    Text(">= \(mb) MB").tag(mb)
                }
            }
            .frame(width: 140)

            Picker("Type", selection: $state.largeFilesTypeFilter) {
                ForEach(LargeFileType.allCases) { type in
                    Text(type.rawValue).tag(type)
                }
            }
            .frame(width: 190)

            Picker("Age", selection: $state.largeFilesAgeFilter) {
                ForEach(FileAgeFilter.allCases) { age in
                    Text(age.rawValue).tag(age)
                }
            }
            .frame(width: 160)

            Spacer()

            Text("\(state.filteredLargeFiles.count) files")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.6))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .tahoeGlassSurface(cornerRadius: 14)
    }

    private var footer: some View {
        HStack {
            Text("Files moved to Trash can always be restored from Finder.")
                .font(.system(size: 11.5))
                .foregroundStyle(.white.opacity(0.54))
            Spacer()
            Text("Selected: \(ByteFormatter.format(state.selectedLargeFilesSize))")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white.opacity(0.95))
            Button {
                showConfirmRemove = true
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
            .disabled(state.selectedLargeFilesSize == 0)
            .opacity(state.selectedLargeFilesSize == 0 ? 0.45 : 1.0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .tahoeGlassSurface(cornerRadius: 16)
    }
}
