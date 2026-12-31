# ARK-E v3.0.0

Release date: 2026-12-19

ARK-E is a private, local-first memory archive. Version 3.0.0 brings the redesigned desktop interface, full translation coverage, a consistent About screen across all three clients, and fresh builds for Windows, web, and Android.

## Downloads

| Platform | File | Notes |
|----------|------|-------|
| Windows | `ArkE-Setup-3.0.0.exe` | Installer for ARK-E Desktop 3.0.0 |
| Windows (MSI) | `ArkE-3.0.0.msi` | MSI installer for ARK-E Desktop 3.0.0 |
| Windows (portable) | `ArkE.exe` | Standalone executable, no install needed |
| Android | `arke-mobile-3.0.0.apk` | Universal release APK, debug-signed for testing |
| Web | `arke-web-3.0.0.zip` | Static site build, upload to any static host |

## Highlights

### Desktop

- New single-window interface painted with Win32 and GDI+. Add/Edit, Memory view, Gift, Theme Studio, Options, About, and Confirm are in-app overlays, not separate windows.
- Modern typography, rounded panels, glass top bar, slide-in menu, custom inputs, chips, toggles, and animations.
- 3D memory constellation kept: glowing orbs, mood arcs, orbit, zoom, hover preview, and cards view.
- Every visible string now uses translations in all 9 languages, including tray menu items and validation messages.
- Old native dialog code removed. Only the gift card renderer remains in `win32/gift_render.hpp`.
- About overlay rewritten with attribution, report email, and repository link.
- Version 3.0.0 in the app, executable version info, and installer.

### Web

- About modal rewritten with attribution, report email, repository link, and version 3.0.0.
- All 9 locale files updated with matching keys and placeholders.
- Rebuilt static site.

### Mobile

- About sheet rewritten with attribution, report email, repository link, and version 3.0.0.
- All 9 translation files updated.
- Version 3.0.0 (version code 3). Rebuilt release APK.

### All repositories

- New README with screenshots and links to the other two clients.
- Bug report and feature request issue templates, plus a pull request template.
- About text in all clients:

  Developed by Mohsen Jafari (mh3n.com) at Dahgan (dahgan.com), with brand identity by Parsegan (parsegan.com).

  Found a bug or an issue? Email report@mh3n.com or open an issue on the GitHub repository. You can use the bug report template, or simply describe the problem in your own words.

## Compatibility

- Archive format is compatible across desktop, web, and mobile.
- Windows 10 and 11 (x64), modern browsers, Android.
- 9 languages, 34 theme presets.

## Checks

- Desktop built with MinGW g++ 13.2.0 and NSIS and WiX Toolset 3.14.
- Web built with Vite 7.2; locale and theme tests pass (4/4).
- Mobile built with Flutter 3.44.1; `flutter analyze` reports info-level deprecation notices only.

## Credits

Developed by Mohsen Jafari (https://mh3n.com) at Dahgan (https://dahgan.com), with brand identity by Parsegan (https://parsegan.com).
