# HiDPI-Toggle

<p align="center">
  <img src="https://img.shields.io/badge/Swift-6-F05138?style=for-the-badge&logo=swift&logoColor=white" alt="Swift 6" />
  &nbsp;
  <img src="https://img.shields.io/badge/SwiftUI-Menu%20Bar-0A84FF?style=for-the-badge&logo=apple&logoColor=white" alt="SwiftUI Menu Bar" />
  &nbsp;
  <img src="https://img.shields.io/badge/Apple%20Silicon-M1%2B-000000?style=for-the-badge&logo=apple&logoColor=white" alt="Apple Silicon" />
  &nbsp;
  <img src="https://img.shields.io/badge/open%20source-MIT-34C759?style=for-the-badge" alt="Open source" />
  &nbsp;
  <a href="https://github.com/nipunyatawara-dev/HiDPI-Toggle/releases">
    <img src="https://img.shields.io/github/downloads/nipunyatawara-dev/HiDPI-Toggle/total?style=for-the-badge&amp;label=Downloads&amp;color=0A84FF" alt="Total GitHub release downloads across all versions" />
  </a>
</p>

<p align="center">
  <a href="https://github.com/nipunyatawara-dev/HiDPI-Toggle/releases/latest">
    <img src="https://img.shields.io/badge/Download%20for-macOS%20%28Apple%20Silicon%29-0A84FF?style=for-the-badge&logo=apple&logoColor=white" alt="Download for macOS (Apple Silicon)" />
  </a>
</p>

