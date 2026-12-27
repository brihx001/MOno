# MOno

A single-hand clock for macOS 14 and later, written in native Swift.

![The same time on the three dials: midnight on top, noon on top and 12 hours, with daylight, twilight and the moon phase](docs/screenshot.png)

The dial covers 24 hours, with midnight at the top and noon at the bottom. The
hand makes one turn per day; each tick is worth 15 minutes. Noon on top and a
classic 12-hour dial (10-minute ticks) are also available.

- Drag the clock to move it, pull its rim (or pinch) to resize it.
- Right-click: theme, window, size, Pomodoro, settings, quit.
- Hover: exact time.
- Settings: font, theme, background transparency, dial, hand style and color, sun
  and moon, window, open at login, language.
- Saved themes: keep your looks, and exchange them as JSON files.
- Pomodoro: an optional timer below the clock, see [below](#pomodoro).
- Click-through: the clock ignores the mouse. Open MOno again to get the settings back.
- Sun: the orange arc runs from sunrise to sunset, fading through twilight. On the
  12-hour dial it shows the next twelve hours. The place is the reference city
  of the time zone, or coordinates you enter ("48.11, -1.68"). Computed locally.
- Moon: current phase, below the 0.

## Illustrated themes

Twenty pictures drawn by the app itself, each with its own colors, font and hand.
Pick one in the Appearance tab of the settings, or from the right-click menu
(Theme > Illustrated).

![The twenty illustrated themes, from steampunk and sci-fi to zen and blueprint](docs/backdrops.png)

Font, hand and transparency can still be changed afterwards. Going back to a plain
theme brings back the ones you had before.

## Hands

Twenty styles, in the color of the theme or one of your choice.

![The twenty hand styles, from needle and baton to neon, comet, reticle and circuit](docs/hands.png)

## Pomodoro

![The Pomodoro block below the clock during a focus session, a break and a paused long break](docs/pomodoro.png)

Turn it on from the right-click menu (Pomodoro > Show below the clock) or from the
Pomodoro tab of the settings.

- The button on the left starts and pauses, the one on the right skips to the next
  phase. Reset is in the right-click menu and in the settings.
- The ring shows progress: hand color while you focus, green during breaks.
- Hover: time at which the current phase ends.
- By default: 25 minutes of focus, 5-minute breaks, and a 15-minute break after four
  sessions. Breaks start on their own, focus sessions wait for you.
- When a phase ends: one of the macOS sounds, and a notification if you turn it on.

A new duration applies from the next phase. A skipped focus session does not count
towards the long break. Quitting MOno or hiding the block resets the timer.

<img src="docs/settings-pomodoro.png" width="440" alt="The Pomodoro tab of the settings: controls, durations and what happens when a session ends">

## Languages

French, English, German, Spanish and Italian. The app follows the system language
(English if it is not translated); another one can be picked in the settings. To add
a language: create a `Packaging/Localization/xx.lproj` folder, add its code to
`CFBundleLocalizations` (Info.plist) and a case to `Language`.

## Installation

Download the zip from the [latest release](https://github.com/brihx001/MOno/releases/latest),
unzip it and move `MOno.app` to `/Applications`.

The app is ad-hoc signed, not notarized by Apple, so macOS quarantines the download. Remove the quarantine before the first launch:

```bash
xattr -dr com.apple.quarantine /Applications/MOno.app
```

## Building

macOS 14 or later, Swift 6.

```bash
./build.sh release
open MOno.app
```

## License

MIT, see [LICENSE](LICENSE).
