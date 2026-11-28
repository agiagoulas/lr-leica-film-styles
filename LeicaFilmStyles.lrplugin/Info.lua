-- Copyright (C) 2026 Alexander Giagoulas
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
  Leica Film Styles — Lightroom Classic plug-in.

  Reads the in-camera film style that the Leica M11 stores in its maker notes
  (undocumented tag 0x0411) and applies a matching Adobe Raw profile.
]]

local menuItems = {
  { title = "Apply Leica Film Style to Selected Photos", file = "ApplyFilmStyle.lua" },
  { title = "Tag Leica Film Style Only (no develop change)", file = "TagFilmStyle.lua" },
  { title = "Write Debug Report for Selected Photo", file = "DebugReport.lua" },
  { title = "Set Up Keyboard Shortcut…", file = "SetUpShortcut.lua" },
}

return {
  LrSdkVersion = 10.0,
  LrSdkMinimumVersion = 6.0,

  LrToolkitIdentifier = "local.lrleicafilmstyles",
  LrPluginName = "Leica Film Styles",

  -- Library > Plug-in Extras
  LrLibraryMenuItems = menuItems,
  -- File > Plug-in Extras (also available in Develop)
  LrExportMenuItems = menuItems,

  LrMetadataProvider = "MetadataDefinition.lua",

  -- Shown in File > Plug-in Manager
  LrPluginInfoUrl = "https://github.com/agiagoulas/lr-leica-film-styles",
  LrPluginInfoProvider = "PluginInfoProvider.lua",

  VERSION = { major = 0, minor = 1, revision = 0 },
}
