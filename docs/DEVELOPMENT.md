# Development and maintenance

## Project structure
- `Sources/Hlasitost/HlasitostApp.swift`: AppKit menu bar and transparent panel.
- `MixerView.swift`: SwiftUI mixer, System submenu, settings and sliders.
- `AudioModel.swift`: process discovery, routing, preference persistence and login item.
- `ProcessIdentity.swift`: system-process classification and readable names.
- `Sources/AudioBridge`: Core Audio process taps and in-memory PCM processing.
- `Tests/AudioBridgeTests`: automated tests for the audio core.
- `Info.plist`, `build.sh`, `package-dmg.sh`: app bundle, signing and packaging.
- `assets/`, `scripts/`: original icon, installer artwork, reproducible artwork and DMG layout.

## Release checklist
1. Run `swift test`, `bash build.sh` and `bash package-dmg.sh` in the documented environment.
2. Verify SHA-256, the app signature and mounted DMG contents, including the Applications shortcut.
3. Use `--preview --show` to inspect the panel without altering system audio. Check rounded corners, transparency, the System submenu and persistence.
4. With user consent and outside a live call, test two independent non-sensitive audio sources, per-app attenuation, mute, restoring 100% and quitting.
5. Test system audio permission persistence on the same build, login from Applications, switching output devices, sleep/wake and a controlled FaceTime call. Record actual results; do not mark untested cases as passing.
6. Build a new version/tag for new changes. Do not replace historical releases.

## Security and distribution
Audio is processed locally in memory, without transmission, microphone access or saved recordings. Requesting system audio permission is not proof of authorization. Respect macOS protections. A stable Developer ID signing identity, notarization and verification on a second Mac are needed for general distribution. Preserve the existing bundle identifier when updating.

## UI behavior

Panel presentation is separate from audio routing. `PanelPresentation` drives opacity and scale around the menu-bar anchor. A cancellable close task prevents a stale close from hiding a rapidly reopened panel. Settings use directional transitions inside the same glass card; System remains a separate side card. Both animation preferences and macOS Reduce Motion suppress motion. Display filtering changes only the derived app lists, never the active audio routes or stored gains.

New appearance preferences keep the existing bundle identifier and defaults domain. Preview mode does not write these preferences or register a login item.

## Current validation
Six PCM tests pass, and nine classification checks were run independently in the previous preview. The original panel and System submenu were visually verified. The English 0.1.1 preview builds; all six PCM tests pass. The styled DMG was mounted and its Applications symlink, icon positions, app signature and checksums were verified. Real FaceTime/Roblox attenuation, permission persistence and installation on another Mac remain unconfirmed.


### Version 1.0

The user reports that FaceTime attenuation and mute work on their Mac. This is user validation of the previous audio engine, which 1.0 leaves unchanged; it does not establish compatibility with every app, echo-cancellation behavior or every output device. Version 1.0 adds interface presentation and preferences. Recheck opening/closing, fast reopening, both navigation directions, System expansion and animation/filter toggles on the final build. Automated PCM tests and installer checks remain part of release validation.

Final 1.0 verification: six PCM tests pass; the final interface was opened in normal mode, Settings showed version 1.0.0, Esc closed the panel and reopening restored it. Settings navigation, System expansion and animation/filter toggles were inspected in preview without changing playback. The release DMG mounted successfully with Volume Mixer.app 1.0.0 and the /Applications symlink; signature verification and both archive checksums passed. Extended sleep/wake, other hardware and permission-persistence tests are still outstanding.
