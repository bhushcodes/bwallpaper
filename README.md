# bwallpaper (FocusWall)

A minimal, native macOS & Android focus wallpaper and productivity workspace.

<p>
  <a href="https://bhushcodes.github.io/bwallpaperwebsite/">
    <img src="https://img.shields.io/badge/Website-bwallpaper-111215?style=for-the-badge&logo=googlechrome&logoColor=white" alt="Website" />
  </a>
  <a href="https://instagram.com/bhusverse">
    <img src="https://img.shields.io/badge/Instagram-%40bhusverse-111215?style=for-the-badge&logo=instagram&logoColor=white" alt="Instagram @bhusverse" />
  </a>
  <a href="https://github.com/bhushcodes/bwallpaper">
    <img src="https://img.shields.io/badge/GitHub-%40bhushcodes-111215?style=for-the-badge&logo=github&logoColor=white" alt="GitHub @bhushcodes" />
  </a>
  <a href="https://onlychai.neocities.org/support?name=Bhushan%20Pawar&upi=7219678798%40yespop">
    <img src="https://img.shields.io/badge/Support-OnlyChai-111215?style=for-the-badge&logo=buymeacoffee&logoColor=white" alt="OnlyChai Support" />
  </a>
</p>

- **Website:** https://bhushcodes.github.io/bwallpaperwebsite/
- **Instagram:** [@bhusverse](https://instagram.com/bhusverse)
- **GitHub:** [@bhushcodes](https://github.com/bhushcodes)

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
