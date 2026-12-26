# MOno

A single-hand clock for macOS 14 and later, written in native Swift.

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

## Build

Run `./build.sh release`, then open `MOno.app`.
