import AVFoundation
import SwiftUI
import WebKit

struct WallpaperRenderView: View {
    let wallpaper: WallpaperItem
    let ecoModeEnabled: Bool
    var targetPixelSize: CGSize = DisplayMetrics.maxPixelSize

    var body: some View {
        Group {
            switch wallpaper.kind {
            case .video:
                if let sourceURL = wallpaper.sourceURL {
                    LoopingVideoPlayerView(
                        url: sourceURL,
                        ecoModeEnabled: ecoModeEnabled,
                        targetPixelSize: targetPixelSize
                    )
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
    var targetPixelSize: CGSize = DisplayMetrics.maxPixelSize

    final class Coordinator {
        let player = AVQueuePlayer()
        var looper: AVPlayerLooper?
        var currentURL: URL?
    }

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> PlayerContainerView {
        let view = PlayerContainerView()
        view.playerLayer.videoGravity = .resizeAspectFill
        view.playerLayer.magnificationFilter = .trilinear
        view.playerLayer.minificationFilter = .trilinear
        view.playerLayer.player = context.coordinator.player
        context.coordinator.player.isMuted = true
        context.coordinator.player.automaticallyWaitsToMinimizeStalling = true
        return view
    }

    func updateNSView(_ nsView: PlayerContainerView, context: Context) {
        nsView.applyScreenScale()

        let needsReload = context.coordinator.currentURL != url || context.coordinator.looper == nil
        guard needsReload else {
            if context.coordinator.player.rate == 0 {
                context.coordinator.player.play()
            }
            return
        }

        let item = AVPlayerItem(url: url)
        if ecoModeEnabled {
            item.preferredPeakBitRate = 2_000_000
            if #available(macOS 12.0, *) {
                item.preferredMaximumResolution = CGSize(
                    width: max(1280, targetPixelSize.width * 0.5),
                    height: max(720, targetPixelSize.height * 0.5)
                )
            }
        } else if #available(macOS 12.0, *) {
            // No artificial decode cap — let AVFoundation use the full source resolution.
            item.preferredMaximumResolution = .zero
        }

        context.coordinator.player.removeAllItems()
        context.coordinator.looper = AVPlayerLooper(player: context.coordinator.player, templateItem: item)
        context.coordinator.currentURL = url
        context.coordinator.player.play()
    }
}

final class PlayerContainerView: NSView {
    let playerLayer = AVPlayerLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.addSublayer(playerLayer)
        applyScreenScale()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        applyScreenScale()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyScreenScale()
    }

    override func layout() {
        super.layout()
        applyScreenScale()
        playerLayer.frame = bounds
    }

    func applyScreenScale() {
        let scale = window?.backingScaleFactor
            ?? window?.screen?.backingScaleFactor
            ?? NSScreen.main?.backingScaleFactor
            ?? 2.0
        layer?.contentsScale = scale
        playerLayer.contentsScale = scale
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
            let htmlWithPolicy = retinaCanvasBootstrap + html + performanceScript
            webView.loadHTMLString(htmlWithPolicy, baseURL: nil)
        }
    }

    /// Forces canvas-based shaders to render at the display's native pixel density.
    private var retinaCanvasBootstrap: String {
        """
        <script>
          (function() {
            const applyRetina = function(canvas) {
              if (!canvas || !canvas.getContext) return;
              const ctx = canvas.getContext('2d');
              if (!ctx) return;
              const dpr = window.devicePixelRatio || 1;
              const width = window.innerWidth;
              const height = window.innerHeight;
              canvas.style.width = width + 'px';
              canvas.style.height = height + 'px';
              canvas.width = Math.max(1, Math.floor(width * dpr));
              canvas.height = Math.max(1, Math.floor(height * dpr));
              ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
            };
            const hook = function() {
              document.querySelectorAll('canvas').forEach(applyRetina);
            };
            window.addEventListener('resize', hook);
            document.addEventListener('DOMContentLoaded', hook);
            setTimeout(hook, 0);
            const originalGetContext = HTMLCanvasElement.prototype.getContext;
            HTMLCanvasElement.prototype.getContext = function() {
              const ctx = originalGetContext.apply(this, arguments);
              applyRetina(this);
              return ctx;
            };
          })();
        </script>
        """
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
