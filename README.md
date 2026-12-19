# Glance

A tiny macOS menu bar app for eye breaks. By default it follows the 20-20-20 rule: every 20 minutes, look at something 20 feet away for 20 seconds.

- When a break starts, a small black strip grows out of the notch with a countdown. No full-screen overlay, no focus stealing. Hover it to skip the break.
- Click the eye in the menu bar for the timer, pause / break now / start over, and settings (interval, break length, sounds and volume, open at login). Right-click it to quit.
- Pick a break sound from the ones built into macOS (Mac alert sounds and the Modern, Newer and Classic tones) or your own in ~/Library/Sounds. Choose one sound for when a break starts and another for when it ends; each has its own volume and previews when you pick it.
- Locking the screen or sleeping counts as a break: when you come back, a fresh cycle starts (can be turned off).

## Battery

Between breaks the app holds one timer, set for the next break, and does nothing else (0% CPU, no wake-ups). The countdown only ticks while the panel or the reminder is on screen, once per second.

## Build

Needs macOS 26 or later and Swift 6.2 (Command Line Tools are enough).

```bash
./scripts/build-app.sh            # builds build/Glance.app
./scripts/build-app.sh --install  # also copies it to /Applications and starts it
```

Try the reminder without waiting 20 minutes:

```bash
open build/Glance.app --args -demoFocusSeconds 5
```

The app is signed only for the Mac that built it, so build it yourself rather than copying the `.app` to another Mac.

## License

MIT, see [LICENSE](LICENSE).
