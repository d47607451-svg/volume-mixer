# Changelog

## 1.0.8 — preview (2026-12-29)

- Group Safari WebKit audio helpers into Safari instead of System.
- Identify standalone web apps independently; never merge unrelated WebKit audio into Safari.
- Safely fall back to existing classification if macOS cannot establish ownership.

## 1.0.7 — preview (2026-12-29)

- Prevent a second mixer process from opening duplicate menu-bar items or audio routes.
- Release the instance lock when the app exits, including after an unexpected termination.

## 1.0.6 — preview (2026-12-29)

- Find an app with the compact search field; each fresh opening clears the search.
- Recognize active audio with an optional playing indicator.
- Right-click an app for 25%, 50%, 75%, and 100% presets or mute.
- Restore all saved app volumes with a deliberate confirmation in Settings.
- Redesign the installer artwork and add model-level regression tests.

## 1.0.5 — local candidate (2026-12-29)

- Remove the decorative icon from the System side-panel heading.
- Add persistent settings for launching with the mixer open, playing apps first, visible percentages, and the output device label.
- Keep preview login controls isolated from the real login registration.

## 1.0.4 — local candidate (2026-12-29)

- Give the Quit button a subtle red destructive-action color.

## 1.0.3 — local candidate (2026-12-29)

- Start each menu-bar opening with Volume only, resetting any subpanel.
- Use an independent fixed-size native side panel to avoid moving the main card while the submenu opens.
- Align the System header with its source row, keeping it on screen.

## 1.0.2 — local candidate (2026-12-29)

- Keep the mixer visible while Settings or System opens as a matching right-side panel.
- Add a top-left zoom reveal at fixed native-window dimensions; respect Reduce Motion and the Animations setting.
- Make slider thumbs react to press and drag direction, then settle smoothly on release.

## 1.0.1 — local candidate (2026-12-29)

- Replace glass scaling and shifting page geometry with composited window fade and lightweight content transitions.
- Coalesce panel resizing and keep synchronous audio discovery out of the open action.
- Cache unchanged app icons and only publish changed process lists, preserving audio routing and settings.

## 1.0.0 (2026-12-29)

- Soft spring opening from the menu-bar icon, with a matching closing animation and safe rapid reopening.
- Sideways transitions between the mixer and Settings, plus animated System submenu changes.
- Cleaner header: only Volume, without the decorative speaker icon.
- Organized General, Appearance and Audio access settings.
- Added remembered Animations and Only playing apps options; hiding apps never changes their saved volumes or audio routes.
- Respects the macOS Reduce Motion preference.
- Shows the version from the app bundle instead of a hard-coded beta label.
- User-confirmed FaceTime attenuation and mute on their Mac; the audio engine is unchanged in this release.
- Still ad-hoc signed and not Apple-notarized. See README for distribution and hardware limitations.


## 0.1.1 — experimental preview (2026-12-28)

- Renamed the product to Volume Mixer; the compact menu still says Volume.
- Translated the interface, permission messages and documentation into English.
- Added an original application icon and a styled drag-and-drop DMG with a compact window and Applications shortcut.
- Preserved the existing bundle identifier, menu size and audio behavior.

## 0.1.0 — experimental preview (2026-12-28)

- Native SwiftUI / AppKit menu-bar volume mixer with per-process Core Audio routing.
- Compact rounded transparent panel, adjustable opacity and remembered volume/mute preferences.
- Automatically identified app names, FaceTime grouping and expandable System side panel.
- First-launch system-audio permission request and manual retry button.
- Apple Silicon app bundle, ZIP and drag-and-drop DMG packaging.
- Six automated PCM tests; nine classification assertions were also checked independently.
- Not a stable or notarized release. Real-world call mixing, permissions after relaunch and device switching still need validation.
