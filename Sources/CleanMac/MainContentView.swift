import SwiftUI
import CleanMacCore

struct MainContentView: View {
    @Bindable var state: AppState
    @Namespace private var sidebarNamespace
    @State private var navigationDirection: Int = 1 // +1 moving down sidebar, -1 moving up

    private var sectionTransition: AnyTransition {
        let dir = CGFloat(navigationDirection)
        return .asymmetric(
            insertion: .offset(y: dir * 56)
                .combined(with: .opacity)
                .combined(with: .scale(scale: 0.95)),
            removal: .offset(y: -dir * 46)
                .combined(with: .opacity)
                .combined(with: .scale(scale: 0.95))
        )
    }

    var body: some View {
        ZStack {
            // Luminous per-module macOS Tahoe Liquid Glass canvas
            TahoeCanvasBackdrop(
                material: .hudWindow,
                palette: state.selectedSection.palette,
                tintStrength: 1.0
            )

            HStack(spacing: 0) {
                cleanSidebar
                    .frame(width: 214)

                ZStack(alignment: .top) {
                    ZStack {
                        detailView
                            .id(state.selectedSection)
                            .environment(\.sectionNavigationDirection, navigationDirection)
                            .transition(sectionTransition)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                    .animation(.spring(response: 0.44, dampingFraction: 0.84), value: state.selectedSection)

                    // Minimal top-right glass utility strip (unobtrusive, CleanMyMac-style)
                    HStack(spacing: 8) {
                        Spacer()

                        if !state.hasFullDiskAccess {
                            Button {
                                MacSystemHelper.openFullDiskAccessSettings()
                            } label: {
                                Image(systemName: "lock.shield.fill")
                                    .font(.system(size: 12.5, weight: .medium))
                                    .foregroundStyle(AppTheme.accentAmber)
                                    .frame(width: 30, height: 30)
                                    .tahoeGlassCircle(tint: AppTheme.accentAmber.opacity(0.18))
                            }
                            .buttonStyle(.plain)
                            .help("Enable Full Disk Access in System Settings for deep Trash & cache access")
                        }

                        Menu {
                            ForEach(DeletionMode.allCases) { mode in
                                Button {
                                    state.deletionMode = mode
                                } label: {
                                    if state.deletionMode == mode {
                                        Label(mode.rawValue, systemImage: "checkmark")
                                    } else {
                                        Text(mode.rawValue)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: state.deletionMode == .moveToTrash ? "trash" : "flame.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(state.deletionMode == .moveToTrash ? AppTheme.accentSky : AppTheme.accentCoral)
                                Text(state.deletionMode == .moveToTrash ? "Safe Trash" : "Permanent")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(.white.opacity(0.9))
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .tahoeGlassPill()
                        }
                        .buttonStyle(.plain)
                        .menuIndicator(.hidden)
                        .help("Choose how cleaned files are deleted")
                    }
                    .padding(.top, 16)
                    .padding(.trailing, 20)
                    .zIndex(5)

                    if let message = state.bannerMessage {
                        floatingBanner(message: message, isError: state.bannerIsError)
                            .padding(.top, 16)
                            .transition(.move(edge: .top).combined(with: .opacity))
                            .zIndex(10)
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
        .animation(.spring(response: 0.32, dampingFraction: 0.84), value: state.bannerMessage)
    }

    // MARK: - Ultra-Clean Seamless Tahoe Translucent Sidebar

    private var cleanSidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer().frame(height: 54) // Generous breathing room beneath macOS traffic lights

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(SidebarSection.allCases) { section in
                        SidebarRowButton(
                            section: section,
                            isSelected: state.selectedSection == section,
                            namespace: sidebarNamespace,
                            badgeView: AnyView(badge(for: section))
                        ) {
                            let all = SidebarSection.allCases
                            let oldIdx = all.firstIndex(of: state.selectedSection) ?? 0
                            let newIdx = all.firstIndex(of: section) ?? 0
                            navigationDirection = newIdx >= oldIdx ? 1 : -1

                            withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                                state.selectedSection = section
                            }
                        }
                    }
                }
                .padding(.horizontal, 14)
            }

            Spacer(minLength: 10)

            // Whisper-quiet storage footnote
            HStack(spacing: 6) {
                Image(systemName: "internaldrive")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.white.opacity(0.48))
                Text("\(ByteFormatter.format(state.metrics.diskAvailableBytes)) free")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 18)
        }
        .background(Color.black.opacity(0.14))
        .overlay(alignment: .trailing) {
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(width: 0.75)
        }
    }

    @ViewBuilder
    private func badge(for section: SidebarSection) -> some View {
        switch section {
        case .systemJunk where state.totalJunkSize > 0:
            Text(ByteFormatter.format(state.totalJunkSize))
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .padding(.horizontal, 7)
                .padding(.vertical, 2)
                .background(Capsule().fill(Color.white.opacity(0.16)))
        case .protection where !state.threatFindings.isEmpty || !state.honeypotAlerts.isEmpty:
            Text("\(state.threatFindings.count + state.honeypotAlerts.count)")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(AppTheme.accentCoral))
        case .optimization where state.orphanedAgentsCount > 0:
            Text("\(state.orphanedAgentsCount)")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.black)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Capsule().fill(AppTheme.accentAmber))
        default:
            EmptyView()
        }
    }

    // MARK: - Detail Routing

    @ViewBuilder
    private var detailView: some View {
        switch state.selectedSection {
        case .smartScan:
            SmartScanView(state: state)
        case .systemJunk:
            SystemJunkView(state: state)
        case .protection:
            ProtectionView(state: state)
        case .spaceLens:
            SpaceLensView(state: state)
        case .largeFiles:
            LargeFilesView(state: state)
        case .uninstaller:
            UninstallerView(state: state)
        case .optimization:
            OptimizationView(state: state)
        case .maintenance:
            MaintenanceView(state: state)
        case .systemHealth:
            SystemHealthView(state: state)
        }
    }

    // MARK: - Floating Liquid Glass Toast Banner

    private func floatingBanner(message: String, isError: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isError ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? AppTheme.accentAmber : AppTheme.accentEmerald)
            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.96))
            Button {
                state.bannerMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white.opacity(0.65))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .tahoeGlassPill(tint: (isError ? AppTheme.accentAmber : AppTheme.accentEmerald).opacity(0.28), interactive: false)
        .shadow(color: .black.opacity(0.28), radius: 14, y: 6)
    }
}

private struct SidebarRowButton: View {
    let section: SidebarSection
    let isSelected: Bool
    let namespace: Namespace.ID
    let badgeView: AnyView
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                ZStack {
                    if isSelected {
                        Circle()
                            .fill(Color.white.opacity(0.20))
                            .frame(width: 24, height: 24)
                    }
                    Image(systemName: section.iconName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(isSelected ? .white : .white.opacity(0.76))
                }
                .frame(width: 24, height: 24)

                Text(section.rawValue)
                    .font(.system(size: 13.5, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected || isHovered ? .white : .white.opacity(0.76))

                Spacer(minLength: 4)

                badgeView
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                if isSelected {
                    Capsule()
                        .fill(Color.white.opacity(0.16))
                        .overlay(Capsule().strokeBorder(AppTheme.specularRim, lineWidth: 0.7))
                        .matchedGeometryEffect(id: "sidebarActivePill", in: namespace)
                } else if isHovered {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                } else {
                    Color.white.opacity(0.001)
                }
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}
