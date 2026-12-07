import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 220, ideal: 248, max: 300)
        } detail: {
            switch appState.selectedDestination {
            case .library:
                LibraryDetailView()
            case .discover:
                DiscoverView()
            case .settings:
                SettingsDetailView()
            }
        }
        .id(appState.preferredLanguage)
        .toolbar {
            ToolbarItemGroup(placement: .automatic) {
                if appState.isWallpaperActive {
                    Text(appState.activeWallpaper?.name ?? appState.t("settings.status_active"))
                        .font(.custom("Avenir", size: 12).weight(.medium))
                        .foregroundStyle(Brand.accent)
                        .lineLimit(1)
                }

                Button(appState.t("toolbar.stop")) {
                    appState.stopWallpaper()
                }
                .disabled(!appState.isWallpaperActive)

                Button(appState.t("toolbar.settings")) {
                    appState.selectedDestination = .settings
                }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if let message = appState.statusMessage {
                Text(message)
                    .font(.custom("Avenir", size: 12))
                    .foregroundStyle(Brand.muted)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .padding(.trailing, 16)
                    .padding(.bottom, 12)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: appState.statusMessage)
        .onAppear {
            SwishWindowActions.openMainWindow = {
                openWindow(id: "main")
            }
        }
    }
}

struct SidebarView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        List(selection: $appState.selectedDestination) {
            Section {
                ForEach(SidebarDestination.allCases) { destination in
                    Text(destination.title(language: appState.preferredLanguage))
                        .font(.custom("Avenir", size: 14))
                        .tag(destination)
                }
            }

            if appState.selectedDestination == .library {
                Section(appState.t("sidebar.import")) {
                    Button(appState.t("sidebar.import_video"), action: importVideoWithOpenPanel)
                    Button(appState.t("sidebar.import_shader"), action: importShaderWithOpenPanel)
                }

                Section(appState.t("sidebar.library")) {
                    ForEach(appState.filteredWallpapers) { wallpaper in
                        Button {
                            appState.selectedWallpaperID = wallpaper.id
                        } label: {
                            HStack(spacing: 8) {
                                Text(wallpaper.name)
                                    .font(.custom("Avenir", size: 13))
                                    .foregroundStyle(Brand.ink)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                                if appState.activeWallpaperID == wallpaper.id {
                                    Text(appState.t("sidebar.active"))
                                        .font(.custom("Avenir", size: 11).weight(.medium))
                                        .foregroundStyle(Brand.accent)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(
                            appState.selectedWallpaperID == wallpaper.id
                            ? Brand.accent.opacity(0.08)
                            : Color.clear
                        )
                        .contextMenu {
                            Button(appState.t("sidebar.apply")) {
                                appState.selectedWallpaperID = wallpaper.id
                                appState.applySelectedWallpaper()
                            }
                            Button(appState.t("sidebar.delete"), role: .destructive) {
                                appState.deleteWallpaper(wallpaper)
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Divider()
                Text(appState.isWallpaperActive ? appState.t("sidebar.running") : appState.t("sidebar.idle"))
                    .font(.custom("Avenir", size: 11).weight(.medium))
                    .foregroundStyle(appState.isWallpaperActive ? Brand.accent : Brand.muted)
                Text(appState.activeScreensDescription)
                    .font(.custom("Avenir", size: 11))
                    .foregroundStyle(Brand.muted)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.bottom, 12)
            .padding(.top, 8)
            .background(.bar)
        }
    }

    private func importVideoWithOpenPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.mpeg4Movie, .quickTimeMovie, .movie]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.title = appState.t("panel.choose_videos")
        if panel.runModal() == .OK {
            appState.importVideo(urls: panel.urls)
        }
    }

    private func importShaderWithOpenPanel() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.html, .sourceCode]
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.title = appState.t("panel.choose_shaders")
        if panel.runModal() == .OK {
            appState.importShader(urls: panel.urls)
        }
    }
}

struct LibraryDetailView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                TextField(appState.t("library.search"), text: $appState.librarySearch)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 240)

                Picker("Type", selection: $appState.libraryFilter) {
                    Text(appState.t("library.filter_all")).tag(Optional<WallpaperKind>.none)
                    Text(appState.t("library.filter_video")).tag(Optional.some(WallpaperKind.video))
                    Text(appState.t("library.filter_shader")).tag(Optional.some(WallpaperKind.webShader))
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(maxWidth: 260)

                Spacer()
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)

            Rectangle()
                .fill(Brand.rule)
                .frame(height: 1)

            if let wallpaper = appState.selectedWallpaper {
                WallpaperDetailView(wallpaper: wallpaper)
            } else {
                EmptyLibraryView()
            }
        }
    }
}

