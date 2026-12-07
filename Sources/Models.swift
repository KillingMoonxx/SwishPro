import Foundation

enum WallpaperKind: String, Codable, CaseIterable, Identifiable {
    case video
    case webShader

    var id: String { rawValue }
}

struct WallpaperItem: Identifiable, Hashable {
    let id: UUID
    let name: String
    let kind: WallpaperKind
    let sourceURL: URL?
    let shaderHTML: String?
    let isImported: Bool

    init(
        id: UUID = UUID(),
        name: String,
        kind: WallpaperKind,
        sourceURL: URL? = nil,
        shaderHTML: String? = nil,
        isImported: Bool = false
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.sourceURL = sourceURL
        self.shaderHTML = shaderHTML
        self.isImported = isImported
    }
}

extension WallpaperItem {
    static let defaults: [WallpaperItem] = [
        WallpaperItem(
            name: "Aurora Flow",
            kind: .webShader,
            shaderHTML: ShaderTemplates.aurora,
            isImported: false
        ),
        WallpaperItem(
            name: "Gradient Pulse",
            kind: .webShader,
            shaderHTML: ShaderTemplates.gradientPulse,
            isImported: false
        ),
    ]
}

enum ShaderTemplates {
    static let aurora = """
    <!doctype html>
    <html>
    <head>
      <meta name='viewport' content='width=device-width, initial-scale=1.0'>
      <style>
        html, body, canvas { margin: 0; width: 100%; height: 100%; overflow: hidden; background: #05070f; }
      </style>
    </head>
    <body>
      <canvas id='c'></canvas>
      <script>
        const canvas = document.getElementById('c');
        const ctx = canvas.getContext('2d');
        let w = 0, h = 0, t = 0;
        let last = 0;
        const maxFPS = 24;
        const frameWindow = 1000 / maxFPS;

        function resize() {
          const dpr = window.devicePixelRatio || 1;
          w = window.innerWidth;
          h = window.innerHeight;
          canvas.style.width = w + 'px';
          canvas.style.height = h + 'px';
          canvas.width = Math.max(1, Math.floor(w * dpr));
          canvas.height = Math.max(1, Math.floor(h * dpr));
          ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
        }
        window.addEventListener('resize', resize);
        resize();

        function loop(ts) {
          requestAnimationFrame(loop);
          if (ts - last < frameWindow) return;
          last = ts;
          t += 0.005;
          const g = ctx.createLinearGradient(0, 0, w, h);
          g.addColorStop(0, `hsl(${220 + 40 * Math.sin(t)}, 80%, 12%)`);
          g.addColorStop(0.5, `hsl(${260 + 60 * Math.sin(t * 0.7)}, 70%, 18%)`);
          g.addColorStop(1, `hsl(${200 + 50 * Math.cos(t * 0.9)}, 75%, 14%)`);
          ctx.fillStyle = g;
          ctx.fillRect(0, 0, w, h);

          for (let i = 0; i < 24; i++) {
            const x = (Math.sin(t * (0.6 + i * 0.02)) * 0.5 + 0.5) * w;
            const y = (Math.cos(t * (0.8 + i * 0.015) + i) * 0.5 + 0.5) * h;
            const radius = 140 + 70 * Math.sin(t + i);
            const grad = ctx.createRadialGradient(x, y, 10, x, y, radius);
            grad.addColorStop(0, `hsla(${240 + i * 3}, 90%, 70%, 0.08)`);
            grad.addColorStop(1, 'rgba(0,0,0,0)');
            ctx.fillStyle = grad;
            ctx.fillRect(0, 0, w, h);
          }
        }
        requestAnimationFrame(loop);
      </script>
    </body>
    </html>
    """

    static let gradientPulse = """
    <!doctype html>
    <html>
    <head>
      <meta name='viewport' content='width=device-width, initial-scale=1.0'>
      <style>
        html, body { margin: 0; width: 100%; height: 100%; overflow: hidden; }
        body {
          background: linear-gradient(120deg, #0c1226, #111d3e, #1e2f56, #14254a);
          background-size: 300% 300%;
          animation: shift 18s ease-in-out infinite;
        }
        @keyframes shift {
          0% { background-position: 0% 50%; }
          50% { background-position: 100% 50%; }
          100% { background-position: 0% 50%; }
        }
      </style>
    </head>
    <body></body>
    </html>
    """
}
