-- Copyright (C) 2026 Alexander Giagoulas
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
  Edit this file to change which profile each Leica film style gets.
  Reload the plug-in afterwards (File > Plug-in Manager > Reload Plug-in).

  look      Name of an Adobe Raw / custom profile. The plug-in looks for
            "<look>.xmp" in the Camera Raw Settings folders (user folder first,
            then the system folder). You can also give a full path to a
            profile .xmp file.
  grayscale true to switch the photo to Black & White treatment.
  extra     Optional extra develop settings, e.g. { Contrast2012 = 30 }.
            These overwrite the photo's current value for that slider.
]]

return {
  -- Value of maker-note tag 0x0411 (first number) -> style.
  -- Mapping confirmed by test shots and by a comment in exiftool's source.
  styles = {
    [1] = { name = "Standard",                 look = "Adobe Color",      grayscale = false },
    [2] = { name = "Vivid",                    look = "Adobe Vivid",      grayscale = false },
    [3] = { name = "Natural",                  look = "Adobe Neutral",    grayscale = false },
    [4] = { name = "Monochrome",               look = "Adobe Monochrome", grayscale = true },
    [5] = { name = "Monochrome High Contrast", look = "Adobe Monochrome", grayscale = true,
            extra = { Contrast2012 = 30 } },
  },

  -- Only photos whose Make contains this text are changed.
  makeMustContain = "Leica",

  -- exiftool locations tried in order. A copy placed in the plug-in's "bin"
  -- folder (bin/exiftool on macOS, bin/exiftool.exe on Windows) wins.
  exiftoolMac = { "/usr/local/bin/exiftool", "/opt/homebrew/bin/exiftool" },
  exiftoolWin = { "C:\\Windows\\exiftool.exe", "C:\\Program Files\\ExifTool\\exiftool.exe" },
}
