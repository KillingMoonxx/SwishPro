import AppKit
import Combine
import SwiftUI

enum SwishWindowActions {
    @MainActor static var openMainWindow: (() -> Void)?
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private weak var appState: AppState?
    private var cancellables = Set<AnyCancellable>()
    /// Prevents the status-item click that dismissed the popover from immediately reopening it.
    private var suppressPopoverReopen = false

    func attach(appState: AppState) {
        self.appState = appState
        setupStatusItem()
        observeAppState(appState)
        updateStatusIcon(active: appState.isWallpaperActive)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        if let appState {
            setupStatusItem()
            observeAppState(appState)
            updateStatusIcon(active: appState.isWallpaperActive)
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    private func observeAppState(_ appState: AppState) {
        cancellables.removeAll()
        appState.$isWallpaperActive
            .receive(on: RunLoop.main)
            .sink { [weak self] active in
                self?.updateStatusIcon(active: active)
            }
            .store(in: &cancellables)
    }

    private func setupStatusItem() {
        if statusItem == nil {
            statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        }

        guard let button = statusItem?.button else { return }
        button.toolTip = "SwishPro"
        button.target = self
        button.action = #selector(togglePopover(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        updateStatusIcon(active: appState?.isWallpaperActive == true)
    }

    private func updateStatusIcon(active: Bool) {
        guard let button = statusItem?.button else { return }
        if let image = loadMenuBarImage(colored: active) {
            button.image = image
            button.title = ""
        } else {
            button.image = nil
            button.title = "SP"
        }
    }

    private func loadMenuBarImage(colored: Bool) -> NSImage? {
        let resourceName = colored ? "AppIcon" : "swishpro-menubar"
        let candidates: [URL?] = [
            Bundle.main.url(forResource: resourceName, withExtension: "png"),
            Bundle.main.url(forResource: "AppIcon", withExtension: "png"),
            Bundle.main.url(forResource: "swishpro-menubar", withExtension: "png"),
        ]

        for url in candidates.compactMap({ $0 }) {
            guard let source = NSImage(contentsOf: url) else { continue }
            let size = NSSize(width: 18, height: 18)
            let image = NSImage(size: size)
            image.lockFocus()
            NSGraphicsContext.current?.imageInterpolation = .high
            source.draw(
                in: NSRect(origin: .zero, size: size),
                from: .zero,
                operation: .sourceOver,
                fraction: 1.0
            )
            image.unlockFocus()
            image.isTemplate = !colored
            return image
        }
        return nil
    }

    @objc private func togglePopover(_ sender: Any?) {
        if suppressPopoverReopen {
            suppressPopoverReopen = false
            return
        }

        if let popover, popover.isShown {
            closePopover()
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let appState, let button = statusItem?.button else { return }

        // Ensure we never stack two popovers if a previous close was still animating.
        if let existing = popover {
            existing.delegate = nil
            existing.performClose(nil)
            popover = nil
        }

        let cpu = CPUMonitor.currentProcessUsagePercent()
        let root = StatusPopoverView(
            appState: appState,
            cpuPercent: cpu,
            onOpenInterface: { [weak self] in
                self?.closePopover()
                self?.showMainWindow()
            },
            onStop: { [weak self] in
                self?.appState?.stopWallpaper()
                self?.closePopover()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                    self?.suppressPopoverReopen = false
                    self?.showPopover()
                }
            },
            onQuit: { [weak self] in
                self?.closePopover()
                NSApp.terminate(nil)
            }
        )

        let hosting = NSHostingController(rootView: root)
        let popover = NSPopover()
        popover.contentSize = NSSize(width: 240, height: 210)
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        popover.contentViewController = hosting
        self.popover = popover
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    private func closePopover() {
        guard let popover else { return }
        popover.performClose(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        popover?.delegate = nil
        popover = nil
        // Same status-item click that dismissed a transient popover also fires the button
        // action; suppress that reopen so the panel stays closed.
        suppressPopoverReopen = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.suppressPopoverReopen = false
        }
    }

    func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)

        let uiWindows = NSApp.windows.filter { Self.isMainUIWindow($0) }
        let visibleUIWindows = uiWindows.filter { $0.isVisible || $0.isMiniaturized }

        if visibleUIWindows.isEmpty {
            SwishWindowActions.openMainWindow?()
        }

        let bringForward = {
            for window in NSApp.windows where Self.isMainUIWindow(window) {
                if window.isMiniaturized {
                    window.deminiaturize(nil)
                }
                window.makeKeyAndOrderFront(nil)
            }
        }

        bringForward()
        // openWindow may create the scene asynchronously after the wallpaper windows
        // already made NSApp.windows non-empty — retry once on the next run loop turn.
        if visibleUIWindows.isEmpty {
            DispatchQueue.main.async {
                bringForward()
            }
        }
    }

    private static func isMainUIWindow(_ window: NSWindow) -> Bool {
        if window.identifier?.rawValue == WallpaperEngine.windowIdentifier {
            return false
        }
        // Desktop-level wallpaper surfaces must never count as the app UI.
        let desktopLevel = Int(CGWindowLevelForKey(.desktopWindow))
        if window.level.rawValue <= desktopLevel {
            return false
        }
        return window.canBecomeKey || window.canBecomeMain
    }
}
