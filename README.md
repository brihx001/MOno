# MOno

A single-hand clock for macOS 14 and later, written in native Swift.

![The same time on the three dials: midnight on top, noon on top and 12 hours, with daylight, twilight and the moon phase](docs/screenshot.png)

The dial covers 24 hours, with midnight at the top and noon at the bottom. The
hand makes one turn per day; each tick is worth 15 minutes. Noon on top and a
classic 12-hour dial (10-minute ticks) are also available.

- Drag the clock to move it, pull its rim (or pinch) to resize it.
- Right-click: theme, window, size, settings, quit.
- Hover: exact time.
- Settings: font, theme, background transparency, dial, hand style and color, sun
  and moon, window, open at login, language.
- Saved themes: keep your looks, and exchange them as JSON files.
- Pomodoro (optional): a block below the clock with start, pause and skip. Durations,
  sessions before the long break, automatic start, sound and notification are in the settings.
- Click-through: the clock ignores the mouse. Open MOno again to get the settings back.
- Sun: the orange arc runs from sunrise to sunset, fading through twilight. On the
  12-hour dial it shows the next twelve hours. The place is the reference city
  of the time zone, or coordinates you enter ("48.11, -1.68"). Computed locally.
- Moon: current phase, below the 0.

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
