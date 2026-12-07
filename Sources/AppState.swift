import AppKit
import Combine
import Foundation

enum SidebarDestination: String, CaseIterable, Identifiable, Hashable {
    case library
    case discover
    case settings

    var id: String { rawValue }

    func title(language: AppLanguage) -> String {
        switch self {
        case .library: return L10n.t("nav.library", language: language)
        case .discover: return L10n.t("nav.discover", language: language)
        case .settings: return L10n.t("nav.settings", language: language)
        }
    }

    var systemImage: String {
        switch self {
        case .library: return "square.stack.3d.up"
        case .discover: return "magnifyingglass"
        case .settings: return "gearshape"
        }
    }

    var fontAwesomeGlyph: String {
        switch self {
        case .library: return "\u{f1c0}"
        case .discover: return "\u{f002}"
        case .settings: return "\u{f013}"
        }
    }
}

enum PixabayQuality: String, CaseIterable, Identifiable {
    case auto
    case tiny
    case small
    case medium
    case large

    var id: String { rawValue }

    func title(language: AppLanguage) -> String {
        switch self {
        case .auto: return L10n.t("quality.auto", language: language)
        case .tiny: return L10n.t("quality.low", language: language)
        case .small: return L10n.t("quality.medium", language: language)
        case .medium: return L10n.t("quality.high", language: language)
        case .large: return L10n.t("quality.max", language: language)
        }
    }

    /// Concrete ladder step used for downloads (resolves `.auto` from display pixels).
    var resolved: PixabayQuality {
        self == .auto ? DisplayMetrics.recommendedPixabayQuality : self
    }
}

@MainActor
final class AppState: ObservableObject {
    @Published var wallpapers: [WallpaperItem]
    @Published var selectedWallpaperID: WallpaperItem.ID?
    @Published var selectedDestination: SidebarDestination = .library
    @Published var launchAtLoginEnabled: Bool
    @Published var ecoModeEnabled: Bool
    @Published var isWallpaperActive = false
    @Published var activeWallpaperID: WallpaperItem.ID?
    @Published var statusMessage: String?
    @Published var libraryFilter: WallpaperKind?
    @Published var librarySearch = ""

    @Published var pixabayApiKey: String
    @Published var pixabayResults: [PixabayVideoHit] = []
    @Published var pixabayQuery: String = "nature background"
    @Published var pixabayLoading = false
    @Published var importingPixabayID: Int?
    @Published var pixabayErrorMessage: String?
    @Published var pixabayQuality: PixabayQuality
    @Published var preferredLanguage: AppLanguage
    @Published var isFittingToDisplay = false
    @Published var fitToDisplayProgress: Double = 0

    private let settingsStore = SettingsStore()
    private let mediaLibrary = MediaLibrary()
    private let wallpaperEngine = WallpaperEngine()
    private let pixabayService = PixabayService()
    private var statusClearTask: Task<Void, Never>?

    init() {
        self.wallpapers = WallpaperItem.defaults
        self.selectedWallpaperID = WallpaperItem.defaults.first?.id
        self.launchAtLoginEnabled = settingsStore.launchAtLoginEnabled
        self.ecoModeEnabled = settingsStore.ecoModeEnabled
        self.pixabayApiKey = settingsStore.pixabayApiKey
        self.pixabayQuality = settingsStore.pixabayQuality
        self.preferredLanguage = settingsStore.preferredLanguage
    }

    var displayResolutionDescription: String {
        DisplayMetrics.resolutionSummary
    }

    func updatePixabayQuality(_ quality: PixabayQuality) {
        pixabayQuality = quality
        settingsStore.pixabayQuality = quality
    }

    func t(_ key: String, _ args: CVarArg...) -> String {
        L10n.t(key, language: preferredLanguage, arguments: args)
    }

    func updateLanguage(_ language: AppLanguage) {
        preferredLanguage = language
        settingsStore.preferredLanguage = language
    }

    var selectedWallpaper: WallpaperItem? {
        wallpapers.first(where: { $0.id == selectedWallpaperID })
    }

    var activeWallpaper: WallpaperItem? {
        wallpapers.first(where: { $0.id == activeWallpaperID })
    }

