import SwiftUI
import AppKit
import CleanMacCore

@MainActor
final class CleanMacAppDelegate: NSObject, NSApplicationDelegate {
    let state = AppState()
    let menuBarController = MenuBarPanelController()
    var openMainWindowHandler: (() -> Void)?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)

        menuBarController.setup(state: state) { [weak self] in
            self?.bringMainWindowToFront()
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Stay alive in the menu bar when the main window is closed.
        false
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            bringMainWindowToFront()
        }
        return true
    }

    func bringMainWindowToFront() {
        NSApp.activate(ignoringOtherApps: true)
        if let existing = NSApp.windows.first(where: { $0.title == "CleanMac" && !($0 is NSPanel) }) {
            existing.makeKeyAndOrderFront(nil)
            return
        }
        openMainWindowHandler?()
    }
}

private struct MainWindowRegistrar: View {
    let appDelegate: CleanMacAppDelegate
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .onAppear {
                appDelegate.openMainWindowHandler = {
                    openWindow(id: "main")
                    NSApp.activate(ignoringOtherApps: true)
                }
            }
    }
}

@main
struct CleanMacApp: App {
    @NSApplicationDelegateAdaptor(CleanMacAppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("CleanMac", id: "main") {
            MainContentView(state: appDelegate.state)
                .frame(minWidth: 960, minHeight: 640)
                .background(WindowGlassConfigurator())
                .background(MainWindowRegistrar(appDelegate: appDelegate))
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1060, height: 680)
    }
}
