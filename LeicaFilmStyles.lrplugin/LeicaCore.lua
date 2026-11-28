-- Copyright (C) 2026 Alexander Giagoulas
-- SPDX-License-Identifier: GPL-3.0-or-later

--[[
  Pure-Lua helpers (no Lightroom imports) so they can be tested outside
  Lightroom with any Lua 5.1 interpreter.
]]

local M = {}

----------------------------------------------------------------------------
-- XML entity decoding
----------------------------------------------------------------------------

local function utf8char(n)
  if n < 0x80 then
    return string.char(n)
  elseif n < 0x800 then
    return string.char(0xC0 + math.floor(n / 64), 0x80 + n % 64)
  elseif n < 0x10000 then
    return string.char(0xE0 + math.floor(n / 4096), 0x80 + math.floor(n / 64) % 64, 0x80 + n % 64)
  else
    return string.char(0xF0 + math.floor(n / 262144), 0x80 + math.floor(n / 4096) % 64,
                       0x80 + math.floor(n / 64) % 64, 0x80 + n % 64)
  end
end

function M.decodeEntities(s)
  s = s:gsub("&#[xX](%x+);", function(h) return utf8char(tonumber(h, 16)) end)
  s = s:gsub("&#(%d+);", function(d) return utf8char(tonumber(d)) end)
  s = s:gsub("&lt;", "<")
  s = s:gsub("&gt;", ">")
  s = s:gsub("&quot;", '"')
  s = s:gsub("&apos;", "'")
  s = s:gsub("&amp;", "&")
  return s
end

----------------------------------------------------------------------------
-- Profile (.xmp "Look") parsing
----------------------------------------------------------------------------

-- Attributes that belong on the Look itself rather than in its Parameters.
local LOOK_LEVEL = {
  UUID = true, SupportsAmount = true, SupportsMonochrome = true, SupportsOutputReferred = true,
}

-- Preset bookkeeping that Lightroom does not store in a photo's Look.
local SKIP = {
  PresetType = true, Cluster = true, SupportsColor = true, SupportsHighDynamicRange = true,
  SupportsNormalDynamicRange = true, SupportsSceneReferred = true, CameraModelRestriction = true,
  ContactInfo = true, Copyright = true, HasSettings = true,
}

-- Values that must stay strings even when they look like numbers.
local STRING_KEYS = {
  UUID = true, Version = true, ProcessVersion = true, CameraProfile = true,
  CameraProfileDigest = true, LookTable = true, RGBTable = true,
}

local function convert(key, v)
  if v == "True" then return true end
  if v == "False" then return false end
  if STRING_KEYS[key] or key:find("^Table_") or key:find("^RGBTable") then return v end
  if v:match("^[+-]?%d+%.?%d*$") then
    return tonumber((v:gsub("^%+", "")))
  end
  return v
end

--- Parses an Adobe/ACR profile .xmp (crs:PresetType="Look") into the table
--- shape Lightroom uses for the `Look` develop setting.
--- Returns look or nil, errorMessage.
function M.parseProfileXmp(text)
  if type(text) ~= "string" or text == "" then return nil, "empty file" end

  local attrs = {}
  for k, v in text:gmatch('crs:([%w_]+)="([^"]*)"') do
    attrs[k] = M.decodeEntities(v)
  end
  if attrs.PresetType ~= "Look" then
    return nil, "not a profile (crs:PresetType is not \"Look\")"
  end

  local name = text:match("<crs:Name>%s*<rdf:Alt>%s*<rdf:li[^>]*>(.-)</rdf:li>")
  if not name or name == "" then return nil, "profile has no name" end

  local params = {}
  local look = { Name = M.decodeEntities(name), Amount = 1, Parameters = params }

  for k, v in pairs(attrs) do
    if LOOK_LEVEL[k] then
      look[k] = convert(k, v)
    elseif not SKIP[k] then
      params[k] = convert(k, v)
    end
  end

  -- Tone curves are stored as <rdf:Seq> of "x, y"; Lightroom wants a flat list.
  for key, body in text:gmatch("<crs:(ToneCurve%w*)>%s*<rdf:Seq>(.-)</rdf:Seq>") do
    local pts = {}
    for x, y in body:gmatch("<rdf:li>%s*([%d%.%-]+)%s*,%s*([%d%.%-]+)%s*</rdf:li>") do
      pts[#pts + 1] = tonumber(x)
      pts[#pts + 1] = tonumber(y)
    end
    params[key] = pts
  end

  if not look.UUID then return nil, "profile has no UUID" end
  return look
end

----------------------------------------------------------------------------
-- exiftool output
----------------------------------------------------------------------------

function M.normPath(p, caseInsensitive)
  p = p:gsub("\\", "/")
  if caseInsensitive then p = p:lower() end
  return p
end

--- Parses `exiftool -T -Directory -FileName -<style tag> -Make -Model` output.
--- Returns { [normalisedPath] = { code = n|nil, raw = s, make = s, model = s } }.
function M.parseExiftoolOutput(text, caseInsensitive)
  local res = {}
  for line in (text .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    local dir, file, tag, make, model =
      line:match("^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)$")
    if dir then
      local key = M.normPath(dir .. "/" .. file, caseInsensitive)
      res[key] = {
        code = tonumber(tag:match("^(%d+)") or ""),
        raw = tag,
        make = make,
        model = model,
      }
    end
  end
  return res
end

----------------------------------------------------------------------------
-- Develop settings
----------------------------------------------------------------------------

function M.buildSettings(style, look)
  local s = {
    CameraProfile = look.Parameters.CameraProfile or "Adobe Standard",
    Look = look,
    ConvertToGrayscale = style.grayscale and true or false,
  }
  if style.extra then
    for k, v in pairs(style.extra) do s[k] = v end
  end
  return s
end

----------------------------------------------------------------------------
-- Debug output
----------------------------------------------------------------------------

local function keyLess(a, b)
  local ta, tb = type(a), type(b)
  if ta == "number" and tb == "number" then return a < b end
  if ta ~= tb then return ta == "number" end
  return tostring(a) < tostring(b)
end

function M.serialize(v, indent)
  indent = indent or ""
  local t = type(v)
  if t == "string" then return string.format("%q", v) end
  if t ~= "table" then return tostring(v) end

  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, keyLess)

  local inner = indent .. "  "
  local parts = {}
  for _, k in ipairs(keys) do
    local ks
    if type(k) == "string" and k:match("^[%a_][%w_]*$") then
      ks = k
    else
      ks = "[" .. M.serialize(k) .. "]"
    end
    parts[#parts + 1] = inner .. ks .. " = " .. M.serialize(v[k], inner)
  end
  if #parts == 0 then return "{}" end
  return "{\n" .. table.concat(parts, ",\n") .. "\n" .. indent .. "}"
end

return M
