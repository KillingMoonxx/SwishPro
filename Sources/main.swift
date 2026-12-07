import AppKit
import SwiftUI

@main
struct SwishProApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var appState = AppState()

    init() {
        FontRegistrar.registerBundledFonts()
    }

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView()
                .environmentObject(appState)
                .frame(minWidth: 1080, minHeight: 680)
                .font(.custom("Avenir", size: 14))
                .tint(Brand.accent)
                .onAppear {
                    appDelegate.attach(appState: appState)
                }
        }
        .windowStyle(.titleBar)
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button(appState.t("menu.settings")) {
                    appState.selectedDestination = .settings
                    appDelegate.showMainWindow()
                }
                .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}
