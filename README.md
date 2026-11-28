# lr-leica-film-styles

Lightroom Classic plugin that reads the film style from Leica M11 DNGs and
applies the matching Adobe profile automatically.

By Alexander Giagoulas · [giagoulas.com](https://www.giagoulas.com)

| Camera film style | Profile applied |
|---|---|
| Standard | Adobe Color |
| Vivid | Adobe Vivid |
| Natural | Adobe Neutral |
| Monochrome | Adobe Monochrome (B&W) |
| Monochrome High Contrast | Adobe Monochrome (B&W) + Contrast +30 |

Change the mapping in `Config.lua`, then reload the plugin.

> Not affiliated with or endorsed by Leica Camera AG or Adobe. "Leica" is used
> only to describe which cameras this works with.

## Install

1. Download the zip from the latest release on the Releases page and unzip it.
   Move `LeicaFilmStyles.lrplugin` somewhere permanent, for example
   `~/Library/Application Support/Adobe/Lightroom/Modules/`.
2. In Lightroom Classic, choose **File → Plug-in Manager → Add** and select the folder.
3. Requires exiftool (exiftool.org). It looks in `/usr/local/bin` and
   `/opt/homebrew/bin`, or in a `bin` folder inside the plugin.

## Use

Select photos, then **Library → Plug-in Extras** (or **File → Plug-in Extras**):

- **Apply Leica Film Style to Selected Photos:** sets the profile and B&W treatment,
  and fills the **Leica Film Style** field. Appears in History as
  "Leica Film Style: <style>".
- **Tag Leica Film Style Only:** fills the **Leica Film Style** field without
  changing develop settings.
- **Set Up Keyboard Shortcut…:** see below (macOS).
- **Write Debug Report for Selected Photo:** writes
  `~/Documents/LeicaFilmStyles-debug.txt`.

After importing, click **Previous Import** in the Catalog panel, select all, and run
**Apply Leica Film Style**. Lightroom gives plugins no way to run on import.

**Leica Film Style** is searchable: use it in the Library Filter (Metadata) or as a
Smart Collection rule (Other Metadata → Leica Film Style).

## Keyboard shortcut (macOS)

Lightroom plugins can't define shortcuts, but macOS can. Either:

- In Lightroom, choose **Plug-in Extras → Set Up Keyboard Shortcut…**, pick the
  keys (default ⌃L) and click **Save**, or
- run `scripts/set-shortcut.sh` (default `^l` = Control-L; `^` Control, `~` Option,
  `$` Shift, `@` Command, e.g. `scripts/set-shortcut.sh '@~f'`).

Then quit and reopen Lightroom. Pick a combination Lightroom doesn't already use.
To change or remove it, use **System Settings → Keyboard → Keyboard Shortcuts →
App Shortcuts → Adobe Lightroom Classic**. On Windows, use a tool such as the
Keyboard Tamer plug-in or AutoHotkey.

## What it changes

Only the profile, B&W/Color treatment, and any `extra` settings in `Config.lua`
(Contrast +30 for Monochrome High Contrast). Other edits are kept.

## How it works

The film style is the first number of undocumented maker-note tag `0x0411`
(1 Standard, 2 Vivid, 3 Natural, 4 Monochrome, 5 Monochrome High Contrast).
The plugin reads it with exiftool, loads the matching profile `.xmp` from the
Camera Raw Settings folders, and applies it with `photo:applyDevelopSettings`.
That method of setting a profile is not in Adobe's SDK documentation; it is
confirmed working in Lightroom Classic 16.0.1.

Tested with a Leica M11 on firmware 2.6.0. Other Leica bodies may store the
style differently.

## Development

```bash
luajit tests/run.lua
```

The tests cover the parts that don't need Lightroom. Two optional checks run
only when available: Adobe's installed profiles (macOS), and real DNGs placed in
`samples/`. That folder is git-ignored, so sample raws are never committed.

## Releasing

1. Update `VERSION` in `LeicaFilmStyles.lrplugin/Info.lua` and add a
   `## [x.y.z]` section to `CHANGELOG.md`.
2. Commit, then tag and push: `git tag v0.1.0 && git push origin v0.1.0`.

The Release workflow runs the tests, checks the tag matches `VERSION`, zips the
plugin and publishes a GitHub release with the changelog section as notes.

## License

Copyright (C) 2026 Alexander Giagoulas.

Licensed under the GNU General Public License v3.0 or later. See [LICENSE](LICENSE).