struct EmptyLibraryView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(appState.t("library.empty_title"))
                .font(.custom("Avenir", size: 20).weight(.semibold))
                .foregroundStyle(Brand.ink)
            Text(appState.t("library.empty_body"))
                .font(.custom("Avenir", size: 13))
                .foregroundStyle(Brand.muted)
                .frame(maxWidth: 360, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(28)
    }
}

struct WallpaperDetailView: View {
    @EnvironmentObject private var appState: AppState
    let wallpaper: WallpaperItem

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(wallpaper.name)
                        .font(.custom("Avenir", size: 26).weight(.semibold))
                        .foregroundStyle(Brand.ink)
                    Text(metaLine)
                        .font(.custom("Avenir", size: 13))
                        .foregroundStyle(Brand.muted)
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Brand.previewWell)
                    WallpaperRenderView(
                        wallpaper: wallpaper,
                        ecoModeEnabled: appState.ecoModeEnabled
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Brand.rule, lineWidth: 1)
                )
                .frame(minHeight: 340)
                .frame(maxWidth: .infinity)

                HStack(spacing: 8) {
                    Button(appState.t("library.apply_all")) {
                        appState.applySelectedWallpaper()
                    }
                    .buttonStyle(.borderedProminent)

                    Button(appState.t("library.stop")) {
                        appState.stopWallpaper()
                    }
                    .buttonStyle(.bordered)
                    .disabled(!appState.isWallpaperActive)

                    if wallpaper.kind == .video {
                        Button {
                            Task { await appState.fitSelectedVideoToDisplay() }
                        } label: {
                            if appState.isFittingToDisplay {
                                HStack(spacing: 6) {
                                    ProgressView()
                                        .controlSize(.small)
                                    Text("\(Int(appState.fitToDisplayProgress * 100))%")
                                }
                            } else {
                                Text(appState.t("library.fit_display"))
                            }
                        }
                        .buttonStyle(.bordered)
                        .disabled(!appState.canFitSelectedVideoToDisplay)
                        .help(appState.t("library.fit_display_help"))
                    }

                    Spacer()

                    if wallpaper.isImported {
                        Button(appState.t("library.delete"), role: .destructive) {
                            appState.deleteWallpaper(wallpaper)
                        }
                        .buttonStyle(.bordered)
                    }
                }

                if appState.isFittingToDisplay {
                    ProgressView(value: appState.fitToDisplayProgress)
                        .progressViewStyle(.linear)
                    Text(appState.t("library.fit_display_working", appState.displayResolutionDescription))
                        .font(.custom("Avenir", size: 12))
                        .foregroundStyle(Brand.muted)
                }

                VStack(alignment: .leading, spacing: 8) {
                    detailRow(appState.t("library.monitors"), appState.activeScreensDescription)
                    detailRow(
                        appState.t("library.performance"),
                        appState.ecoModeEnabled
                            ? appState.t("library.performance_eco")
                            : appState.t("library.performance_quality")
                    )
                    detailRow(
                        appState.t("library.origin"),
                        wallpaper.isImported
                            ? appState.t("library.origin_imported")
                            : appState.t("library.origin_builtin")
                    )
                    if let url = wallpaper.sourceURL {
                        detailRow(appState.t("library.file"), url.lastPathComponent)
                    }
                }
                .padding(.top, 4)
            }
            .padding(20)
        }
    }

    private var metaLine: String {
        let kind = wallpaper.kind == .video
            ? appState.t("library.kind_video")
            : appState.t("library.kind_shader")
        if appState.activeWallpaperID == wallpaper.id {
            return appState.t("library.running_suffix", kind)
        }
        return kind
    }

    private func detailRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.custom("Avenir", size: 12))
                .foregroundStyle(Brand.muted)
                .frame(width: 110, alignment: .leading)
            Text(value)
                .font(.custom("Avenir", size: 13))
                .foregroundStyle(Brand.ink)
            Spacer(minLength: 0)
        }
    }
}

