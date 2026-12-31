# bwallpaper (FocusWall)

A minimal, native macOS & Android focus wallpaper and productivity workspace.

<p>
  <a href="https://bhushcodes.github.io/bwallpaperwebsite/" target="_blank" rel="noopener noreferrer">
    <img src="https://img.shields.io/badge/Website-bwallpaper-4285F4?style=for-the-badge&logo=googlechrome&logoColor=white" alt="Website" />
  </a>
  <a href="https://instagram.com/bhushverse" target="_blank" rel="noopener noreferrer">
    <img src="https://img.shields.io/badge/Instagram-%40bhushverse-E4405F?style=for-the-badge&logo=instagram&logoColor=white" alt="Instagram @bhushverse" />
  </a>
  <a href="https://github.com/bhushcodes/bwallpaper" target="_blank" rel="noopener noreferrer">
    <img src="https://img.shields.io/badge/GitHub-%40bhushcodes-181717?style=for-the-badge&logo=github&logoColor=white" alt="GitHub @bhushcodes" />
  </a>
  <a href="https://github.com/bhushcodes/bwallpapertab" target="_blank" rel="noopener noreferrer">
    <img src="https://img.shields.io/badge/Chrome%20Ext-bwallpapertab-4285F4?style=for-the-badge&logo=googlechrome&logoColor=white" alt="Chrome Extension bwallpapertab" />
  </a>
  <a href="https://onlychai.neocities.org/support?name=Bhushan%20Pawar&upi=7219678798%40yespop" target="_blank" rel="noopener noreferrer">
    <img src="https://img.shields.io/badge/Support-OnlyChai-FFDD00?style=for-the-badge&logo=buymeacoffee&logoColor=000000" alt="OnlyChai Support" />
  </a>
</p>

## Downloads & Releases

### Latest Releases

