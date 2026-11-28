# Changelog

## [0.1.0] - 2026-11-28

First version.

- Reads the Leica M11 film style from maker-note tag `0x0411` with exiftool.
- Applies Adobe Color, Vivid, Neutral or Monochrome per style; Monochrome High
  Contrast adds Contrast +30. Mapping is editable in `Config.lua`.
- Stores the style in a searchable **Leica Film Style** field.
- Debug report command for checking what Lightroom receives.
- macOS keyboard shortcut for the Apply command (default ⌃L), set from the
  **Set Up Keyboard Shortcut…** menu command or `scripts/set-shortcut.sh`.
- Tested with Lightroom Classic 16.0.1 and a Leica M11 (firmware 2.6.0).