struct DiscoverView: View {
    @EnvironmentObject private var appState: AppState
    @State private var localQuery = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                Text(appState.t("discover.title"))
                    .font(.custom("Avenir", size: 26).weight(.semibold))
                    .foregroundStyle(Brand.ink)
                Text(appState.t("discover.subtitle"))
                    .font(.custom("Avenir", size: 13))
                    .foregroundStyle(Brand.muted)

                if appState.pixabayApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(appState.t("discover.need_key"))
                            .font(.custom("Avenir", size: 13))
                            .foregroundStyle(Brand.muted)
                        Button(appState.t("discover.open_settings")) {
                            appState.selectedDestination = .settings
                        }
                        .buttonStyle(.link)
                    }
                    .padding(.top, 2)
                }

                HStack(spacing: 8) {
                    TextField(appState.t("discover.search_placeholder"), text: $localQuery)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { runSearch() }

                    Picker(appState.t("discover.quality"), selection: Binding(
                        get: { appState.pixabayQuality },
                        set: { appState.updatePixabayQuality($0) }
                    )) {
                        ForEach(PixabayQuality.allCases) { quality in
                            Text(quality.title(language: appState.preferredLanguage)).tag(quality)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 140)

                    Button(appState.t("discover.search")) { runSearch() }
                        .buttonStyle(.borderedProminent)
                        .disabled(appState.pixabayLoading)
                }
                .padding(.top, 4)

                if let error = appState.pixabayErrorMessage {
                    Text(error)
                        .font(.custom("Avenir", size: 12))
                        .foregroundStyle(.red)
                }
            }
            .padding(20)

            Rectangle()
                .fill(Brand.rule)
                .frame(height: 1)

            Group {
                if appState.pixabayLoading && appState.pixabayResults.isEmpty {
                    ProgressView()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if appState.pixabayResults.isEmpty {
                    Text(appState.t("discover.no_results"))
                        .font(.custom("Avenir", size: 14))
                        .foregroundStyle(Brand.muted)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(20)
                } else {
                    List(appState.pixabayResults) { hit in
                        HStack(alignment: .top, spacing: 14) {
                            AsyncImage(url: URL(string: hit.videos.small?.thumbnail ?? hit.videos.medium?.thumbnail ?? "")) { phase in
                                switch phase {
                                case .success(let image):
                                    image.resizable().scaledToFill()
                                default:
                                    Brand.surface
                                }
                            }
                            .frame(width: 160, height: 90)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(Brand.rule, lineWidth: 1)
                            )

                            VStack(alignment: .leading, spacing: 4) {
                                Text(hit.tags.capitalized)
                                    .font(.custom("Avenir", size: 14).weight(.semibold))
                                    .foregroundStyle(Brand.ink)
                                    .lineLimit(2)
                                Text("\(hit.user) · \(hit.duration)s")
                                    .font(.custom("Avenir", size: 12))
                                    .foregroundStyle(Brand.muted)
                                if let sourceURL = URL(string: hit.pageURL) {
                                    Link(appState.t("discover.pixabay"), destination: sourceURL)
                                        .font(.custom("Avenir", size: 12))
                                }
                            }

                            Spacer(minLength: 8)

                            Button {
                                Task { await appState.importPixabayVideo(hit) }
                            } label: {
                                if appState.importingPixabayID == hit.id {
                                    ProgressView()
                                        .controlSize(.small)
                                        .frame(width: 54, height: 14)
                                } else {
                                    Text(appState.t("discover.import"))
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(appState.importingPixabayID != nil)
                        }
                        .padding(.vertical, 4)
                    }
                    .listStyle(.inset)
                }
            }

            Text(appState.t("discover.source"))
                .font(.custom("Avenir", size: 11))
                .foregroundStyle(Brand.muted)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
        }
        .onAppear {
            if localQuery.isEmpty {
                localQuery = appState.pixabayQuery
            }
        }
    }

    private func runSearch() {
        appState.pixabayQuery = localQuery
        Task { await appState.searchPixabayVideos() }
    }
}

