# Daily Frame

A tiny, native **macOS menu bar app** that sets a fresh desktop wallpaper every
day — like the Windows *Bing Wallpaper* app, but for the Mac. No Dock icon, no
windows, no clutter: just a small menu in the status bar.

> By [Amit Malik](https://amitmalik.net) · <https://github.com/amalik99/DailyFrame>

## Screenshots

| Menu | Settings |
| --- | --- |
| ![Daily Frame menu](docs/screenshot-app.png) | ![Daily Frame settings](docs/screenshot-settings.png) |

## Features

- 🖼️ **A new wallpaper every day**, applied automatically.
- 🔀 **Two sources**, switchable in settings:
  - **Bing Image of the Day** — the daily photo (no API key, ~8 days of history).
  - **Unsplash (Daylight)** — via the [Bonjourr](https://bonjourr.fr) backgrounds
    proxy (a third-party service — see [Limitations](#limitations--disclaimers)).
- ⏮️ **Previous / Next / Change** to browse and re-roll wallpapers.
- ⚙️ **A tidy Settings screen** (behind the gear) keeps the main menu minimal:
  - 🚀 **Launch at login** (one toggle).
  - 🖥️ **Apply to all displays** or just the main one.
  - 🏷️ **Show photo title & credit** in the menu.
  - 💾 **Save image** to `~/Pictures/Daily Frame`.
  - Region picker (Bing only — hidden for Unsplash).

## Requirements

- macOS 13 (Ventura) or later.

## Install (for users)

1. Download **`DailyFrame.dmg`** from the [Releases](https://github.com/amalik99/DailyFrame/releases) page.
2. Open it — a window appears showing **Daily Frame → Applications**. Drag the
   app onto the **Applications** folder to install it.
3. Launch it. The app is **ad-hoc signed** (no Apple Developer ID), so on first
   run macOS Gatekeeper will block it — **right-click the app → Open**, then
   confirm. (Or run `xattr -dr com.apple.quarantine /Applications/DailyFrame.app`.)

A photo icon appears in the menu bar — that's the whole app.

## Build from source

Requires the Swift toolchain (Command Line Tools is enough): `xcode-select --install`.

```bash
./build.sh            # compiles and packages DailyFrame.app
open ./DailyFrame.app # launch it — look for the photo icon in the menu bar

./release.sh          # builds DailyFrame.app AND dist/DailyFrame.dmg
./Tools/make-icon.sh  # regenerates Resources/AppIcon.icns from the renderer
```

The app icon is generated programmatically (no binary blobs to maintain):
`Tools/RenderIcon.swift` draws it with CoreGraphics and `Tools/make-icon.sh`
packs it into `Resources/AppIcon.icns`.

For **Launch at login** to persist reliably, run the app from `/Applications`
(a stable, signed location) rather than the build folder.

## How it works

- The wallpaper is set with `NSWorkspace.setDesktopImageURL(_:for:options:)`,
  per screen.
- Previous/Next uses a persisted history of wallpapers that were actually
  displayed across relaunches and source changes; it never fetches merely
  because navigation reached an edge.
  History and the internal Application Support cache are capped at 100
  wallpapers, and the cache also has a 1 GiB ceiling. Saved Pictures copies
  are user-owned and are never removed.
- A 30-minute timer plus wake-from-sleep checks compare the last-changed day to
  today and fetch a new image when a new day begins (`AppState.refreshIfNeeded`).
- Launch-at-login uses `SMAppService.mainApp` (`LoginItem.swift`).
- It's a SwiftUI `MenuBarExtra` accessory app (`LSUIElement`), built with Swift
  Package Manager and bundled into a `.app` by `build.sh`.

## Project layout

| File | Purpose |
| --- | --- |
| `DailyFrameApp.swift` | App entry point, `MenuBarExtra`, app delegate. |
| `AppState.swift` | Daily refresh + Change/Next/Previous logic. |
| `MenuView.swift` | The menu bar panel (preview, controls, settings). |
| `Settings.swift` | `UserDefaults`-backed preferences. |
| `WallpaperManager.swift` | Download + apply the desktop picture. |
| `WallpaperHistory.swift` / `WallpaperCache.swift` | Persists bounded display history and prunes cached files. |
| `BingSource.swift` / `UnsplashSource.swift` | The two wallpaper providers. |
| `LoginItem.swift` | Launch-at-login via `SMAppService`. |

## Credits & attribution

- **Bing Image of the Day** — images are © Microsoft and its content partners,
  fetched from the public `HPImageArchive` endpoint. The copyright caption is
  shown in-app.
- **Unsplash** — photos are provided by [Unsplash](https://unsplash.com) and
  served through the [Bonjourr](https://github.com/victrme/Bonjourr) backgrounds
  proxy (the same service used by the [Yako](https://github.com/merill/yako)
  new-tab project that inspired this app). Each photo links back to the
  photographer and to Unsplash, per the
  [Unsplash API guidelines](https://help.unsplash.com/en/articles/2511315-guideline-attribution).

Daily Frame is not affiliated with Microsoft, Unsplash, or Bonjourr.

## What it relies on

Daily Frame is a thin client around two image sources. It bundles **no API keys**:

- **Bing** — the public, **unofficial** `HPImageArchive.aspx` endpoint
  (`www.bing.com`). It isn't a documented API, so Microsoft could change or
  remove it at any time. Images are © Microsoft and its content partners.
- **Unsplash** — fetched through **Bonjourr's** public proxy
  (`services.bonjourr.fr`), a free service run by the Bonjourr project that holds
  the Unsplash credentials. Daily Frame piggybacks on it, so this source depends
  on a third party that may rate-limit, change, or go away. **Please be
  considerate** — if you fork or redistribute this widely, plug in your own
  [Unsplash API key](https://unsplash.com/developers) instead of leaning on
  Bonjourr. Photos are © their photographers under the
  [Unsplash License](https://unsplash.com/license).

## Limitations & disclaimers

- **It changes your wallpaper** — that's the whole point. By default it applies to
  **all displays**; switch to main-only in Settings.
- **Not notarized.** The app is **ad-hoc signed** (no Apple Developer ID), so
  Gatekeeper warns on first launch — right-click → **Open** once.
- **Needs the internet** to fetch images. Offline, it keeps the last wallpaper and
  shows an error in the menu.
- **History is limited.** Previous/Next traverses up to 100 wallpapers actually
  displayed by this version of the app; reaching an edge does not fetch more.
- **Login-at-login** is most reliable when the app runs from `/Applications`.
- **macOS 13+ only.**
- **No guarantees.** This is a personal, hobby project provided **“as is”**, with
  **no warranty** of any kind (see [LICENSE](LICENSE)). The image endpoints are
  outside its control and may break. Not affiliated with or endorsed by Apple,
  Microsoft, Unsplash, or Bonjourr. Use at your own risk, and respect each
  source's terms.

## License

[MIT](LICENSE) © 2026 Amit Malik.
