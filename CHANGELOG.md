# Changelog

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
