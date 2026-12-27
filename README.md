# PlasmaWallShift Advanced

WallShift Advanced is a KDE Plasma 6 plugin for rotating local image and video wallpapers with editable animated transitions. It is an experimental fork of [PlasmaWallShift](https://github.com/luwisp/PlasmaWallShift).

[简体中文说明](README.zh-CN.md)

## 0.5.0 controls

The desktop menu supports history, pause, favorites, copying the path and locating the file in Dolphin. History (up to 50 distinct paths), favorites and random-cycle paths are stored in Plasma configuration. File actions wait for a confirmed media selection.

Run `wallshift --help` for commands. Try `wallshift current`, `wallshift previous --screen DP-1`, `wallshift pause`, or `wallshift resume`. The controller needs python-dbus, python-gobject and Plasma's workspace D-Bus QML module. The KDE Store package excludes companion tools. Use `wallshift sync /absolute/path.jpg` for a shared image, or `wallshift spread` to distribute different files across identical playlists. Panorama is opt-in per display for still images.

Optional accent extraction changes the desktop-wide accent color. The optional executable hook at `~/.config/wallshift/on-change` receives the media path and display name. Both features default to off. Only enable hooks you trust.

Run `make integration` for Qt, D-Bus and FFmpeg tests, and `make release-check` to validate the distributable archive.

## Features

- Multiple local wallpaper folders, one folder per line.
- Rotation order: name, modified time, or random non-repeating cycle.
- Configurable rotation interval.
- Plasma image positioning modes.
- Animated transitions include fade, dissolve, wipe, wave, grow, outer, stripes, pixelate, iris bloom, portal, liquid, ripple, glass, Gaussian blur, zoom blur, Voronoi, noise dissolve, chromatic aberration, slide and ink. Copy or import animation presets as JSON.
- Linear, quadratic, cubic, quartic, quintic, sine, exponential, circular and custom cubic Bézier timing curves.
- Interactive Bézier curve editor with overshoot support and live playback.
- Per-effect controls for origin, softness, wave shape, stripe count, pixel size, iris opening and portal twist.
- Centered, random, custom or global mouse-cursor origins for radial transitions. Cursor origin uses `kdotool` on KDE Wayland.
- Configurable random-effect pool.
- Double-buffered media loading and latest-request queuing during active transitions.
- Opt-in experimental local MP4, M4V, WebM, MKV and MOV playback with adjustable speed, clip range, play count, optional audio (muted by default), window and battery pause controls, first-frame preloading and frozen-frame Shader transitions. Video scanning is disabled by default.
- `wallshift-next` command for reliable KDE global-shortcut integration on Wayland.

![WallShift Advanced settings with the extended Bézier editor](screenshots/settings-en.png)

## Install

Requirements: KDE Plasma 6 and Qt 6.4 or newer. Experimental video playback additionally requires Qt Multimedia and system codecs (`qt6-multimedia` and a suitable FFmpeg/GStreamer backend on most distributions). Cached video covers use the system thumbnail service (`ffmpegthumbs` on many distributions) and safely fall back to a video icon. The optional global mouse-cursor origin requires [`kdotool`](https://github.com/jinliu/kdotool); without it, that mode safely falls back to the center of the screen.

```sh
kpackagetool6 --type Plasma/Wallpaper --install io.github.asikeida.wallshiftadvanced
```

For updates:

```sh
kpackagetool6 --type Plasma/Wallpaper --upgrade io.github.asikeida.wallshiftadvanced
```

To build the same installable archive used for a KDE Store or GitHub release:

```sh
make dist
```

## Arch Linux local package

The included `PKGBUILD` packages the current checkout so pacman can track the installed files:

```sh
makepkg -si
```

If a user-local copy was installed with `kpackagetool6`, remove it before installing the pacman package because user-local Plasma packages override `/usr/share` packages.

The Advanced fork uses the independent plugin ID `io.github.asikeida.wallshiftadvanced`, so it can coexist with the original `org.wallshift.wallpaper`. See `tools/migrate-config.py --help` to copy existing WallShift settings to the new ID.

To copy the original plugin's settings and activate Advanced on the same desktops:

```sh
systemctl --user stop plasma-plasmashell.service
python3 tools/migrate-config.py --activate
systemctl --user start plasma-plasmashell.service
```

The migration tool creates a timestamped backup of Plasma's desktop configuration before writing it.

## Global shortcut

`make install`, `make upgrade`, and the Arch package install the `wallshift-next` helper. It advances every desktop currently using WallShift Advanced while leaving other wallpaper plugins unchanged. Source installs also enable the bundled KWin shortcut bridge; Arch package users can enable **WallShift Advanced Shortcut** under **System Settings → Window Management → KWin Scripts**. KDE Store installs contain only the wallpaper plugin and do not install the optional global-shortcut companion.

The KWin action defaults to `Meta+F5`. KDE normally assigns that key to **Move Mouse to Focus**, so clear the old binding first and then assign `Meta+F5` to **WallShift Advanced — Next Wallpaper** under **System Settings → Keyboard → Shortcuts → KWin**. Using the System Settings page is more reliable on Wayland than editing `kglobalshortcutsrc` directly.

## Build shaders

Shader sources are compiled with Qt Shader Tools:

```sh
make shaders
```

## Credits and license

This fork keeps the original [PlasmaWallShift](https://github.com/luwisp/PlasmaWallShift) work and adapts transition and curve-editor ideas from the GPL-3.0-or-later [Clavis](https://github.com/StatIndet/quickshell) implementation. The project is licensed under GPL-3.0-or-later; see `LICENSE`.
