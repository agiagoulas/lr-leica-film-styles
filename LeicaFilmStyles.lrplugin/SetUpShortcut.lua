-- Copyright (C) 2026 Alexander Giagoulas
-- SPDX-License-Identifier: GPL-3.0-or-later

-- Menu command: assign a macOS keyboard shortcut to "Apply Leica Film Style".

local LrBinding = import "LrBinding"
local LrDialogs = import "LrDialogs"
local LrFunctionContext = import "LrFunctionContext"
local LrTasks = import "LrTasks"
local LrView = import "LrView"

local Shortcut = require "Shortcut"

if WIN_ENV then
  LrDialogs.message("Keyboard shortcuts aren't supported on Windows",
    "Lightroom plug-ins can't add shortcuts. On Windows, use a tool such as "
      .. "the Keyboard Tamer plug-in or AutoHotkey.", "info")
  return
end

LrFunctionContext.postAsyncTaskWithContext("Leica Film Styles shortcut", function(context)
  LrDialogs.attachErrorDialogToFunctionContext(context)

  local props = LrBinding.makePropertyTable(context)
  props.key = "l"
  props.ctrl = true
  props.opt = false
  props.shift = false
  props.cmd = false

  local f = LrView.osFactory()
  local bind = LrView.bind
  local contents = f:column {
    bind_to_object = props,
    spacing = f:control_spacing(),
    f:static_text {
      title = "Shortcut for \"" .. Shortcut.APPLY_TITLE .. "\":",
    },
    f:row {
      f:checkbox { title = "Control", value = bind "ctrl" },
      f:checkbox { title = "Option", value = bind "opt" },
      f:checkbox { title = "Shift", value = bind "shift" },
      f:checkbox { title = "Command", value = bind "cmd" },
      f:static_text { title = "Key:" },
      f:edit_field { value = bind "key", width_in_chars = 2 },
    },
    f:static_text {
      title = "Pick a combination Lightroom doesn't already use.\n"
        .. "Quit and reopen Lightroom afterwards for it to take effect.\n"
        .. "To remove it later: System Settings > Keyboard > Keyboard Shortcuts > App Shortcuts.",
      height_in_lines = 3,
    },
  }

  local result = LrDialogs.presentModalDialog {
    title = "Leica Film Styles: Keyboard Shortcut",
    contents = contents,
    actionVerb = "Save",
  }
  if result ~= "ok" then return end

  local spec, err = Shortcut.buildSpec(props)
  if not spec then
    LrDialogs.message("Shortcut not saved", err, "warning")
    return
  end

  local rc = LrTasks.execute(Shortcut.command(spec))
  if rc == 0 then
    LrDialogs.message("Shortcut " .. Shortcut.describe(spec) .. " saved",
      "Quit and reopen Lightroom Classic, then press " .. Shortcut.describe(spec)
        .. " to apply film styles to the selected photos.", "info")
  else
    LrDialogs.message("Shortcut not saved",
      "The macOS \"defaults\" command failed (exit code " .. tostring(rc) .. ").", "critical")
  end
end)
