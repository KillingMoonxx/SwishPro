import AVFoundation
import SwiftUI
import WebKit

struct WallpaperRenderView: View {
    let wallpaper: WallpaperItem
    let ecoModeEnabled: Bool

    var body: some View {
        Group {
            switch wallpaper.kind {
            case .video:
                if let sourceURL = wallpaper.sourceURL {
                    LoopingVideoPlayerView(url: sourceURL, ecoModeEnabled: ecoModeEnabled)
                } else {
                    Color.black
                }
            case .webShader:
                if let sourceURL = wallpaper.sourceURL {
                    ShaderWebView(sourceURL: sourceURL, html: nil, ecoModeEnabled: ecoModeEnabled)
                } else if let html = wallpaper.shaderHTML {
                    ShaderWebView(sourceURL: nil, html: html, ecoModeEnabled: ecoModeEnabled)
                } else {
                    Color.black
                }
            }
        }
        .ignoresSafeArea()
    }
}

struct LoopingVideoPlayerView: NSViewRepresentable {
    let url: URL
    let ecoModeEnabled: Bool

    final class Coordinator {
        let player = AVQueuePlayer()
        var looper: AVPlayerLooper?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        view.playerLayer.videoGravity = .resizeAspectFill
        view.playerLayer.player = context.coordinator.player
        context.coordinator.player.isMuted = true
        context.coordinator.player.automaticallyWaitsToMinimizeStalling = true
        return view
    }

    func updateNSView(_ nsView: PlayerContainerView, context: Context) {
        let item = AVPlayerItem(url: url)
        if ecoModeEnabled {
            item.preferredPeakBitRate = 2_000_000
        }
        context.coordinator.player.removeAllItems()
        context.coordinator.looper = AVPlayerLooper(player: context.coordinator.player, templateItem: item)
        context.coordinator.player.play()
    }
}

final class PlayerContainerView: NSView {
    let playerLayer = AVPlayerLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.addSublayer(playerLayer)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        playerLayer.frame = bounds
    }
}

struct ShaderWebView: NSViewRepresentable {
    let sourceURL: URL?
    let html: String?
    let ecoModeEnabled: Bool

    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.mediaTypesRequiringUserActionForPlayback = []
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.setValue(false, forKey: "drawsBackground")
        if #available(macOS 13.3, *) {
            webView.isInspectable = true
        }
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        if let sourceURL {
            webView.loadFileURL(sourceURL, allowingReadAccessTo: sourceURL.deletingLastPathComponent())
        } else if let html {
            let htmlWithPolicy = html + performanceScript
            webView.loadHTMLString(htmlWithPolicy, baseURL: nil)
        }
    }

    private var performanceScript: String {
        guard ecoModeEnabled else { return "" }
        return """
        <script>
          document.addEventListener('visibilitychange', function() {
            if (document.hidden) {
              if (window.cancelAnimationFrame && window.__swishRAF) {
                cancelAnimationFrame(window.__swishRAF);
              }
            }
          });
        </script>
        """
    }
}
