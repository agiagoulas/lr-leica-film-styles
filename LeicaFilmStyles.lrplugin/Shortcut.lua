-- Copyright (C) 2026 Alexander Giagoulas
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
  macOS keyboard shortcut for the Apply command (pure Lua, no Lightroom imports).

  Lightroom plug-ins can't define shortcuts, but macOS can assign one to any
  menu item by its exact title ("App Shortcuts"). Lightroom indents plug-in
  menu items with three spaces, so the title must include them.
]]

local M = {}

M.BUNDLE_ID = "com.adobe.LightroomClassicCC7"
M.APPLY_TITLE = "Apply Leica Film Style to Selected Photos" -- must match Info.lua
M.MENU_PREFIX = "   "
M.DEFAULT = "^l" -- Control-L

-- Order used by macOS when displaying shortcuts.
local MODIFIERS = {
  { key = "ctrl",  code = "^", symbol = "⌃" },
  { key = "opt",   code = "~", symbol = "⌥" },
  { key = "shift", code = "$", symbol = "⇧" },
  { key = "cmd",   code = "@", symbol = "⌘" },
}

--- opts = { key = "l", ctrl = true, opt = false, shift = false, cmd = false }
--- Returns the macOS key-equivalent string (e.g. "^l") or nil, errorMessage.
function M.buildSpec(opts)
  local key = ((opts.key or ""):gsub("%s", "")):lower()
  if not key:match("^[%a%d]$") then
    return nil, "Enter a single letter or digit as the key."
  end
  local mods = ""
  for _, m in ipairs(MODIFIERS) do
    if opts[m.key] then mods = mods .. m.code end
  end
  if mods == "" then
    return nil, "Choose at least one modifier key (Control, Option, Shift or Command)."
  end
  return mods .. key
end

function M.isValidSpec(spec)
  return type(spec) == "string" and spec:match("^[%^~%$@]+[%a%d]$") ~= nil
end

--- "^~l" -> "⌃⌥L"
function M.describe(spec)
  local out = ""
  for _, m in ipairs(MODIFIERS) do
    if spec:find(m.code, 1, true) then out = out .. m.symbol end
  end
  return out .. spec:sub(-1):upper()
end

--- Shell command that saves the shortcut. Single quotes keep ^ $ ~ literal;
--- the spec is validated so it can't contain a quote.
function M.command(spec)
  assert(M.isValidSpec(spec), "invalid shortcut")
  return string.format("defaults write %s NSUserKeyEquivalents -dict-add '%s%s' '%s'",
    M.BUNDLE_ID, M.MENU_PREFIX, M.APPLY_TITLE, spec)
end

return M
