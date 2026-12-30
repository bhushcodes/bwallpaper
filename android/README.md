# bwallpaper for Android

Native **Android (API 26+)** Jetpack Compose application featuring:
- `FocusWallpaperService` (`WallpaperService` live wallpaper with visibility-paused rendering)
- Pomodoro timer with `ToneGenerator` sound cues
- To-Do checklist, Focus Intention, Quick Scratchpad, and Battery status
- `UsageStatsManager` daily app usage screen (with explicit `PACKAGE_USAGE_STATS` permission prompt)

## Build (Android Studio / Gradle)

Open `android/` in Android Studio or run:
```bash
cd android
./gradlew assembleRelease
```
