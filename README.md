# Glance

A tiny macOS menu bar app for eye breaks. By default it follows the 20-20-20 rule: every 20 minutes, look at something 20 feet away for 20 seconds.

- When a break starts, a small black strip grows out of the notch with a countdown. No full-screen overlay, no focus stealing. Hover it to skip the break.
- Click the eye in the menu bar for the timer, pause / break now / start over, and settings (interval, break length, sounds and volume, open at login). Right-click it to quit.
- Pick a break sound from the ones built into macOS (Mac alert sounds and the Modern, Newer and Classic tones) or your own in ~/Library/Sounds. Choose one sound for when a break starts and another for when it ends; each has its own volume and previews when you pick it.
- Choose what a break does while the camera is in use, the microphone is in use, or audio or video is playing: reminder and sound, reminder only, sound only, or nothing (the break waits until it's over). By default calls, dictation and videos get a silent reminder.
- Add apps with their own choice. While one of them is open, it overrides the camera, microphone and playback settings.
- Locking the screen or sleeping counts as a break: when you come back, a fresh cycle starts (can be turned off).

## Install

Needs macOS 26 or later (Apple silicon or Intel).

1. Download `Glance-x.y.z.zip` from [Releases](https://github.com/schvffler/glance/releases/latest), unzip it and move **Glance** to Applications.
2. Open it. macOS says it can't check the app, because Glance isn't signed with a paid Apple developer certificate. Click **Done**.
3. Open **System Settings → Privacy & Security**, scroll down, click **Open Anyway** next to Glance, and confirm.

You only do this once. Or, in Terminal: `xattr -dr com.apple.quarantine /Applications/Glance.app`

## Battery

Between breaks the app holds one timer, set for the next break, and does nothing else (0% CPU, no wake-ups). The countdown only ticks while the panel or the reminder is on screen, once per second.

## Build

Needs macOS 26 or later and Swift 6.2 (Command Line Tools are enough).

```bash
./scripts/build-app.sh            # builds build/Glance.app
./scripts/build-app.sh --install  # also copies it to /Applications and starts it
```

To make a release zip: `./scripts/release.sh 0.3.0` (output in `build/release`).

Try the reminder without waiting 20 minutes:

```bash
open build/Glance.app --args -demoFocusSeconds 5
```

## License

MIT, see [LICENSE](LICENSE).
