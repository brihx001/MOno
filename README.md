# MOno

A single-hand clock for macOS 14 and later, written in native Swift.

![MOno in the light, dark and custom themes, with the daylight arc and the moon phase](docs/screenshot.png)

The dial covers 24 hours, with midnight at the top and noon at the bottom. The
hand makes one turn per day; each tick is worth 15 minutes.

- Drag the clock to move it, pull its rim (or pinch) to resize it.
- Right-click: theme, window, size, settings, quit.
- Hover: exact time.
- Settings: font, theme, background transparency, hand style and color, sun and
  moon, window, language.
- Sun: the orange arc runs from sunrise to sunset. The place is the reference city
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
