import AppKit
import SwiftUI

@MainActor
final class WallpaperEngine {
    private var windowsByScreenID: [String: NSWindow] = [:]

    func applyToAllScreens(wallpaper: WallpaperItem, ecoModeEnabled: Bool) {
        stop()

        for screen in NSScreen.screens {
            let window = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )

            window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
            let desktopLevel = Int(CGWindowLevelForKey(.desktopWindow))
            window.level = NSWindow.Level(rawValue: desktopLevel)
            window.isOpaque = true
            window.backgroundColor = .black
            window.ignoresMouseEvents = true
            window.hasShadow = false
            window.setFrame(screen.frame, display: true)

            window.contentView = NSHostingView(
                rootView: WallpaperRenderView(
                    wallpaper: wallpaper,
                    ecoModeEnabled: ecoModeEnabled
                )
            )
            window.orderBack(nil)

            let key = screen.localizedName + "-\(Int(screen.frame.origin.x))-\(Int(screen.frame.origin.y))"
            windowsByScreenID[key] = window
        }
    }

    func stop() {
        for window in windowsByScreenID.values {
            window.orderOut(nil)
            window.close()
        }
        windowsByScreenID.removeAll()
    }
}
