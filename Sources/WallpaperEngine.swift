import AppKit
import SwiftUI

@MainActor
final class WallpaperEngine: NSObject {
    static let windowIdentifier = "SwishPro.Wallpaper"

    private var windowsByScreenID: [String: NSWindow] = [:]
    private var activeWallpaper: WallpaperItem?
    private var activeEcoMode = false
    private var isObservingScreens = false

    func applyToAllScreens(wallpaper: WallpaperItem, ecoModeEnabled: Bool) {
        stop()
        activeWallpaper = wallpaper
        activeEcoMode = ecoModeEnabled
        installScreenObserver()
        render(wallpaper: wallpaper, ecoModeEnabled: ecoModeEnabled)
    }

    func stop() {
        removeScreenObserver()
        activeWallpaper = nil
        activeEcoMode = false
        for window in windowsByScreenID.values {
            window.orderOut(nil)
            window.close()
        }
        windowsByScreenID.removeAll()
    }

    private func render(wallpaper: WallpaperItem, ecoModeEnabled: Bool) {
        for window in windowsByScreenID.values {
            window.orderOut(nil)
            window.close()
        }
        windowsByScreenID.removeAll()

        for screen in NSScreen.screens {
            let frame = screen.frame
            let window = NSWindow(
                contentRect: frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )

            window.identifier = NSUserInterfaceItemIdentifier(Self.windowIdentifier)
            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            let desktopLevel = Int(CGWindowLevelForKey(.desktopWindow))
            window.level = NSWindow.Level(rawValue: desktopLevel)
            window.isOpaque = true
            window.backgroundColor = .black
            window.ignoresMouseEvents = true
            window.hasShadow = false
            window.isReleasedWhenClosed = false
            window.setFrame(frame, display: true)

            let hosting = NSHostingView(
                rootView: WallpaperRenderView(
                    wallpaper: wallpaper,
                    ecoModeEnabled: ecoModeEnabled,
                    targetPixelSize: DisplayMetrics.pixelSize(for: screen)
                )
            )
            hosting.layer?.contentsScale = screen.backingScaleFactor
            window.contentView = hosting
            window.orderBack(nil)

            let key = screenKey(for: screen)
            windowsByScreenID[key] = window
        }
    }

    private func installScreenObserver() {
        guard !isObservingScreens else { return }
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersChanged(_:)),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        isObservingScreens = true
    }

    private func removeScreenObserver() {
        guard isObservingScreens else { return }
        NotificationCenter.default.removeObserver(
            self,
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        isObservingScreens = false
    }

    @objc private func screenParametersChanged(_ notification: Notification) {
        guard let wallpaper = activeWallpaper else { return }
        render(wallpaper: wallpaper, ecoModeEnabled: activeEcoMode)
    }

    private func screenKey(for screen: NSScreen) -> String {
        screen.localizedName + "-\(Int(screen.frame.origin.x))-\(Int(screen.frame.origin.y))"
    }
}

enum DisplayMetrics {
    /// Largest connected display size in physical pixels.
    static var maxPixelSize: CGSize {
        NSScreen.screens
            .map(pixelSize(for:))
            .max { ($0.width * $0.height) < ($1.width * $1.height) }
            ?? CGSize(width: 1920, height: 1080)
    }

    static func pixelSize(for screen: NSScreen) -> CGSize {
        let scale = screen.backingScaleFactor
        return CGSize(
            width: screen.frame.width * scale,
            height: screen.frame.height * scale
        )
    }

    static var resolutionSummary: String {
        let screens = NSScreen.screens
        guard !screens.isEmpty else { return "—" }
        return screens.map { screen in
            let pixels = pixelSize(for: screen)
            let w = Int(pixels.width.rounded())
            let h = Int(pixels.height.rounded())
            let scale = screen.backingScaleFactor
            let scaleLabel = scale == scale.rounded() ? "\(Int(scale))x" : String(format: "%.1fx", scale)
            return "\(w)×\(h) (\(scaleLabel))"
        }.joined(separator: " · ")
    }

    /// Chooses a Pixabay ladder step from the sharpest connected display.
    static var recommendedPixabayQuality: PixabayQuality {
        let maxDimension = max(maxPixelSize.width, maxPixelSize.height)
        if maxDimension >= 1800 { return .large }
        if maxDimension >= 1200 { return .medium }
        if maxDimension >= 900 { return .small }
        return .tiny
    }
}
