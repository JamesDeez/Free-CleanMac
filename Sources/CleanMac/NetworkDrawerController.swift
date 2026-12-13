import SwiftUI
import AppKit
import QuartzCore

/// Manages the macOS menu bar icon (`NSStatusItem`) and the main Tahoe Liquid Glass popover `NSPanel`
/// with a silky, fully custom horizontal fade-and-slide-in-from-the-right animation on every open.
@MainActor
final class MenuBarPanelController: NSObject {
    private var statusItem: NSStatusItem?
    private var panel: NSPanel?
    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var isVisible = false

    let drawerController = NetworkDrawerWindowController()
    private var state: AppState?
    private var onOpenMainWindow: (() -> Void)?

    private let panelWidth: CGFloat = 392
    private let panelHeight: CGFloat = 422

    func setup(state: AppState, onOpenMainWindow: @escaping () -> Void) {
        self.state = state
        self.onOpenMainWindow = onOpenMainWindow

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            let img = NSImage(systemSymbolName: "sparkles", accessibilityDescription: "CleanMac")?
                .withSymbolConfiguration(config)
            img?.isTemplate = true
            button.image = img
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        self.statusItem = item
    }

    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        if isVisible {
            hide(animated: true)
        } else {
            show(from: sender)
        }
    }

    func show(from statusButton: NSStatusBarButton) {
        guard let state, let onOpenMainWindow else { return }

        let targetFrame = computeTargetFrame(from: statusButton)

        if panel == nil {
            let newPanel = KeyableGlassPanel(
                contentRect: targetFrame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            newPanel.isOpaque = false
            newPanel.backgroundColor = .clear
            newPanel.hasShadow = true
            newPanel.level = .statusBar
            newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            newPanel.appearance = NSAppearance(named: .darkAqua)
            newPanel.hidesOnDeactivate = false

            let rootView = MenuBarPopoverView(
                state: state,
                drawerController: drawerController,
                onRequestWindow: { [weak self] in self?.panel },
                onOpenMainWindow: { [weak self] in
                    self?.hide(animated: true)
                    onOpenMainWindow()
                }
            )
            let hosting = NSHostingView(rootView: rootView)
            hosting.frame = NSRect(origin: .zero, size: targetFrame.size)
            hosting.autoresizingMask = [.width, .height]
            newPanel.contentView = hosting
            self.panel = newPanel
        }

        guard let panel else { return }
        isVisible = true
        statusButton.highlight(true)

        // Slide & fade the ENTIRE glass box smoothly in from the right
        var startFrame = targetFrame
        startFrame.origin.x = targetFrame.origin.x + 48
        panel.setFrame(startFrame, display: false)
        panel.alphaValue = 0.0
        panel.orderFrontRegardless()
        panel.makeKey()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.46
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.24, 1.0)
            panel.animator().setFrame(targetFrame, display: true)
            panel.animator().alphaValue = 1.0
        }

        installDismissMonitors()
    }

    func hide(animated: Bool = true) {
        guard isVisible, let panel else { return }
        isVisible = false
        statusItem?.button?.highlight(false)
        removeDismissMonitors()
        drawerController.hide(animated: animated)

        let currentFrame = panel.frame
        var exitFrame = currentFrame
        exitFrame.origin.x = currentFrame.origin.x + 28

        if animated {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.22
                ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().setFrame(exitFrame, display: true)
                panel.animator().alphaValue = 0.0
            }, completionHandler: { [weak self] in
                Task { @MainActor in
                    guard let self, !self.isVisible else { return }
                    self.panel?.orderOut(nil)
                }
            })
        } else {
            panel.orderOut(nil)
            panel.alphaValue = 0.0
        }
    }

    private func computeTargetFrame(from button: NSStatusBarButton) -> NSRect {
        let screen = button.window?.screen ?? NSScreen.main
        let visibleFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        // Pin cleanly to the top-right edge of the screen (like CleanMyMac X & Control Center)
        let x = visibleFrame.maxX - panelWidth - 10
        let y = visibleFrame.maxY - panelHeight - 8
        return NSRect(x: x, y: y, width: panelWidth, height: panelHeight)
    }

    private func installDismissMonitors() {
        removeDismissMonitors()

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                self?.hide(animated: true)
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { [weak self] event in
            guard let self, self.isVisible else { return event }
            if event.type == .keyDown && event.keyCode == 53 { // Escape key
                self.hide(animated: true)
                return nil
            }
            if event.type == .leftMouseDown {
                let win = event.window
                let statusWin = self.statusItem?.button?.window
                // Keep open when clicking inside main popover, Network drawer, status item, or popup menu
                if win === self.panel
                    || win === self.drawerController.panelWindow
                    || win === statusWin
                    || win?.level == .popUpMenu {
                    return event
                }
                self.hide(animated: true)
            }
            return event
        }
    }

    private func removeDismissMonitors() {
        if let globalClickMonitor {
            NSEvent.removeMonitor(globalClickMonitor)
            self.globalClickMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
    }
}

