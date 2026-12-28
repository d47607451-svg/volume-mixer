# Volume Mixer for macOS

<img src="assets/AppIcon.png" alt="Volume Mixer icon" width="128">

**A small, native menu-bar mixer for individual app volumes on macOS.** Turn down a game while keeping your call or music audible. No subscription, account or cloud processing required.

[Download Volume Mixer 1.0](https://github.com/d47607451-svg/volume-mixer/releases) | [Development notes](docs/DEVELOPMENT.md) | [Changelog](CHANGELOG.md)

> **Version 1.0:** A cleaner interface with animated panel opening and sideways settings navigation. FaceTime volume reduction and mute have been confirmed by the user on their Mac. Device switching, other hardware and long-term call behavior still have the limitations described below.

## Features

- Adjust or mute individual audio applications independently (0-100%).
- See apps in a compact, rounded menu-bar panel with adjustable transparency.
- Open the panel with a soft animation from the menu-bar icon; move smoothly between the mixer and Settings.
- Choose whether to animate the interface, hide idle apps, or list playing apps first. macOS Reduce Motion is respected.
- Choose whether the mixer opens at launch, and whether to show volume percentages and the output device label.
- Keep system audio processes organized in a separate expandable **System** panel.
- Identify normal applications automatically, including FaceTime when active.
- Remember individual volume and mute settings, and optionally launch at login.
- Native Liquid Glass on macOS 26+; a blurred material fallback on macOS 15.
- Audio is processed locally in memory. No microphone access, saved recordings or network requests.

## Download and install

**Requirements:** macOS 15 or newer, Apple Silicon (M1 or later) for the supplied builds. The first release is mainly intended for built-in speakers. Some USB/Bluetooth outputs or protected audio may not work. Intel builds are not currently verified.

1. Visit [Releases](https://github.com/d47607451-svg/volume-mixer/releases) and download the latest `Volume-Mixer-*-macOS-arm64.dmg`.
2. Open the DMG. Drag **Volume Mixer** on the left into **Applications** on the right.
3. Open Volume Mixer from Applications and select the speaker icon in the menu bar.
4. Allow the macOS system audio permission when prompted. Play sound in an app and adjust its own slider.

The installer opens a small window with custom artwork, the app icon on the left, a directional arrow and Applications on the right.

A ZIP is also provided. Extract it and move the application to Applications. SHA-256 checksums are available with each release.

**Signing:** These builds are ad-hoc signed, not Developer ID signed or Apple-notarized. macOS may prevent a downloaded build from launching. For development, build locally from source. Do not disable system security protections. A notarized Developer ID build is needed for normal distribution. Permissions are controlled by macOS, and new ad-hoc builds can trigger another prompt.

## Privacy and audio behavior

Volume Mixer uses Core Audio process taps to adjust playback in memory. It does not record audio to disk, transmit audio, access microphones or change input volume. At 100%, direct playback is restored. On quit, the app removes audio routes and restores direct playback. Unsupported formats or routes are rejected; changing devices or processes may briefly interrupt playback. Audio routing may affect echo cancellation in calling apps, so real-world call quality is not yet guaranteed.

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
- **UserDefaults:** volume, mute, transparency, animation and app-visibility preferences.

The project's internal Swift package is named `Hlasitost` for compatibility. The product and visible UI are **Volume Mixer**, with **Volume** in the menu itself.

## Reporting issues

Please include your macOS version, Mac model, audio output type, the application affected and steps to reproduce. Do not include private logs, recordings, passwords or personal information. [Open an issue](https://github.com/d47607451-svg/volume-mixer/issues).

## References

- [Apple: Core Audio taps](https://developer.apple.com/documentation/coreaudio/capturing-system-audio-with-core-audio-taps)
- [Apple: Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)
- Visual inspiration: [awesome-liquid-glass](https://github.com/GetStream/awesome-liquid-glass), [liquid-bar](https://github.com/jbroma/liquid-bar). No code copied from these projects.
