import SwiftUI

struct StatusPopoverView: View {
    @ObservedObject var appState: AppState
    let cpuPercent: Double
    let onOpenInterface: () -> Void
    let onStop: () -> Void
    let onQuit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                if let url = Bundle.main.url(forResource: "AppIcon", withExtension: "png"),
                   let image = NSImage(contentsOf: url) {
                    Image(nsImage: image)
                        .resizable()
                        .frame(width: 28, height: 28)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("SwishPro")
                        .font(.custom("Avenir", size: 14).weight(.semibold))
                        .foregroundStyle(Brand.ink)
                    Text(
                        appState.isWallpaperActive
                            ? appState.t("menu.status_running")
                            : appState.t("menu.status_idle")
                    )
                    .font(.custom("Avenir", size: 11))
                    .foregroundStyle(appState.isWallpaperActive ? Brand.accent : Brand.muted)
                }
                Spacer(minLength: 0)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(appState.t("menu.cpu_usage"))
                    .font(.custom("Avenir", size: 11))
                    .foregroundStyle(Brand.muted)
                Text(String(format: "%.1f%%", cpuPercent))
                    .font(.custom("Avenir", size: 22).weight(.semibold))
                    .foregroundStyle(Brand.ink)
                if let name = appState.activeWallpaper?.name, appState.isWallpaperActive {
                    Text(name)
                        .font(.custom("Avenir", size: 11))
                        .foregroundStyle(Brand.muted)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Brand.surface)
            )

            VStack(spacing: 6) {
                Button(action: onOpenInterface) {
                    labelRow(appState.t("menu.open_interface"))
                }
                .buttonStyle(.plain)

                Button(action: onStop) {
                    labelRow(appState.t("menu.stop_wallpaper"))
                }
                .buttonStyle(.plain)
                .disabled(!appState.isWallpaperActive)
                .opacity(appState.isWallpaperActive ? 1 : 0.45)

                Divider()

                Button(action: onQuit) {
                    labelRow(appState.t("menu.quit"))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .frame(width: 240)
    }

    private func labelRow(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.custom("Avenir", size: 13))
                .foregroundStyle(Brand.ink)
            Spacer()
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }
}