/// Borderless panel subclass that allows key focus for crisp button/menu interactions without activating the whole app.
private final class KeyableGlassPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

// MARK: - Anchored Side Drawer (Network Speed Test & Battery Energy)

enum SideDrawerKind: Equatable {
    case network
    case battery
}

@MainActor
final class NetworkDrawerWindowController {
    private var panel: NSPanel?
    private weak var parentWindow: NSWindow?
    private var isShowing = false
    private var activeKind: SideDrawerKind?
    private var onDismissCallback: (() -> Void)?

    private let drawerWidth: CGFloat = 344
    private let drawerHeight: CGFloat = 422
    private let gap: CGFloat = 10

    var isVisible: Bool { isShowing }
    var currentKind: SideDrawerKind? { isShowing ? activeKind : nil }
    var panelWindow: NSWindow? { panel }

    func show(
        kind: SideDrawerKind = .network,
        attachedTo parent: NSWindow,
        state: AppState,
        onDismiss: @escaping () -> Void
    ) {
        self.parentWindow = parent
        self.onDismissCallback = onDismiss

        let targetFrame = computeFrame(relativeTo: parent)
        let contentView = makeDrawerView(kind: kind, state: state)

        if let existingPanel = panel {
            // Update SwiftUI content cleanly when switching between Network & Battery drawers
            let hosting = NSHostingView(rootView: contentView)
            hosting.frame = NSRect(origin: .zero, size: targetFrame.size)
            hosting.autoresizingMask = [.width, .height]
            existingPanel.contentView = hosting

            // If already visible and simply switching drawer kinds, swap cleanly in place
            if isShowing && activeKind != kind {
                activeKind = kind
                existingPanel.setFrame(targetFrame, display: true)
                return
            }
        } else {
            let newPanel = KeyableGlassPanel(
                contentRect: targetFrame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            newPanel.isOpaque = false
            newPanel.backgroundColor = .clear
            newPanel.hasShadow = true
            newPanel.level = parent.level
            newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            newPanel.appearance = NSAppearance(named: .darkAqua)
            newPanel.hidesOnDeactivate = false

            let hosting = NSHostingView(rootView: contentView)
            hosting.frame = NSRect(origin: .zero, size: targetFrame.size)
            hosting.autoresizingMask = [.width, .height]
            newPanel.contentView = hosting
            self.panel = newPanel
        }

        guard let panel else { return }
        activeKind = kind
        isShowing = true

        // Start tucked slightly behind the right popover & smoothly glide/fade out from the right
        var startFrame = targetFrame
        startFrame.origin.x = targetFrame.origin.x + 36
        panel.setFrame(startFrame, display: false)
        panel.alphaValue = 0.0
        panel.level = parent.level

        if panel.parent !== parent {
            parent.addChildWindow(panel, ordered: .below)
        }
        panel.orderFront(nil)

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.42
            ctx.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1.0, 0.24, 1.0)
            panel.animator().setFrame(targetFrame, display: true)
            panel.animator().alphaValue = 1.0
        }
    }

    private func makeDrawerView(kind: SideDrawerKind, state: AppState) -> AnyView {
        switch kind {
        case .network:
            return AnyView(
                NetworkDetailDrawerView(state: state) { [weak self] in
                    self?.hide(animated: true)
                }
            )
        case .battery:
            return AnyView(
                BatteryEnergyDrawerView(state: state) { [weak self] in
                    self?.hide(animated: true)
                }
            )
        }
    }

    func hide(animated: Bool = true) {
        guard let panel, isShowing else { return }
        isShowing = false
        activeKind = nil
        onDismissCallback?()

        let currentFrame = panel.frame
        var exitFrame = currentFrame
        exitFrame.origin.x = currentFrame.origin.x + 26

        if animated {
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.20
                ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
                panel.animator().setFrame(exitFrame, display: true)
                panel.animator().alphaValue = 0.0
            }, completionHandler: { [weak self] in
                Task { @MainActor in
                    guard let self, !self.isShowing, let p = self.panel else { return }
                    if let parent = p.parent {
                        parent.removeChildWindow(p)
                    }
                    p.orderOut(nil)
                }
            })
        } else {
            if let parent = panel.parent {
                parent.removeChildWindow(panel)
            }
            panel.orderOut(nil)
            panel.alphaValue = 0.0
        }
    }

    private func computeFrame(relativeTo parent: NSWindow) -> NSRect {
        let pf = parent.frame
        let screenFrame = parent.screen?.visibleFrame ?? NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)

        var x = pf.minX - drawerWidth - gap
        if x < screenFrame.minX + 8 {
            x = pf.maxX + gap
        }
        let y = pf.maxY - drawerHeight
        return NSRect(x: x, y: y, width: drawerWidth, height: drawerHeight)
    }
}