struct SettingsDetailView: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        Form {
            Section {
                Picker(appState.t("settings.language"), selection: Binding(
                    get: { appState.preferredLanguage },
                    set: { appState.updateLanguage($0) }
                )) {
                    ForEach(AppLanguage.allCases) { language in
                        Text(appState.t(language.settingsTitleKey)).tag(language)
                    }
                }
            } header: {
                Text(appState.t("settings.language"))
            } footer: {
                Text(appState.t("settings.language_footer"))
            }

            Section {
                Toggle(appState.t("settings.launch_at_login"), isOn: Binding(
                    get: { appState.launchAtLoginEnabled },
                    set: { appState.updateLaunchAtLogin($0) }
                ))
            } header: {
                Text(appState.t("settings.startup"))
            }

            Section {
                Toggle(appState.t("settings.eco_mode"), isOn: Binding(
                    get: { appState.ecoModeEnabled },
                    set: { appState.updateEcoMode($0) }
                ))
                Text(appState.t("settings.eco_footer"))
                    .font(.custom("Avenir", size: 12))
                    .foregroundStyle(Brand.muted)
            } header: {
                Text(appState.t("settings.performance"))
            }

            Section {
                SecureField(appState.t("settings.api_key"), text: Binding(
                    get: { appState.pixabayApiKey },
                    set: { appState.updatePixabayApiKey($0) }
                ))
                Picker(appState.t("settings.download_quality"), selection: Binding(
                    get: { appState.pixabayQuality },
                    set: { appState.updatePixabayQuality($0) }
                )) {
                    ForEach(PixabayQuality.allCases) { quality in
                        Text(quality.title(language: appState.preferredLanguage)).tag(quality)
                    }
                }
                Text(appState.t("settings.download_quality_footer"))
                    .font(.custom("Avenir", size: 12))
                    .foregroundStyle(Brand.muted)
                if let url = URL(string: "https://pixabay.com/api/docs/") {
                    Link(appState.t("settings.pixabay_docs"), destination: url)
                }
            } header: {
                Text(appState.t("settings.pixabay"))
            } footer: {
                Text(appState.t("settings.pixabay_footer"))
            }

            Section {
                LabeledContent(appState.t("settings.monitors"), value: appState.activeScreensDescription)
                LabeledContent(appState.t("settings.resolution"), value: appState.displayResolutionDescription)
                LabeledContent(
                    appState.t("settings.library"),
                    value: appState.t("settings.library_count", appState.wallpapers.count)
                )
                LabeledContent(appState.t("settings.status")) {
                    Text(
                        appState.isWallpaperActive
                            ? appState.t("settings.status_active")
                            : appState.t("settings.status_stopped")
                    )
                    .foregroundStyle(appState.isWallpaperActive ? Brand.accent : Brand.muted)
                }
                if let active = appState.activeWallpaper {
                    LabeledContent(appState.t("settings.current"), value: active.name)
                }
            } header: {
                Text(appState.t("settings.system"))
            }

            Section {
                LabeledContent(appState.t("settings.version"), value: "0.1.0")
                Text(appState.t("settings.about_body"))
                    .font(.custom("Avenir", size: 12))
                    .foregroundStyle(Brand.muted)
            } header: {
                Text(appState.t("settings.about"))
            }
        }
        .formStyle(.grouped)
        .padding(8)
    }
}
