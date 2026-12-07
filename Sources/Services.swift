import Foundation
import ServiceManagement
import UniformTypeIdentifiers

final class SettingsStore {
    private enum Keys {
        static let launchAtLoginEnabled = "launchAtLoginEnabled"
        static let ecoModeEnabled = "ecoModeEnabled"
        static let pixabayApiKey = "pixabayApiKey"
        static let preferredLanguage = "preferredLanguage"
        static let pixabayQuality = "pixabayQuality"
    }

    private let defaults = UserDefaults.standard

    var launchAtLoginEnabled: Bool {
        get { defaults.bool(forKey: Keys.launchAtLoginEnabled) }
        set { defaults.set(newValue, forKey: Keys.launchAtLoginEnabled) }
    }

    var ecoModeEnabled: Bool {
        get {
            if defaults.object(forKey: Keys.ecoModeEnabled) == nil {
                defaults.set(true, forKey: Keys.ecoModeEnabled)
            }
            return defaults.bool(forKey: Keys.ecoModeEnabled)
        }
        set { defaults.set(newValue, forKey: Keys.ecoModeEnabled) }
    }

    var pixabayApiKey: String {
        get { defaults.string(forKey: Keys.pixabayApiKey) ?? "" }
        set { defaults.set(newValue, forKey: Keys.pixabayApiKey) }
    }

    var pixabayQuality: PixabayQuality {
        get {
            let raw = defaults.string(forKey: Keys.pixabayQuality) ?? PixabayQuality.auto.rawValue
            return PixabayQuality(rawValue: raw) ?? .auto
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.pixabayQuality) }
    }

    var preferredLanguage: AppLanguage {
        get {
            let raw = defaults.string(forKey: Keys.preferredLanguage) ?? AppLanguage.system.rawValue
            return AppLanguage(rawValue: raw) ?? .system
        }
        set { defaults.set(newValue.rawValue, forKey: Keys.preferredLanguage) }
    }
}

enum LoginItemService {
    static func setEnabled(_ enabled: Bool) {
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
            } catch {
            }
        }
    }
}

final class MediaLibrary {
    private let fileManager = FileManager.default

    func importVideoFiles(from urls: [URL]) -> [WallpaperItem] {
        urls.compactMap { url in
            guard Self.allowedVideoTypes.contains(url.pathExtension.lowercased()) else {
                return nil
            }
            guard let destination = copyIntoLibrary(url: url, subfolder: "Videos") else {
                return nil
            }
            return WallpaperItem(
                name: destination.deletingPathExtension().lastPathComponent,
                kind: .video,
                sourceURL: destination,
                isImported: true
            )
        }
    }

    /// Moves an already-rendered video into the library with a display-friendly name.
    func importRenderedVideo(from url: URL, displayName: String) -> WallpaperItem? {
        let safeBase = displayName
            .replacingOccurrences(of: "/", with: "-")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let fileName = (safeBase.isEmpty ? "wallpaper" : safeBase) + ".mp4"
        guard let destination = copyIntoLibrary(
            url: url,
            subfolder: "Videos",
            preferredFileName: fileName
        ) else {
            return nil
        }
        return WallpaperItem(
            name: destination.deletingPathExtension().lastPathComponent,
            kind: .video,
            sourceURL: destination,
            isImported: true
        )
    }

    func makeTemporaryExportURL(prefix: String = "swishpro-fit") -> URL {
        let name = "\(prefix)-\(UUID().uuidString).mp4"
        return FileManager.default.temporaryDirectory.appendingPathComponent(name)
    }

    func importShaderFiles(from urls: [URL]) -> [WallpaperItem] {
        urls.compactMap { url in
            let ext = url.pathExtension.lowercased()
            guard Self.allowedShaderTypes.contains(ext) else { return nil }
            guard let destination = copyIntoLibrary(url: url, subfolder: "Shaders") else {
                return nil
            }
            return WallpaperItem(
                name: destination.deletingPathExtension().lastPathComponent,
                kind: .webShader,
                sourceURL: destination,
                isImported: true
            )
        }
    }

    private func copyIntoLibrary(
        url: URL,
        subfolder: String,
        preferredFileName: String? = nil
    ) -> URL? {
        guard let baseLibrary = try? applicationSupportDirectory() else { return nil }
        let targetFolder = baseLibrary.appendingPathComponent(subfolder, isDirectory: true)
        do {
            try fileManager.createDirectory(at: targetFolder, withIntermediateDirectories: true)
            let fileName = preferredFileName ?? url.lastPathComponent
            let destination = targetFolder.appendingPathComponent(fileName)
            if fileManager.fileExists(atPath: destination.path) {
                try fileManager.removeItem(at: destination)
            }
            if url.path == destination.path {
                return destination
            }
            if fileManager.fileExists(atPath: url.path) {
                try fileManager.copyItem(at: url, to: destination)
            } else {
                return nil
            }
            return destination
        } catch {
            return nil
        }
    }

    private func applicationSupportDirectory() throws -> URL {
        let support = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let appFolder = support.appendingPathComponent("SwishPro", isDirectory: true)
        try fileManager.createDirectory(at: appFolder, withIntermediateDirectories: true)
        return appFolder
    }

