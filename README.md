<div align="center">
  <img src="assets/AppIcon.png" alt="Volume Mixer icon" width="116">
  <h1>Volume Mixer</h1>
  <p><strong>Every app. Its own volume.</strong></p>
  <p>A compact native macOS menu-bar mixer for music, calls, games and everything in between.</p>
  <p>
    <a href="https://github.com/d47607451-svg/volume-mixer/releases/download/v1.0.7/Volume-Mixer-1.0.7-macOS-arm64.dmg"><strong>Download for Mac · 1.0.7 Preview</strong></a>
    &nbsp;·&nbsp;
    <a href="https://github.com/d47607451-svg/volume-mixer/releases">All releases</a>
    &nbsp;·&nbsp;
    <a href="CHANGELOG.md">What's new</a>
    &nbsp;·&nbsp;
    <a href="https://github.com/d47607451-svg/volume-mixer/issues">Report an issue</a>
  </p>
  <img alt="macOS 15+" src="https://img.shields.io/badge/macOS-15%2B-263C56">
  <img alt="Apple silicon" src="https://img.shields.io/badge/Apple%20silicon-arm64-263C56">
  <img alt="Swift" src="https://img.shields.io/badge/Swift-native-F46A4E">
  <img alt="Preview" src="https://img.shields.io/badge/Status-preview-F2C780">
</div>

---

Turn down a game while keeping your call or music audible. No subscription, account or cloud processing required.

> **Preview build:** FaceTime attenuation and mute have been confirmed by the author on their Mac. Other devices, protected audio and long-term call behavior still require testing. Downloads are ad-hoc signed, not Apple-notarized.

## Features

- Adjust or mute individual audio applications independently (0–100%), with right-click presets for 25%, 50%, 75% and 100%.
- Find apps using the compact search field and optionally show which apps are actively playing.
- Restore saved app volumes through a confirmation in Settings.
- See apps in a compact, rounded menu-bar panel with adjustable transparency.
- Open the panel with a soft animation from the menu-bar icon; move smoothly between the mixer and Settings.
- Choose whether to animate the interface, hide idle apps, or list playing apps first. macOS Reduce Motion is respected.
- Choose whether the mixer opens at launch, and whether to show volume percentages and the output device label.
- Keep system audio processes organized in a separate expandable **System** panel.
- Identify normal applications automatically, including FaceTime when active.
- Group Safari playback, including WebKit helpers, under Safari; keep standalone web apps independent.
- Prevent duplicate mixer instances.
- Remember individual volume and mute settings, and optionally launch at login.
- Native Liquid Glass on macOS 26+; a blurred material fallback on macOS 15.
- Audio is processed locally in memory. No microphone access, saved recordings or network requests.

## Download and install

**Requirements:** macOS 15 or newer, Apple Silicon (M1 or later) for the supplied builds. The first release is mainly intended for built-in speakers. Some USB/Bluetooth outputs or protected audio may not work. Intel builds are not currently verified.

1. Visit [Releases](https://github.com/d47607451-svg/volume-mixer/releases) and download the latest `Volume-Mixer-*-macOS-arm64.dmg`.
2. Open the DMG. Drag **Volume Mixer** on the left into **Applications** on the right.
3. Open Volume Mixer from Applications and select the speaker icon in the menu bar.
4. Allow the macOS system audio permission when prompted. Play sound in an app and adjust its own slider.

The installer opens a compact, custom drag-and-drop window.

<p align="center"><img src="assets/installer-preview.png" alt="Illustrated preview of the drag-and-drop installer, with Volume Mixer on the left and Applications on the right" width="480"></p>

A ZIP is also provided. Extract it and move the application to Applications. SHA-256 checksums are available with each release.

**Signing:** These builds are ad-hoc signed, not Developer ID signed or Apple-notarized. macOS may prevent a downloaded build from launching. For development, build locally from source. Do not disable system security protections. A notarized Developer ID build is needed for normal distribution. Permissions are controlled by macOS, and new ad-hoc builds can trigger another prompt.

## Privacy and audio behavior

Volume Mixer uses Core Audio process taps to adjust playback in memory. It does not record audio to disk, transmit audio, access microphones or change input volume. At 100%, direct playback is restored. On quit, the app removes audio routes and restores direct playback. Unsupported formats or routes are rejected; changing devices or processes may briefly interrupt playback. Audio routing may affect echo cancellation in calling apps, so real-world call quality is not yet guaranteed. On macOS versions where the optional process-responsibility lookup is available, WebKit audio is attributed to its verified running app. If that lookup is unavailable, unknown helpers retain their existing System classification; the mixer never guesses that every WebKit process belongs to Safari. Protected streams may still be unsupported.

## Build from source

Requires Xcode 26+ (for the Liquid Glass SDK) and active command-line tools. Use the existing Swift Package in Xcode or run:

```bash
git clone https://github.com/d47607451-svg/volume-mixer.git
cd volume-mixer
swift test
bash build.sh
open 'dist/Volume Mixer.app'
```

To build the styled drag-and-drop DMG, install `dmgbuild` in a dedicated Python virtual environment:

```bash
python3 -m venv .venv-dmg
source .venv-dmg/bin/activate
python -m pip install dmgbuild==1.6.5
bash package-dmg.sh
```

The `dist/` folder contains the app, ZIP, DMG and `SHA256SUMS.txt`. An optional `SIGNING_IDENTITY` lets a developer provide a valid signing certificate. `--preview --show` renders sample apps without changing system audio or registering a login item.

## Architecture

- **SwiftUI + AppKit:** native menu-bar panel, sliders, UI and settings.
- **Core Audio:** process taps and a private aggregate device for volume attenuation.
- **Objective-C/C:** real-time PCM processing, bounded gain and short smooth transitions; no locks or allocations in the render callback.
- **UserDefaults:** volume, mute, transparency, animation, sorting, startup and display preferences.

The project's internal Swift package is named `Hlasitost` for compatibility. The product and visible UI are **Volume Mixer**, with **Volume** in the menu itself.

## Contributing

Found a bug or want to suggest a feature? Open an issue first and describe the desired behavior. Run `swift test` before proposing a change; please keep changes focused and avoid adding private account information.

## Reporting issues

Please include your macOS version, Mac model, audio output type, the application affected and steps to reproduce. Do not include private logs, recordings, passwords or personal information. [Open an issue](https://github.com/d47607451-svg/volume-mixer/issues).

## References

- [Apple: Core Audio taps](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps)
- [Apple: Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)
- Visual inspiration: [awesome-liquid-glass](https://github.com/GetStream/awesome-liquid-glass), [liquid-bar](https://github.com/jbroma/liquid-bar). No code copied from these projects.
