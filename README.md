SwishPro is an open source live wallpaper engine developed exclusively for macOS, supporting both Silicon and Intel technology chips.
It allows you to both import your wallpapers/shaders and also it has built in pixabay integration, you just need to insert the free Api Key in the settings option.
It started mainly as a small project, but with time i'd like to expand the library with user created content.
Let me know if you like it!

### V2

With **V2** SwishPro also includes a **Fit to display** upscaling function: videos below your Mac’s native pixel resolution can be Lanczos-upscaled and center-cropped to match the sharpest connected display, then saved as a new library item.

###########################
###########################

Technical description starts here:


# SwishPro

Native macOS app for animated desktop wallpapers (video + web shaders).  
Runs on Intel and Apple Silicon. Distributed outside the App Store as a local `.app` build.

---

## Technical description starts here

### Requirements

- macOS **13.0** or later
- **Intel (x86_64)** or **Apple Silicon (arm64)**
- Apple **Command Line Tools** (enough to build; full Xcode is not required)
- Internet connection only if you use **Pixabay** discovery

Check Command Line Tools:

```bash
xcode-select -p
```

If missing:

```bash
xcode-select --install
```

### Install (use a prebuilt app)

1. Build the app (see below) or obtain `SwishPro.app`.
2. Move `SwishPro.app` to `/Applications` (optional but recommended).
3. Open it:

```bash
open /Applications/SwishPro.app
```

or double-click it in Finder.

#### First launch / Gatekeeper

Because the app is signed locally (ad-hoc) and not notarized for the App Store:

1. Right-click `SwishPro.app` → **Open** → confirm.
2. Or clear quarantine after download:

```bash
xattr -cr /path/to/SwishPro.app
open /path/to/SwishPro.app
```

### Build from source

From the project root:

```bash
chmod +x scripts/build-local-app.sh
./scripts/build-local-app.sh
```

The script:

1. Detects CPU architecture (`arm64` / `x86_64`)
2. Compiles all Swift sources with `swiftc`
3. Bundles `dist/SwishPro.app`
4. Copies resources (icons, fonts)
5. Applies ad-hoc code signing

Output:

```text
dist/SwishPro.app
```

Open it:

```bash
open dist/SwishPro.app
```

### How to use

#### Main window

- **Library** — local wallpapers, import video/shader, preview, apply/stop
- **Discover** — search royalty-free videos on Pixabay and import them
- **Settings** — language, launch at login, Eco mode, Pixabay API key

#### Apply a wallpaper

1. Select an item in **Library**
2. Click **Apply to all displays**
3. The wallpaper runs behind desktop icons on every connected monitor
4. Click **Stop** (window or menu bar) to remove it

#### Fit to display (V2 upscaling)

1. Select a **video** in **Library**
2. Click **Fit to display** / **Adatta allo schermo**
3. SwishPro detects your display’s native pixel size, upscales with Lanczos filtering **while keeping the video’s original aspect ratio**, and saves a new library item (e.g. `Name 3492x1964`)
4. Apply that new item for a sharper full-screen wallpaper (the player crops with aspect-fill; it does not stretch)

Note: upscaling improves sharpness on Retina/UHD screens but cannot invent true native Ultra HD detail from a 1080p source.

#### Import your own content

- **Video…** — `.mp4`, `.mov`, `.m4v`, `.webm`
- **Shader…** — `.html` / `.htm` web shaders

Imported files are stored in:

```text
~/Library/Application Support/SwishPro/
  Videos/
  Shaders/
```

#### Menu bar

SwishPro keeps a menu bar icon:

- Click → status panel (CPU usage, Open Interface, Stop wallpaper, Quit)
- Icon turns **colored** while a wallpaper is active
- Closing the main window does **not** quit the app (use Quit from the menu bar)

#### Pixabay (optional)

1. Create a free API key at [pixabay.com/api/docs](https://pixabay.com/api/docs/)
2. Open **Settings** → paste the key (stored only in local `UserDefaults`)
3. Go to **Discover**, search, then **Import**

Attribution: results show Pixabay as source. Do not hotlink permanently; SwishPro downloads videos locally.

#### Language

Settings → Language:

- System
- English
- Italian

### Performance notes

- **Eco mode** is on by default (lower video bitrate / lighter rendering)
- Pixabay download quality defaults to **Auto (display)** and picks the best available variant for your screen
- Prefer Pixabay download quality **Low/Medium** on older Intel Macs if Auto feels heavy
- Multi-monitor: one wallpaper surface per display; screen changes re-layout wallpaper windows
- **Fit to display** export can take a while on long videos (progress is shown in Library)

### Project layout

```text
SwishPro/
  Sources/                 Swift app code
  Resources/               App icon, menu bar icons, fonts
  packaging/Info.plist     Bundle metadata
  scripts/build-local-app.sh
  pictures/                Source brand artwork
  dist/                    Local build output (gitignored)
```

### Stack

- SwiftUI + AppKit
- AVFoundation (looping video)
- WebKit (HTML/web shaders)
- ServiceManagement (optional login item)

### Troubleshooting

| Issue | Fix |
| --- | --- |
| App won’t open | Right-click → Open, or `xattr -cr SwishPro.app` |
| Build fails on `PlatformPath` / `xcrun` | Install Command Line Tools; ensure SDK exists under `/Library/Developer/CommandLineTools/SDKs/` |
| Pixabay import fails | Check API key; try again; ensure disk access to Application Support |
| Menu bar icon missing | Relaunch app; confirm it is running (Activity Monitor → SwishPro) |
| Wallpaper not visible | Apply again; check Stop wasn’t pressed; verify displays are awake |

### Privacy

- No accounts required for local wallpapers
- Pixabay API key never leaves your Mac except for Pixabay API calls you trigger
- No analytics bundled in the current build
