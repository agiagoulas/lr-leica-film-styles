-- Copyright (C) 2026 Alexander Giagoulas
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
  Lightroom-side logic: find exiftool, read the style tag for the selected
  photos, resolve the profiles and apply them.
]]

local LrApplication = import "LrApplication"
local LrDialogs = import "LrDialogs"
local LrFileUtils = import "LrFileUtils"
local LrFunctionContext = import "LrFunctionContext"
local LrPathUtils = import "LrPathUtils"
local LrProgressScope = import "LrProgressScope"
local LrShell = import "LrShell"
local LrTasks = import "LrTasks"

local Core = require "LeicaCore"
local Config = require "Config"

local M = {}

local TITLE = "Leica Film Styles"
local TAG = "Panasonic_Leica9_0x0411" -- exiftool's name for the unknown tag
local EXIF_CHUNK = 400                -- files per exiftool call
local APPLY_CHUNK = 50                -- photos per catalog write

----------------------------------------------------------------------------
-- exiftool
----------------------------------------------------------------------------

local function findExiftool()
  local bundled = LrPathUtils.child(LrPathUtils.child(_PLUGIN.path, "bin"),
                                    WIN_ENV and "exiftool.exe" or "exiftool")
  if LrFileUtils.exists(bundled) == "file" then return bundled end
  for _, p in ipairs(WIN_ENV and Config.exiftoolWin or Config.exiftoolMac) do
    if LrFileUtils.exists(p) == "file" then return p end
  end
  return nil
end

local function q(s) return '"' .. s .. '"' end

local function tempPath(suffix)
  local name = string.format("leicafilmstyles_%d_%d%s", os.time(), math.random(100000, 999999), suffix)
  return LrPathUtils.child(LrPathUtils.getStandardFilePath("temp"), name)
end

-- Returns { [normPath] = info } for the given absolute paths.
local function readTagsChunk(exe, paths)
  local argfile, outfile = tempPath("_args.txt"), tempPath("_out.txt")

  local f = assert(io.open(argfile, "wb"))
  f:write(table.concat(paths, "\n"), "\n")
  f:close()

  local cmd = q(exe) .. " -T -u -fast -Directory -FileName -" .. TAG .. " -Make -Model"
  if WIN_ENV then cmd = cmd .. " -charset filename=utf8" end
  cmd = cmd .. " -@ " .. q(argfile) .. " > " .. q(outfile)
  if WIN_ENV then cmd = q(cmd) end -- cmd.exe /c needs the whole line quoted

  LrTasks.execute(cmd) -- non-zero exit just means some file had an error

  local text = ""
  local o = io.open(outfile, "rb")
  if o then text = o:read("*a") or ""; o:close() end
  LrFileUtils.delete(argfile)
  LrFileUtils.delete(outfile)

  return Core.parseExiftoolOutput(text, WIN_ENV)
end

