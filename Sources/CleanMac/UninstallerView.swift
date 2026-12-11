import SwiftUI
import CleanMacCore

struct UninstallerView: View {
    @Bindable var state: AppState
    @State private var pendingAction: (app: InstalledApp, resetOnly: Bool)?

    var body: some View {
        Group {
            if state.installedApps.isEmpty {
                ModuleHeroStage(
                    title: "Applications",
                    subtitle: "Take control of your applications. Uninstall cleanly, reset app data, or remove hidden leftovers.",
                    emblemIcon: "square.stack.3d.up.fill",
                    accentColor: AtmosphericPalette.ceruleanSky.primaryColor,
                    secondaryColor: AtmosphericPalette.electricIndigo.primaryColor,
                    features: [
                        HeroFeatureRow(icon: "trash.slash.fill", title: "App Uninstaller"),
                        HeroFeatureRow(icon: "arrow.counterclockwise", title: "Reset App to Defaults"),
                        HeroFeatureRow(icon: "doc.on.doc.fill", title: "Deep Library Leftovers")
                    ],
                    buttonTitle: "Scan",
                    isScanning: state.isScanningApps,
                    statusText: state.appScanStatus,
                    onPrimaryAction: {
                        Task { await state.scanInstalledApps() }
                    }
                )
            } else {
                VStack(spacing: 0) {
                    header

                    HStack(spacing: 12) {
                        appListPane
                            .frame(width: 280)
                        appDetailPane
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 14)
                }
            }
        }
        .alert(
            pendingAction?.resetOnly == true ? "Reset Application?" : "Uninstall Application?",
            isPresented: Binding(
                get: { pendingAction != nil },
                set: { if !$0 { pendingAction = nil } }
            )
        ) {
            Button("Cancel", role: .cancel) { pendingAction = nil }
            Button(
                pendingAction?.resetOnly == true ? "Reset Data" : "Uninstall",
                role: .destructive
            ) {
                if let pending = pendingAction {
                    pendingAction = nil
                    Task { await state.removeApp(pending.app, resetOnly: pending.resetOnly) }
                }
            }
        } message: {
            if let pending = pendingAction {
                let verb = state.deletionMode == .moveToTrash ? "Move to Trash" : "Permanently delete"
                if pending.resetOnly {
                    Text("\(verb) selected preference, cache & support files for \(pending.app.name) while keeping the app itself?")
                } else {
                    Text("\(verb) \(pending.app.name) AND its \(pending.app.leftovers.filter(\.isSelected).count) selected leftover items (\(ByteFormatter.format(pending.app.totalSize)))?")
                }
            }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("App Uninstaller")
                    .font(.system(size: 24, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.96))
                Text("Remove apps with leftovers, or Reset an app back to its fresh default state.")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.58))
            }
            Spacer()

            TextField("Search apps…", text: $state.appSearchQuery)
                .textFieldStyle(.roundedBorder)
                .frame(width: 176)

            Button {
                Task { await state.scanInstalledApps() }
            } label: {
                Label("Scan", systemImage: "arrow.clockwise")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .tahoeGlassPill(tint: AppTheme.accentCoral.opacity(0.32))
            }
            .buttonStyle(.plain)
            .disabled(state.isScanningApps)
        }
        .padding(.leading, 24)
        .padding(.trailing, 175)
        .padding(.top, 20)
        .padding(.bottom, 14)
    }

    private var appListPane: some View {
        ScrollView(showsIndicators: false) {
            LazyVStack(spacing: 7) {
                ForEach(state.filteredInstalledApps) { app in
                    let isSelected = state.selectedApp?.id == app.id
                    Button {
                        state.selectedAppID = app.id
                    } label: {
                        HStack(spacing: 10) {
                            Image(nsImage: MacSystemHelper.appIcon(for: app.url))
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .frame(width: 30, height: 30)

                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(app.name)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(.white.opacity(0.95))
                                        .lineLimit(1)
                                    if app.isRunning {
                                        Circle()
                                            .fill(AppTheme.accentEmerald)
                                            .frame(width: 6, height: 6)
                                    }
                                }
                                Text("\(app.leftovers.count) leftover(s) • v\(app.version)")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(.white.opacity(0.52))
                            }

                            Spacer()

                            Text(ByteFormatter.format(app.totalSize))
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.88))
                        }
                        .padding(10)
                        .tahoeGlassSurface(
                            cornerRadius: 14,
                            tint: isSelected ? AppTheme.accentCoral.opacity(0.26) : nil,
                            interactive: true
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
        }
    }

    @ViewBuilder
    private var appDetailPane: some View {
        if let app = state.selectedApp {
            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    Image(nsImage: MacSystemHelper.appIcon(for: app.url))
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: 52, height: 52)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 8) {
                            Text(app.name)
                                .font(.system(size: 19, weight: .semibold, design: .rounded))
                                .foregroundStyle(.white.opacity(0.96))
                            if app.isRunning {
                                Text("RUNNING")
                                    .font(.system(size: 9.5, weight: .bold))
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(AppTheme.accentEmerald))
                            }
                        }
                        Text(app.bundleIdentifier ?? "No Bundle Identifier")
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.58))
                        Text("Bundle: \(ByteFormatter.format(app.appSize))  •  Leftovers: \(ByteFormatter.format(app.leftoversSize))")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(AppTheme.accentSky)
                    }

                    Spacer()

                    VStack(alignment: .trailing, spacing: 6) {
                        Button {
                            MacSystemHelper.revealInFinder(app.url)
                        } label: {
                            Text("Reveal .app")
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(AppTheme.accentSky)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .tahoeGlassPill()
                        }
                        .buttonStyle(.plain)

                        if app.isRunning, let bid = app.bundleIdentifier {
                            Button {
                                _ = MacSystemHelper.quitRunningApp(bundleIdentifier: bid)
                                Task {
                                    try? await Task.sleep(for: .milliseconds(700))
                                    await state.scanInstalledApps()
                                }
                            } label: {
                                Text("Quit App")
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(AppTheme.accentAmber)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .tahoeGlassPill()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(18)

                Rectangle()
                    .fill(Color.white.opacity(0.08))
                    .frame(height: 0.75)

                if app.leftovers.isEmpty {
                    VStack(spacing: 8) {
                        Spacer()
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 30))
                            .foregroundStyle(AppTheme.accentEmerald)
                        Text("No leftover caches or support files detected in ~/Library.")
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.58))
                        Spacer()
                    }
                } else {
                    List {
                        ForEach(app.leftovers) { leftover in
                            HStack(spacing: 10) {
                                Toggle("", isOn: Binding(
                                    get: { leftover.isSelected },
                                    set: { _ in state.toggleAppLeftover(leftover.id, for: app.id) }
                                ))
                                .labelsHidden()
                                .toggleStyle(.checkbox)

                                VStack(alignment: .leading, spacing: 2) {
                                    HStack(spacing: 6) {
                                        Text(leftover.name)
                                            .font(.system(size: 12.5, weight: .medium))
                                            .foregroundStyle(.white.opacity(0.94))
                                        Text(leftover.kind.rawValue)
                                            .font(.system(size: 10, weight: .medium))
                                            .foregroundStyle(AppTheme.accentSky)
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 1.5)
                                            .background(Capsule().fill(AppTheme.accentSky.opacity(0.14)))
                                    }
                                    Text(leftover.url.path)
                                        .font(.system(size: 10))
                                        .foregroundStyle(.white.opacity(0.46))
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                }

                                Spacer()

                                Text(ByteFormatter.format(leftover.size))
                                    .font(.system(size: 12, weight: .medium, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.86))

                                Button {
                                    MacSystemHelper.revealInFinder(leftover.url)
                                } label: {
                                    Image(systemName: "magnifyingglass.circle")
                                        .foregroundStyle(.white.opacity(0.55))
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
                }

                Rectangle()
                    .fill(Color.white.opacity(0.08))
                    .frame(height: 0.75)

                HStack(spacing: 10) {
                    if app.isRunning {
                        Label("Quit app before uninstalling", systemImage: "exclamationmark.triangle.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(AppTheme.accentAmber)
                    }
                    Spacer()

                    Button {
                        pendingAction = (app, true)
                    } label: {
                        Text("Reset App")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.88))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 7)
                            .tahoeGlassPill()
                    }
                    .buttonStyle(.plain)
                    .disabled(app.leftovers.filter(\.isSelected).isEmpty)
                    .opacity(app.leftovers.filter(\.isSelected).isEmpty ? 0.45 : 1.0)

                    Button {
                        pendingAction = (app, false)
                    } label: {
                        Text("Uninstall")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 7)
                            .tahoeGlassPill(tint: AppTheme.accentCoral.opacity(0.42))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .tahoeGlassSurface(cornerRadius: 18)
        } else {
            VStack {
                Spacer()
                Text("Select an application to inspect its leftovers.")
                    .foregroundStyle(.white.opacity(0.55))
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .tahoeGlassSurface(cornerRadius: 18)
        }
    }
}