[**HiDPI Toggle**](https://github.com/nipunyatawara-dev/HiDPI-Toggle) is a tiny macOS menu bar app for controlling external displays. Toggle HiDPI (Retina scaling), change resolution and refresh rate, rotate monitors, and arrange your desktop from the menu bar.

<p align="center">
  <img src="assets/01-menu-bar.png" width="540" alt="HiDPI Toggle 4.0 with two monitor tiles, a HiDPI switch, resolution, refresh rate, orientation and hardware brightness">
</p>

* One-click HiDPI toggle per external display from the menu bar
* Hardware brightness over DDC/CI, with low-overhead software dimming as a fallback
* Resolution picker for each connected external display
* Refresh-rate picker for the selected resolution and HiDPI mode
* Orientation picker for supported external monitors
* Drag-and-drop arrangement for extended desktops, including the built-in screen
* Direct mode switching — no virtual displays or mirroring
* Shows resolution, refresh rate, and current HiDPI state for each monitor
* Auto-refreshes when displays are connected or disconnected
* Launch at Login via `SMAppService` (visible in System Settings → Login Items)
* Built with SwiftPM — no Xcode project required

## What's new in version 4

* Click a monitor tile to switch displays. Each display has its own HiDPI switch and tiles for resolution, refresh rate, and orientation.
* Rotate supported displays by 90°, 180°, or 270°, or return to 0°.
* Drag screens into position in **Arrange** (⌘L) and preview the layout before applying it.
* Adjust brightness while dragging and see whether the monitor uses DDC/CI or software dimming.
* Keep the current refresh rate when switching modes, or use the highest available rate when needed.

See the [4.0 changelog](CHANGELOG.md#hidpitoggle-40) for details.

# Contents <!-- omit in toc -->

- [What's new in version 4](#whats-new-in-version-4)
- [What HiDPI Toggle is and isn't](#what-hidpi-toggle-is-and-isnt)
- [Menu bar panel](#menu-bar-panel)
- [How it works](#how-it-works)
- [Launch at login](#launch-at-login)
- [Installation & download](#download)
- [Build & run](#build--run)
- [Tech stack](#tech-stack)
- [Limitations](#limitations)
- [Contributing](#contributing)

<a name="about"></a>

# What HiDPI Toggle is and isn't

* **HiDPI Toggle is** a free, open-source utility for controlling HiDPI scaling, resolution, and refresh rate on external monitors. It unlocks hidden Retina scaling modes macOS already knows about but does not expose in System Settings.

* **HiDPI Toggle is not** a full BetterDisplay replacement. It does not manage color profiles, virtual screens, or advanced DDC controls.

<a name="panel"></a>

# Menu bar panel

Click the sparkle-TV icon in the menu bar to open the panel. The panel picks up colors from the desktop behind it and uses a solid background when **Reduce Transparency** is on. Both previews use simulated displays.

* **Display selector** · Click a named tile to edit that external monitor. The selected tile is highlighted and matching names are numbered. The built-in screen appears in **Arrange**.
* **Resolution and refresh rate** · Click a tile to see available choices. A tile without a chevron has a single choice.
* **Orientation** · Choose 0°, 90°, 180°, or 270° on a supported external display. The app checks the resulting angle before refreshing the available modes.
* **Arrange** (⌘L) · Open the desktop layout editor.
* **HiDPI** · Switch between Retina and standard scaling. The switch is disabled when the opposite mode is unavailable at the current resolution.
* **Brightness** · The panel shows whether the slider adjusts the physical backlight or uses software dimming. Software dimming ranges from 10% to 100%. Move the slider to 100% to remove dimming.
* **Refresh** (⌘R) · Check connected displays and read brightness again, including after using a monitor’s physical controls. Errors appear on the affected display.
* **Settings** (⌘,) · Enable or disable **Launch at Login**.
* **Quit** (⌘Q) · Restore software dimming to the original display curve. Display modes and hardware brightness remain in place.

The app lives in the menu bar only (`LSUIElement`); there is no Dock icon.

### Arrange displays

<img src="assets/02-arrange-displays.png" width="540" alt="Arrangement preview with two landscape displays and one portrait display">

Drag the numbered rectangles to match the position of your screens. The editor snaps nearby edges and centers into alignment. The white bar marks the main display. Moving it in the preview adjusts the other screens relative to it.

**Apply** updates all positions together for the current session. **Reset** restores the current desktop layout in the preview. **Back** discards pending edits. If a display connects, disconnects, or changes size, review the refreshed layout before applying again.

<a name="how"></a>

# How it works

macOS hides the HiDPI ("Retina") variants of an external monitor's resolutions from the public API and the Displays settings panel, but WindowServer keeps them in its internal mode list.

HiDPI Toggle uses private CGS calls to read and switch display modes:

* `CGSGetDisplayModeDescriptionOfLength` — reads the full mode list
* `CGSConfigureDisplayMode` — switches resolutions or selects the hidden "same resolution, density 2.0" mode in place

The resolution menu lists the modes available at the current display density.
Resolution and HiDPI changes preserve the current refresh rate when possible and
otherwise choose the highest supported fixed rate. Each monitor has a cached
mode list. The app validates the requested mode before switching and rebuilds
the list on connection changes, wake, manual refresh, or a detected mode mismatch. For HiDPI modes, the
GPU renders at 2× and downscales, so text and UI look much sharper at the same
logical resolution. The refresh-rate menu lists the rates available for the
current resolution and density. Turning the switch off selects the density 1.0
mode again.

Rotation uses macOS’s private MonitorPanel framework, loaded at runtime.
The app checks support per display and waits up to ten seconds for
`CGDisplayRotation` to confirm a change. Arrangement uses CoreGraphics
display coordinates and `CGConfigureDisplayOrigin`.

Brightness control first probes the monitor's DDC/CI VCP brightness command
through the Apple-silicon display controller. The app reuses a verified DDC
connection and serializes monitor commands off the UI thread. During a drag,
each display keeps only its latest pending brightness value. Failed writes
return the slider to its last confirmed value. If the monitor does not return a
valid brightness reply, the app uses a CoreGraphics gamma adjustment instead.
This fallback does not change the physical backlight, but it visibly dims the
screen without adding a composited overlay or continuous GPU workload.
Software brightness is saved per monitor. If the monitor has no serial number,
the app uses its display UUID. If a unique identity cannot be determined, the
setting stays in memory for that connection only.

The `probe/` folder contains the small research tools used to discover these hidden modes:

* `probe.m` — dumps the WindowServer mode list for a display
* `toggle_test.m` — switches modes from the command line
* `icon_gen.swift` — generates `Icon.icns` from `icon-src.png`

<a name="login"></a>

# Launch at login

The panel includes a **Launch at Login** switch backed by `SMAppService`. Enabling it registers the app as a login item (visible under **System Settings → General → Login Items**).

Registration points at the app's current location on disk. If you move `HiDPIToggle.app` to a new folder, open the panel and re-enable the switch from the new location.

<a name="download"></a>

# Installation & Download

Requires an Apple Silicon Mac running macOS 14 (Sonoma) or later. Connect an external monitor to use the display controls.

### Homebrew

For a new installation, use the [Homebrew tap](https://github.com/nipunyatawara-dev/homebrew-tap).

```bash
brew install --cask nipunyatawara-dev/tap/hidpi-toggle
```

To upgrade an existing Homebrew installation, quit HiDPI Toggle first.

```bash
brew update
brew upgrade --cask nipunyatawara-dev/tap/hidpi-toggle
```

### Download the DMG

1. [Download HiDPIToggle v4.0 for Apple Silicon](https://github.com/nipunyatawara-dev/HiDPI-Toggle/releases/download/v4.0/HiDPIToggle-v4.0.dmg).
2. Open the disk image and drag **HiDPIToggle** to **Applications**. Quit the previous version first if you’re upgrading.
3. Eject the disk image and open **HiDPIToggle** from **Applications**.

<img src="assets/03-installer.png" width="540" alt="Drag HiDPIToggle.app from the left side of the disk image to the Applications folder on the right">

### First launch

HiDPI Toggle is ad-hoc signed and unnotarized. If macOS blocks the app, verify that it came from the [official releases](https://github.com/nipunyatawara-dev/HiDPI-Toggle/releases), then follow [Apple’s instructions for Open Anyway](https://support.apple.com/en-us/102445) in **System Settings → Privacy & Security**.

Click the sparkle TV icon in the menu bar and select a monitor to change its settings.

<a name="build"></a>

# Build & run

### Prerequisites

* macOS 14 (Sonoma) or later
* Apple Silicon Mac (M1, M2, M3, M4, or later) — Intel Macs are not supported
* Xcode Command Line Tools (Swift 6.2 or newer)

```bash
xcode-select --install   # if you have not already
```

### Steps

1. Clone the repository:

   ```bash
   git clone https://github.com/nipunyatawara-dev/HiDPI-Toggle.git
   cd HiDPI-Toggle
   ```

2. Build a release `.app` bundle:

   ```bash
   Scripts/package_app.sh release
   ```

3. Open the app:

   ```bash
   open HiDPIToggle.app
   ```

   The sparkle-TV icon appears in the menu bar. Connect an external monitor, click the icon, and choose the desired HiDPI, resolution, and refresh-rate settings.

### Debug build

```bash
Scripts/package_app.sh debug
open HiDPIToggle.app
```

### Build the DMG

The installer uses Python 3.11 or later and [dmgbuild](https://dmgbuild.readthedocs.io/). Run these commands from the project root.

```bash
python3 -m venv .build/installer-venv
source .build/installer-venv/bin/activate
python -m pip install dmgbuild==2.0.0
Scripts/create_dmg.sh release
```

The script rebuilds the app and verifies the disk image before placing it in `dist/`.

### App icon

When `Icon.icns` is missing, `Scripts/package_app.sh` generates it automatically
from `icon-src.png` and bundles it with the app. To regenerate it manually:

```bash
swift probe/icon_gen.swift icon-src.png Icon.iconset
iconutil --convert icns --output Icon.icns Icon.iconset
```

# Tech stack

| Layer | Technology |
| --- | --- |
| **Language** | Swift 6 |
| **UI** | SwiftUI and Observation inside an AppKit `NSStatusItem` popover |
| **Display APIs** | CoreGraphics + private CGS mode switching and IOKit DDC/CI bindings (`CGSPrivate` target) |
| **Login item** | ServiceManagement (`SMAppService`) |
| **Packaging** | SwiftPM + `Scripts/package_app.sh` (no `.xcodeproj`) |
| **Minimum OS** | macOS 14.0 |

<a name="limitations"></a>

# Limitations

* **External display controls** — the built-in Mac display participates only in desktop arrangement
* **Arrangement** — requires at least two active screens with mirroring turned off. The main display stays the same
* **Orientation** — available on supported external displays while mirroring is off
* **Private APIs** — CGS mode switching and MonitorPanel rotation use undocumented Apple APIs, so this app is not App Store–eligible (same situation as BetterDisplay for this feature)
* **Session persistence** — resolution, refresh-rate, and HiDPI changes last for the current session; quitting the app does not revert them
* **Hardware dependent** — available resolutions, refresh rates, and HiDPI variants depend on the monitor and connection; unsupported choices are not shown
* **DDC/CI dependent** — hardware brightness requires a monitor, cable, adapter, and input that pass DDC/CI commands; otherwise the app uses software dimming and the physical backlight stays unchanged
* **Ad-hoc signing** — the build script signs with an ad-hoc identity (`-`). For distribution outside your machine you may need to adjust signing or allow the app in **Privacy & Security**

<a name="contributing"></a>

# Contributing

Pull requests and issue reports are welcome.

1. Fork the repo and create a feature branch
2. Run the simulated display tests and package a release build:

   ```bash
   swift test
   Scripts/package_app.sh release
   codesign --verify --strict HiDPIToggle.app
   ```

3. Open a pull request with a clear description of what changed and why

---

<p align="center">
  <img src="./assets/icon.png" width="80" alt="HiDPI Toggle icon">
</p>