local function readTags(exe, paths, progress)
  local all = {}
  for i = 1, #paths, EXIF_CHUNK do
    if progress and progress:isCanceled() then break end
    local chunk = {}
    for j = i, math.min(i + EXIF_CHUNK - 1, #paths) do chunk[#chunk + 1] = paths[j] end
    for k, v in pairs(readTagsChunk(exe, chunk)) do all[k] = v end
  end
  return all
end

----------------------------------------------------------------------------
-- Profiles
----------------------------------------------------------------------------

local function profileRoots()
  if WIN_ENV then
    local roots = {}
    local appdata = os.getenv("APPDATA")
    if appdata then roots[#roots + 1] = appdata .. "\\Adobe\\CameraRaw\\Settings" end
    roots[#roots + 1] = "C:\\ProgramData\\Adobe\\CameraRaw\\Settings"
    return roots
  end
  local home = LrPathUtils.getStandardFilePath("home")
  return {
    home .. "/Library/Application Support/Adobe/CameraRaw/Settings",
    "/Library/Application Support/Adobe/CameraRaw/Settings",
  }
end

local lookCache = {}

-- Returns look, sourceFile or nil, errorMessage.
local function resolveLook(name)
  if lookCache[name] then return lookCache[name].look, lookCache[name].file end

  local candidates = {}
  if (name:find("/") or name:find("\\")) then
    candidates[1] = name
  else
    local wanted = name .. ".xmp"
    for _, root in ipairs(profileRoots()) do
      if LrFileUtils.exists(root) == "directory" then
        for file in LrFileUtils.recursiveFiles(root) do
          if LrPathUtils.leafName(file) == wanted then candidates[#candidates + 1] = file end
        end
      end
    end
  end

  local lastErr = "no file named \"" .. name .. ".xmp\" in the Camera Raw Settings folders"
  for _, file in ipairs(candidates) do
    local text = LrFileUtils.readFile(file)
    local look, err = Core.parseProfileXmp(text)
    if look then
      lookCache[name] = { look = look, file = file }
      return look, file
    end
    lastErr = file .. ": " .. tostring(err)
  end
  return nil, lastErr
end

----------------------------------------------------------------------------
-- Shared: classify the selected photos
----------------------------------------------------------------------------

-- Returns jobs = { { photo=, style=, code= } ... }, counts table.
local function classify(catalog, photos, exe, progress)
  local counts = { notRaw = 0, noTag = 0, notLeica = 0, unknownCode = 0 }

  local meta = catalog:batchGetRawMetadata(photos, { "path", "fileFormat" })
  local byPath, paths = {}, {}
  for _, photo in ipairs(photos) do
    local m = meta[photo] or {}
    if (m.fileFormat == "DNG" or m.fileFormat == "RAW") and m.path then
      local key = Core.normPath(m.path, WIN_ENV)
      if not byPath[key] then
        byPath[key] = {}
        paths[#paths + 1] = m.path
      end
      table.insert(byPath[key], photo)
    else
      counts.notRaw = counts.notRaw + 1
    end
  end

  if progress then progress:setCaption("Reading style tags…") end
  local tags = readTags(exe, paths, progress)

  local jobs = {}
  for key, list in pairs(byPath) do
    local info = tags[key]
    local style = info and info.code and Config.styles[info.code]
    local reason
    if not info or not info.code then
      reason = "noTag"
    elseif not (info.make or ""):lower():find(Config.makeMustContain:lower(), 1, true) then
      reason = "notLeica"
    elseif not style then
      reason = "unknownCode"
    end
    for _, photo in ipairs(list) do
      if reason then
        counts[reason] = counts[reason] + 1
      else
        jobs[#jobs + 1] = { photo = photo, style = style, code = info.code }
      end
    end
  end
  return jobs, counts
end

local function summary(applied, counts, perStyle, extraLines)
  local lines = {}
  for name, n in pairs(perStyle) do lines[#lines + 1] = string.format("  %s: %d", name, n) end
  table.sort(lines)
  table.insert(lines, 1, string.format("%s %d photo(s):", applied.verb, applied.n))
  if counts.notRaw > 0 then lines[#lines + 1] = string.format("Skipped %d non-raw photo(s).", counts.notRaw) end
  if counts.notLeica > 0 then lines[#lines + 1] = string.format("Skipped %d non-Leica photo(s).", counts.notLeica) end
  if counts.noTag > 0 then
    lines[#lines + 1] = string.format("Skipped %d photo(s) without a style tag (missing or moved file, or another camera model).", counts.noTag)
  end
  if counts.unknownCode > 0 then
    lines[#lines + 1] = string.format("Skipped %d photo(s) with a style number not in Config.lua.", counts.unknownCode)
  end
  for _, l in ipairs(extraLines or {}) do lines[#lines + 1] = l end
  return table.concat(lines, "\n")
end

----------------------------------------------------------------------------
-- Commands
----------------------------------------------------------------------------

--- mode = "apply" (profile + style field) or "tag" (style field only)
function M.run(mode)
  LrFunctionContext.postAsyncTaskWithContext(TITLE, function(context)
    LrDialogs.attachErrorDialogToFunctionContext(context)

    local catalog = LrApplication.activeCatalog()
    local photos = catalog:getTargetPhotos()
    if not photos or #photos == 0 then
      LrDialogs.message(TITLE, "Select one or more photos first.", "info")
      return
    end

    local exe = findExiftool()
    if not exe then
      LrDialogs.message("Leica Film Styles: exiftool was not found.",
        "Install it from exiftool.org, or put a copy in the plug-in's \"bin\" folder.", "critical")
      return
    end

    local progress = LrProgressScope {
      title = mode == "apply" and "Applying Leica film styles" or "Reading Leica styles",
      functionContext = context,
    }

    local jobs, counts = classify(catalog, photos, exe, progress)

    -- Resolve profiles once per style.
    local settingsFor, failed, extraLines = {}, {}, {}
    if mode == "apply" then
      for _, job in ipairs(jobs) do
        local code = job.code
        if settingsFor[code] == nil and not failed[code] then
          local look, errOrFile = resolveLook(job.style.look)
          if look then
            settingsFor[code] = Core.buildSettings(job.style, look)
          else
            failed[code] = true
            extraLines[#extraLines + 1] = string.format("Profile for %s not found: %s",
                                                        job.style.name, errOrFile)
          end
        end
      end
    end

    local perStyle, done = {}, 0
    for i = 1, #jobs, APPLY_CHUNK do
      if progress:isCanceled() then break end
      progress:setCaption(mode == "apply" and "Applying profiles…" or "Writing style field…")
      local last = math.min(i + APPLY_CHUNK - 1, #jobs)

      if mode == "apply" then
        catalog:withWriteAccessDo("Apply Leica Film Style", function()
          for j = i, last do
            local job = jobs[j]
            local s = settingsFor[job.code]
            if s then
              job.photo:applyDevelopSettings(s, "Leica Film Style: " .. job.style.name)
              job.applied = true
            end
          end
        end, { timeout = 60 })
      end

      catalog:withPrivateWriteAccessDo(function()
        for j = i, last do
          local job = jobs[j]
          job.photo:setPropertyForPlugin(_PLUGIN, "leicaStyle", job.style.name)
          if mode ~= "apply" or job.applied then
            perStyle[job.style.name] = (perStyle[job.style.name] or 0) + 1
            done = done + 1
          end
        end
      end, { timeout = 60 })

      progress:setPortionComplete(last, #jobs)
    end
    progress:done()

    LrDialogs.message(TITLE,
      summary({ verb = mode == "apply" and "Applied a look to" or "Tagged", n = done },
              counts, perStyle, extraLines),
      "info")
  end)
end

--- Writes the selected photo's current develop settings and the settings the
--- plug-in would apply to a text file, for comparing with what Lightroom does.
function M.debugReport()
  LrFunctionContext.postAsyncTaskWithContext(TITLE .. " debug", function(context)
    LrDialogs.attachErrorDialogToFunctionContext(context)

    local catalog = LrApplication.activeCatalog()
    local photo = catalog:getTargetPhoto()
    if not photo then
      LrDialogs.message(TITLE, "Select a photo first.", "info")
      return
    end

    local out = {}
    local function add(s) out[#out + 1] = s end

    local path = photo:getRawMetadata("path")
    add("Photo: " .. tostring(path))
    add("Lightroom: " .. tostring(LrApplication.versionString()))

    local exe = findExiftool()
    add("exiftool: " .. tostring(exe))
    local info
    if exe and path then
      info = readTagsChunk(exe, { path })[Core.normPath(path, WIN_ENV)]
    end
    add("Tag 0x0411: " .. Core.serialize(info))

    local style = info and info.code and Config.styles[info.code]
    add("Style: " .. (style and style.name or "(none)"))
    if style then
      local look, errOrFile = resolveLook(style.look)
      if look then
        add("Profile file: " .. errOrFile)
        add("\n===== Settings the plug-in would apply =====")
        add(Core.serialize(Core.buildSettings(style, look)))
      else
        add("Profile error: " .. tostring(errOrFile))
      end
    end

    local dev = photo:getDevelopSettings()
    add("\n===== Photo's current Look / CameraProfile =====")
    add("CameraProfile = " .. Core.serialize(dev.CameraProfile))
    add("ConvertToGrayscale = " .. Core.serialize(dev.ConvertToGrayscale))
    add("Look = " .. Core.serialize(dev.Look))
    add("\n===== All current develop settings =====")
    add(Core.serialize(dev))

    local file = LrPathUtils.child(LrPathUtils.getStandardFilePath("documents"), "LeicaFilmStyles-debug.txt")
    local f = assert(io.open(file, "wb"))
    f:write(table.concat(out, "\n"), "\n")
    f:close()
    LrShell.revealInShell(file)
    LrDialogs.message(TITLE, "Debug report written to:\n" .. file, "info")
  end)
end

return M