| Platform | Version | Download |
| --- | --- | --- |
| ![macOS](https://img.shields.io/badge/macOS%2014%2B-000000?style=flat-square&logo=apple&logoColor=white) | `v1.1.0` | [Download .dmg](https://github.com/bhushcodes/bwallpaper/releases/download/v1.1.0/bwallpaper-macos.dmg) |
| ![Android](https://img.shields.io/badge/Android%208%2B-3DDC84?style=flat-square&logo=android&logoColor=black) | `v1.1.0` | [Download .apk](https://github.com/bhushcodes/bwallpaper/releases/download/v1.1.0/bwallpaper-android.apk) |
| ![Chrome](https://img.shields.io/badge/Chrome%20Extension-4285F4?style=flat-square&logo=googlechrome&logoColor=white) | `v1.0.0` | [Download Extension (.zip)](https://github.com/bhushcodes/bwallpapertab/releases/latest/download/bwallpapertab.zip) · [Repo](https://github.com/bhushcodes/bwallpapertab) |

### Older Releases

| Platform | Version | Download |
| --- | --- | --- |
| ![macOS](https://img.shields.io/badge/macOS%2014%2B-000000?style=flat-square&logo=apple&logoColor=white) | `v1.0.0` | [Download .dmg](https://github.com/bhushcodes/bwallpaper/releases/download/v1.0.0/bwallpaper-macos.dmg) |
| ![Android](https://img.shields.io/badge/Android%208%2B-3DDC84?style=flat-square&logo=android&logoColor=black) | `v1.0.0` | [Download .apk](https://github.com/bhushcodes/bwallpaper/releases/download/v1.0.0/bwallpaper-android.apk) |

> **All Releases:** [github.com/bhushcodes/bwallpaper/releases](https://github.com/bhushcodes/bwallpaper/releases)

## Features

- **Desktop Wallpaper System**
  - Built-in minimal monochrome wallpapers + custom static wallpapers (JPG, PNG, HEIC, WebP, including 4K).
  - Live video wallpapers (MP4, MOV) using `AVQueuePlayer` + `AVPlayerLooper` + `AVPlayerLayer` for hardware-decoded looping.
  - Automatic playback pause when the desktop is occluded (`NSWindow.occlusionState`), during system/display sleep, or in Low Power Mode.
  - Folder import, sequential/random rotation, scaling (Fill / Fit / Crop), brightness, and dark overlay controls.
  - Multi-display support (`NSScreen.screens`) with automatic monitor connect/disconnect handling.
- **Floating Desktop Widgets**
  - Independently movable, transparent desktop widgets: **Pomodoro Timer**, **To-Do List** (resizable), **Digital Clock**, and **Focus Status**.
  - Dedicated top drag bar so dragging never interferes with buttons or text fields.
  - Per-widget visibility, opacity, always-on-top, and click-through mode.
  - Positions and sizes persist across restarts and clamp safely if an external monitor disconnects.
- **Pomodoro Focus Engine**
  - Timestamp-based countdown (`endDate`) that stays accurate when the app is minimized, closed, or the Mac sleeps.
  - Customizable focus, short break, and long break durations, session counter, and optional completion notifications.
- **Distraction Blocker**
  - Supports Apple's `FamilyControls` permission check when signed with the `com.apple.developer.family-controls` entitlement.
  - When system-level Screen Time enforcement is unavailable or denied, transparently runs **Focus Guard (Best-Effort Auto-Hide)** via `NSWorkspace.didActivateApplicationNotification` (zero polling) and never claims system-level enforcement when it is not active.

---

## Project Structure

```text
bwallpaper/
├── Package.swift
├── README.md
├── scripts/
│   └── build_app.sh
├── Sources/
│   ├── bwallpaperCore/          # Platform-independent models, persistence, and engines
│   │   ├── Models/
│   │   └── Services/
│   └── bwallpaper/              # macOS SwiftUI + AppKit UI, wallpaper & widget windows
│       ├── Views/
│       ├── Widgets/
│       └── Windows/
└── Tests/
    └── bwallpaperTests/         # Unit & integration tests
```

---

## Build & Installation

### Prerequisites
- macOS 14.0 or later
- Swift 5.9+ (Xcode or Xcode Command Line Tools)

### Run Tests
```bash
swift test --disable-sandbox
```

### Build Release `.app` Bundle
```bash
chmod +x scripts/build_app.sh
./scripts/build_app.sh
```
This builds the optimized release binary and packages `build/bwallpaper.app`. Move `build/bwallpaper.app` to `/Applications` to install.

---

## Permissions

1. **Notifications (Optional)**: Requested only if you enable Pomodoro completion notifications in Focus settings and run the packaged `.app` bundle.
2. **Screen Time / FamilyControls (Unavailable on Native macOS SDK)**: Apple's `FamilyControls.AuthorizationCenter` is explicitly marked unavailable on macOS in the macOS SDK. `bwallpaper` transparently uses **Focus Guard** (best-effort auto-hide of selected apps via `NSWorkspace.didActivateApplicationNotification`) and never claims system-level Screen Time enforcement.
3. **Launch at Login (Optional)**: Uses `SMAppService.mainApp` when running as a packaged `.app` bundle.

---

## Troubleshooting

- **Live wallpaper appears paused**: Check if a full-screen window is covering the desktop (occluded pause) or if macOS Low Power Mode is enabled. Both can be toggled in the **Wallpaper** section.
- **Selected wallpaper missing after moving files**: `bwallpaper` detects missing files on startup or selection, displays an error banner, and safely falls back to a built-in wallpaper.
- **Corrupted settings**: If `~/Library/Application Support/bwallpaper/settings.json` becomes unreadable, `bwallpaper` backs up the corrupted file with a `.corrupted.<timestamp>.json` suffix and resets to defaults.
- **External monitor disconnected**: Widget coordinates are automatically clamped to the active `NSScreen.visibleFrame` so no widget is lost off-screen.