    static let allowedVideoTypes: Set<String> = ["mp4", "mov", "m4v", "webm"]
    static let allowedShaderTypes: Set<String> = ["html", "htm"]
    static let importableContentTypes: [UTType] = [
        .mpeg4Movie, .quickTimeMovie, .movie, .webArchive, .html, .sourceCode
    ]
}

struct PixabayVideoHit: Identifiable, Decodable, Hashable {
    struct VideoVariant: Decodable, Hashable {
        let url: String
        let width: Int?
        let height: Int?
        let size: Int?
        let thumbnail: String?

        var isDownloadable: Bool { !url.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    struct VideoVariants: Decodable, Hashable {
        let large: VideoVariant?
        let medium: VideoVariant?
        let small: VideoVariant?
        let tiny: VideoVariant?
    }

    let id: Int
    let pageURL: String
    let tags: String
    let duration: Int
    let videos: VideoVariants
    let user: String
}

private struct PixabayVideosResponse: Decodable {
    let hits: [PixabayVideoHit]
}

final class PixabayService {
    private let baseURL = URL(string: "https://pixabay.com/api/videos/")!
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func searchVideos(apiKey: String, query: String, page: Int = 1, perPage: Int = 20) async throws -> [PixabayVideoHit] {
        guard !apiKey.isEmpty else { return [] }

        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        components?.queryItems = [
            URLQueryItem(name: "key", value: apiKey),
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "safesearch", value: "true"),
            URLQueryItem(name: "order", value: "popular"),
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "per_page", value: String(perPage)),
        ]

        guard let url = components?.url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.timeoutInterval = 30
        request.setValue("SwishPro/0.1 (Macintosh; Intel Mac OS X)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(
                domain: "PixabayError",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Pixabay error \(http.statusCode)"]
            )
        }

        let decoded = try JSONDecoder().decode(PixabayVideosResponse.self, from: data)
        return decoded.hits
    }

    func downloadVideo(from hit: PixabayVideoHit, quality: PixabayQuality) async throws -> URL {
        let resolvedQuality = quality == .auto ? DisplayMetrics.recommendedPixabayQuality : quality
        guard let variant = preferredVariant(from: hit, quality: resolvedQuality),
              let sourceURL = URL(string: variant.url),
              variant.isDownloadable else {
            throw NSError(
                domain: "PixabayDownloadError",
                code: 0,
                userInfo: [NSLocalizedDescriptionKey: "No downloadable Pixabay video URL"]
            )
        }

        var request = URLRequest(url: sourceURL)
        request.timeoutInterval = 120
        request.setValue("SwishPro/0.1 (Macintosh; Intel Mac OS X)", forHTTPHeaderField: "User-Agent")

        let (tempURL, response) = try await session.download(for: request)
        if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            throw NSError(
                domain: "PixabayDownloadError",
                code: http.statusCode,
                userInfo: [NSLocalizedDescriptionKey: "Download error \(http.statusCode)"]
            )
        }

        let label = quality == .auto ? "auto-\(resolvedQuality.rawValue)" : resolvedQuality.rawValue
        let safeName = "pixabay-\(hit.id)-\(label).mp4"
        let destination = FileManager.default.temporaryDirectory.appendingPathComponent(safeName)

        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        try FileManager.default.moveItem(at: tempURL, to: destination)
        return destination
    }

    private func preferredVariant(from hit: PixabayVideoHit, quality: PixabayQuality) -> PixabayVideoHit.VideoVariant? {
        let downloadable = [
            hit.videos.large,
            hit.videos.medium,
            hit.videos.small,
            hit.videos.tiny,
        ].compactMap { $0 }.filter(\.isDownloadable)

        guard !downloadable.isEmpty else { return nil }

        // Match display pixels: prefer the smallest variant that still covers the screen,
        // otherwise fall back to the largest available file.
        if quality == .auto {
            let target = DisplayMetrics.maxPixelSize
            let covering = downloadable.filter { variant in
                let width = CGFloat(variant.width ?? 0)
                let height = CGFloat(variant.height ?? 0)
                return width >= target.width * 0.85 || height >= target.height * 0.85
            }
            if let bestCovering = covering.min(by: { lhs, rhs in
                (lhs.width ?? 0) * (lhs.height ?? 0) < (rhs.width ?? 0) * (rhs.height ?? 0)
            }) {
                return bestCovering
            }
            return downloadable.max(by: { lhs, rhs in
                (lhs.width ?? 0) * (lhs.height ?? 0) < (rhs.width ?? 0) * (rhs.height ?? 0)
            })
        }

        let ordered: [PixabayVideoHit.VideoVariant?]
        switch quality {
        case .auto:
            ordered = [hit.videos.large, hit.videos.medium, hit.videos.small, hit.videos.tiny]
        case .tiny:
            ordered = [hit.videos.tiny, hit.videos.small, hit.videos.medium, hit.videos.large]
        case .small:
            ordered = [hit.videos.small, hit.videos.medium, hit.videos.large, hit.videos.tiny]
        case .medium:
            ordered = [hit.videos.medium, hit.videos.large, hit.videos.small, hit.videos.tiny]
        case .large:
            ordered = [hit.videos.large, hit.videos.medium, hit.videos.small, hit.videos.tiny]
        }
        return ordered.compactMap { $0 }.first(where: { $0.isDownloadable })
    }
}