    var filteredWallpapers: [WallpaperItem] {
        wallpapers.filter { item in
            let matchesFilter = libraryFilter.map { $0 == item.kind } ?? true
            let matchesSearch: Bool
            if librarySearch.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                matchesSearch = true
            } else {
                matchesSearch = item.name.localizedCaseInsensitiveContains(librarySearch)
            }
            return matchesFilter && matchesSearch
        }
    }

    var activeScreensDescription: String {
        let count = NSScreen.screens.count
        let key = count == 1 ? "sidebar.monitors_one" : "sidebar.monitors_other"
        return t(key, count)
    }

    var videoCount: Int {
        wallpapers.filter { $0.kind == .video }.count
    }

    var shaderCount: Int {
        wallpapers.filter { $0.kind == .webShader }.count
    }

    func importVideo(urls: [URL]) {
        let imported = mediaLibrary.importVideoFiles(from: urls)
        guard !imported.isEmpty else {
            flashStatus(t("status.no_valid_video"))
            return
        }
        wallpapers.append(contentsOf: imported)
        selectedWallpaperID = imported.first?.id
        selectedDestination = .library
        flashStatus(t("status.imported_videos", imported.count))
    }

    func importShader(urls: [URL]) {
        let imported = mediaLibrary.importShaderFiles(from: urls)
        guard !imported.isEmpty else {
            flashStatus(t("status.no_valid_shader"))
            return
        }
        wallpapers.append(contentsOf: imported)
        selectedWallpaperID = imported.first?.id
        selectedDestination = .library
        flashStatus(t("status.imported_shaders", imported.count))
    }

    func deleteWallpaper(_ item: WallpaperItem) {
        if activeWallpaperID == item.id {
            stopWallpaper()
        }
        wallpapers.removeAll { $0.id == item.id }
        if selectedWallpaperID == item.id {
            selectedWallpaperID = wallpapers.first?.id
        }
        flashStatus(t("status.removed", item.name))
    }

    func applySelectedWallpaper() {
        guard let selectedWallpaper else {
            flashStatus(t("status.select_wallpaper"))
            return
        }
        wallpaperEngine.applyToAllScreens(
            wallpaper: selectedWallpaper,
            ecoModeEnabled: ecoModeEnabled
        )
        isWallpaperActive = true
        activeWallpaperID = selectedWallpaper.id
        flashStatus(t("status.applied_monitors", NSScreen.screens.count))
    }

    var canFitSelectedVideoToDisplay: Bool {
        guard !isFittingToDisplay,
              let selected = selectedWallpaper,
              selected.kind == .video,
              selected.sourceURL != nil else {
            return false
        }
        return true
    }

    /// Upscales the selected video to the sharpest connected display's native pixel size.
    func fitSelectedVideoToDisplay() async {
        guard let selected = selectedWallpaper,
              selected.kind == .video,
              let sourceURL = selected.sourceURL else {
            flashStatus(t("status.select_wallpaper"))
            return
        }

        isFittingToDisplay = true
        fitToDisplayProgress = 0
        defer {
            isFittingToDisplay = false
            fitToDisplayProgress = 0
        }

        let target = DisplayMetrics.maxPixelSize
        let tempURL = mediaLibrary.makeTemporaryExportURL()

        do {
            let needsUpscale = try await VideoFitUpscaler.needsUpscale(
                sourceURL: sourceURL,
                targetPixelSize: target
            )
            if !needsUpscale {
                flashStatus(t("status.fit_already"))
                return
            }

            flashStatus(t("status.fit_working"))
            let progressBox = FitProgressBox { [weak self] value in
                self?.fitToDisplayProgress = value
            }
            let result = try await VideoFitUpscaler.fitToDisplay(
                sourceURL: sourceURL,
                targetPixelSize: target,
                destinationURL: tempURL,
                progressHandler: { progress in
                    progressBox.publish(progress)
                }
            )

            let width = Int(result.outputSize.width.rounded())
            let height = Int(result.outputSize.height.rounded())
            let baseName = selected.name
                .replacingOccurrences(of: #"\s+\d+x\d+$"#, with: "", options: .regularExpression)
            let displayName = "\(baseName) \(width)x\(height)"

            guard let imported = mediaLibrary.importRenderedVideo(
                from: result.outputURL,
                displayName: displayName
            ) else {
                flashStatus(t("status.fit_failed"))
                return
            }

            try? FileManager.default.removeItem(at: tempURL)
            wallpapers.append(imported)
            selectedWallpaperID = imported.id
            selectedDestination = .library
            flashStatus(t("status.fit_done", width, height))
        } catch let error as VideoFitUpscaler.FitError {
            try? FileManager.default.removeItem(at: tempURL)
            switch error {
            case .alreadyFits:
                flashStatus(t("status.fit_already"))
            default:
                flashStatus(error.localizedDescription)
            }
        } catch {
            try? FileManager.default.removeItem(at: tempURL)
            flashStatus(error.localizedDescription)
        }
    }

    func stopWallpaper() {
        wallpaperEngine.stop()
        isWallpaperActive = false
        activeWallpaperID = nil
        flashStatus(t("status.stopped"))
    }

    func updateLaunchAtLogin(_ enabled: Bool) {
        launchAtLoginEnabled = enabled
        settingsStore.launchAtLoginEnabled = enabled
        LoginItemService.setEnabled(enabled)
        flashStatus(t(enabled ? "status.login_on" : "status.login_off"))
    }

    func updateEcoMode(_ enabled: Bool) {
        ecoModeEnabled = enabled
        settingsStore.ecoModeEnabled = enabled
        if isWallpaperActive, let active = activeWallpaper {
            wallpaperEngine.applyToAllScreens(wallpaper: active, ecoModeEnabled: enabled)
        }
        flashStatus(t(enabled ? "status.eco_on" : "status.eco_off"))
    }

    func updatePixabayApiKey(_ key: String) {
        pixabayApiKey = key
        settingsStore.pixabayApiKey = key
    }

    func searchPixabayVideos() async {
        guard !pixabayApiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            pixabayErrorMessage = t("status.pixabay_need_key")
            pixabayResults = []
            return
        }

        pixabayLoading = true
        pixabayErrorMessage = nil
        do {
            let query = pixabayQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            let hits = try await pixabayService.searchVideos(
                apiKey: pixabayApiKey,
                query: query.isEmpty ? "nature background" : query
            )
            pixabayResults = hits
            if hits.isEmpty {
                pixabayErrorMessage = t("status.pixabay_no_results")
            }
        } catch {
            pixabayErrorMessage = error.localizedDescription
            pixabayResults = []
        }
        pixabayLoading = false
    }

    func importPixabayVideo(_ hit: PixabayVideoHit) async {
        importingPixabayID = hit.id
        pixabayErrorMessage = nil
        do {
            let localTemp = try await pixabayService.downloadVideo(from: hit, quality: pixabayQuality.resolved)
            let imported = mediaLibrary.importVideoFiles(from: [localTemp])
            if imported.isEmpty {
                pixabayErrorMessage = t("status.pixabay_import_failed")
                flashStatus(t("status.pixabay_import_failed"))
            } else {
                for item in imported {
                    wallpapers.removeAll { $0.sourceURL?.lastPathComponent == item.sourceURL?.lastPathComponent }
                }
                wallpapers.append(contentsOf: imported)
                if let first = imported.first {
                    selectedWallpaperID = first.id
                    selectedDestination = .library
                    flashStatus(t("status.pixabay_imported", first.name))
                }
            }
        } catch {
            pixabayErrorMessage = error.localizedDescription
            flashStatus(error.localizedDescription)
        }
        importingPixabayID = nil
    }

    var isImportingAnyPixabay: Bool {
        importingPixabayID != nil
    }

    private func flashStatus(_ message: String) {
        statusMessage = message
        statusClearTask?.cancel()
        statusClearTask = Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            if !Task.isCancelled {
                statusMessage = nil
            }
        }
    }
}

/// Bridges export progress callbacks onto the main actor without capturing `AppState` directly.
private final class FitProgressBox: @unchecked Sendable {
    private let handler: @MainActor (Double) -> Void

    init(handler: @escaping @MainActor (Double) -> Void) {
        self.handler = handler
    }

    func publish(_ value: Double) {
        Task { @MainActor in
            handler(value)
        }
    }
}
