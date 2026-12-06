# Awesome Shot

A tiny macOS menu-bar app that makes the screenshots you already take better.
Press **⌘⇧3**, **⌘⇧4** or **⌘⇧5** as usual, and a banner grows out of the MacBook notch
(top centre on Macs without one) so you can **name the screenshot and choose where it goes** in a second.

[![Awesome Shot demo](docs/poster.jpg)](https://yashwanthkothakota9.github.io/awesome-shot/)

▶︎ [Watch the demo video](docs/demo.mp4) · [Website](https://yashwanthkothakota9.github.io/awesome-shot/)

## Features

- Works with Apple's own shortcuts: nothing new to learn
- Dynamic-Island-style banner from the notch, white in light mode and black in dark mode
- ✨ Smart names: reads the text in your screenshot on-device and suggests a name (uses Apple Intelligence when available)
- Click the thumbnail to see a big preview right inside the island
- Pick a folder in one click, press ↩ to save
- Copy to clipboard, delete, or keep as is (esc)
- Drag the thumbnail straight into any app
- Several screenshots in a row are queued
- Recent screenshots in the menu bar, launch at login, pause, settings
- Only reacts to real screenshots (macOS tags them), never to other images

## Install

1. Download `AwesomeShot.dmg` from the [Releases](../../releases) page and drag **Awesome Shot** to Applications.
2. The first time, right-click the app › **Open** (it isn't notarized yet).
3. Allow access to your screenshot folder when macOS asks.

Awesome Shot turns off macOS's floating screenshot thumbnail, because macOS only saves the
file after that thumbnail disappears (≈5 s). You can turn it back on in Settings.

Requires macOS 14 Sonoma or later.

## Build from source

```bash
brew install xcodegen create-dmg
xcodegen generate
open AwesomeShot.xcodeproj        # or: ./scripts/build_release.sh  → dist/AwesomeShot.dmg
```

## Privacy

Awesome Shot runs entirely on your Mac. It has no network access, no analytics, and only
reads files in your screenshot folder.

## License

MIT
