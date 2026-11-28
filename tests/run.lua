--[[
  Tests for the pure-Lua parts of the plugin. Run from anywhere with
  Lua 5.1 or LuaJIT:   luajit tests/run.lua

  Optional checks (skipped when not available):
  - Adobe's installed profiles (macOS) parse correctly.
  - DNGs in samples/ are read with exiftool and give a style 1-5.
]]

local root = (arg and arg[0] or ""):match("^(.*)[/\\]tests[/\\][^/\\]+$") or "."
package.path = root .. "/LeicaFilmStyles.lrplugin/?.lua;" .. package.path

local Core = require "LeicaCore"
local Config = require "Config"

local passed, failed, skipped = 0, 0, 0

local function test(name, fn)
  local ok, err = pcall(fn)
  if ok then
    passed = passed + 1
    print("ok    " .. name)
  elseif type(err) == "string" and err:find("^SKIP:") then
    skipped = skipped + 1
    print("skip  " .. name .. " (" .. err:sub(6) .. ")")
  else
    failed = failed + 1
    print("FAIL  " .. name .. "\n      " .. tostring(err))
  end
end

local function skip(why) error("SKIP:" .. why, 0) end

local function eq(actual, expected, what)
  if actual ~= expected then
    error(string.format("%s: expected %s, got %s", what or "value",
      tostring(expected), tostring(actual)), 2)
  end
end

local function readFile(path)
  local f = io.open(path, "rb")
  if not f then return nil end
  local t = f:read("*a")
  f:close()
  return t
end

local function fileExists(path)
  local f = io.open(path, "rb")
  if f then f:close() return true end
  return false
end

----------------------------------------------------------------------------

test("parses a profile .xmp into a Look", function()
  local look = assert(Core.parseProfileXmp(readFile(root .. "/tests/fixtures/profile-look.xmp")))
  eq(look.Name, "Test Mono & Co", "Name")
  eq(look.UUID, "00112233445566778899AABBCCDDEEFF", "UUID")
  eq(look.Amount, 1, "Amount")
  eq(look.SupportsAmount, false, "SupportsAmount")
  local p = look.Parameters
  eq(p.ConvertToGrayscale, true, "ConvertToGrayscale")
  eq(p.Clarity2012, 8, "Clarity2012")
  eq(p.Version, "10.3", "Version stays a string")
  eq(p.ProcessVersion, "10.0", "ProcessVersion stays a string")
  eq(p.CameraProfile, "Adobe Standard", "CameraProfile")
  eq(p["Table_ABCDEF0123456789ABCDEF0123456789"], "x&y<z>123", "table data decoded")
  eq(p.PresetType, nil, "PresetType not copied")
  eq(p.HasSettings, nil, "HasSettings not copied")
  eq(p.Copyright, nil, "Copyright not copied")
  eq(#p.ToneCurvePV2012, 6, "curve points")
  eq(p.ToneCurvePV2012[3], 22, "curve x")
  eq(p.ToneCurvePV2012[4], 16, "curve y")
end)

test("rejects a normal preset", function()
  local look, err = Core.parseProfileXmp(readFile(root .. "/tests/fixtures/preset-not-look.xmp"))
  eq(look, nil, "look")
  assert(err and err:find("not a profile"), "error message")
end)

test("rejects empty input", function()
  eq((Core.parseProfileXmp("")), nil, "empty")
  eq((Core.parseProfileXmp(nil)), nil, "nil")
end)

test("parses exiftool -T output", function()
  local text = table.concat({
    "/photos/2026\tL1.DNG\t1 0 0 0\tLeica Camera AG\tLEICA M11",
    "/photos/2026\tL5.DNG\t5 0 0 0\tLeica Camera AG\tLEICA M11",
    "/photos/2026\tother.DNG\t-\tNIKON\tZ 8",
  }, "\r\n")
  local tags = Core.parseExiftoolOutput(text, false)
  eq(tags["/photos/2026/L1.DNG"].code, 1, "L1 code")
  eq(tags["/photos/2026/L5.DNG"].code, 5, "L5 code")
  eq(tags["/photos/2026/L5.DNG"].model, "LEICA M11", "model")
  eq(tags["/photos/2026/other.DNG"].code, nil, "missing tag")
end)

test("normalises Windows paths", function()
  eq(Core.normPath("C:\\Photos\\L1.DNG", true), "c:/photos/l1.dng")
  eq(Core.normPath("/Users/A/L1.DNG", false), "/Users/A/L1.DNG")
end)

test("config maps styles 1-5", function()
  local expected = { "Standard", "Vivid", "Natural", "Monochrome", "Monochrome High Contrast" }
  for code, name in ipairs(expected) do
    eq(Config.styles[code].name, name, "style " .. code)
  end
  eq(Config.styles[4].grayscale, true, "Monochrome is B&W")
  eq(Config.styles[5].grayscale, true, "Monochrome HC is B&W")
  eq(Config.styles[1].grayscale, false, "Standard is colour")
end)

test("builds develop settings", function()
  local look = assert(Core.parseProfileXmp(readFile(root .. "/tests/fixtures/profile-look.xmp")))
  local s = Core.buildSettings(Config.styles[5], look)
  eq(s.Look, look, "Look")
  eq(s.CameraProfile, "Adobe Standard", "CameraProfile")
  eq(s.ConvertToGrayscale, true, "ConvertToGrayscale")
  eq(s.Contrast2012, 30, "extra contrast")
  local c = Core.buildSettings(Config.styles[1], look)
  eq(c.ConvertToGrayscale, false, "colour style")
  eq(c.Contrast2012, nil, "no extra")
end)

test("decodes XML entities", function()
  eq(Core.decodeEntities("&#xA9; &#65; &amp;lt; &quot;"), "\194\169 A &lt; \"")
end)

test("serialises tables in a stable order", function()
  eq(Core.serialize({ b = { 3, 1 }, a = "x" }), '{\n  a = "x",\n  b = {\n    [1] = 3,\n    [2] = 1\n  }\n}')
end)

test("builds macOS shortcut specs", function()
  local Shortcut = require "Shortcut"
  eq(Shortcut.buildSpec { key = "L", ctrl = true }, "^l", "ctrl-L")
  eq(Shortcut.buildSpec { key = "f", cmd = true, opt = true }, "~@f", "cmd-opt-F")
  eq((Shortcut.buildSpec { key = "l" }), nil, "needs a modifier")
  eq((Shortcut.buildSpec { key = "ll", ctrl = true }), nil, "one key only")
  eq((Shortcut.buildSpec { key = "'", ctrl = true }), nil, "no quotes")
  eq(Shortcut.describe("^~l"), "\226\140\131\226\140\165L", "symbols")
  eq(Shortcut.command("^l"),
    "defaults write com.adobe.LightroomClassicCC7 NSUserKeyEquivalents -dict-add "
      .. "'   Apply Leica Film Style to Selected Photos' '^l'", "command")
  assert(not pcall(Shortcut.command, "^l'; rm -rf /"), "rejects unsafe spec")
end)

test("shortcut title matches the menu item in Info.lua", function()
  local Shortcut = require "Shortcut"
  local info = dofile(root .. "/LeicaFilmStyles.lrplugin/Info.lua")
  local found = false
  for _, item in ipairs(info.LrLibraryMenuItems) do
    if item.title == Shortcut.APPLY_TITLE then found = true end
  end
  assert(found, "Info.lua has no menu item titled " .. Shortcut.APPLY_TITLE)
end)

-- Optional: Adobe's own profiles, when installed (macOS).
local adobeDir = "/Library/Application Support/Adobe/CameraRaw/Settings/Adobe/Profiles/Adobe Raw/"
test("parses installed Adobe profiles used by Config.lua", function()
  if not fileExists(adobeDir .. "Adobe Color.xmp") then skip("Adobe profiles not installed") end
  local seen = {}
  for _, style in pairs(Config.styles) do
    if not seen[style.look] then
      seen[style.look] = true
      local text = readFile(adobeDir .. style.look .. ".xmp")
      assert(text, "missing " .. style.look .. ".xmp")
      local look = assert(Core.parseProfileXmp(text))
      eq(look.Name, style.look, "profile name")
      local raw = text:match("Table_" .. look.Parameters.LookTable .. '="([^"]*)"')
      eq(#look.Parameters["Table_" .. look.Parameters.LookTable], #raw, style.look .. " table length")
      eq(look.Parameters.ConvertToGrayscale, style.grayscale, style.look .. " grayscale")
    end
  end
end)

-- Optional: real DNGs in samples/ (git-ignored) read with exiftool.
test("reads film style from sample DNGs", function()
  local list = io.popen('ls "' .. root .. '/samples/"*.DNG 2>/dev/null')
  local paths = {}
  for line in list:lines() do paths[#paths + 1] = line end
  list:close()
  if #paths == 0 then skip("no DNGs in samples/") end
  local rc = os.execute("exiftool -ver >/dev/null 2>&1") -- 0 in Lua 5.1, true in 5.2+
  if rc ~= 0 and rc ~= true then skip("exiftool not installed") end

  local argfile = os.tmpname()
  local f = assert(io.open(argfile, "wb"))
  f:write(table.concat(paths, "\n"), "\n")
  f:close()
  local p = io.popen('exiftool -T -u -fast -Directory -FileName -Panasonic_Leica9_0x0411 -Make -Model -@ "'
    .. argfile .. '"')
  local tags = Core.parseExiftoolOutput(p:read("*a"), false)
  p:close()
  os.remove(argfile)

  for _, path in ipairs(paths) do
    local info = tags[Core.normPath(path)]
    assert(info, "no exiftool output for " .. path)
    assert(info.code and Config.styles[info.code], "no style for " .. path .. " (" .. tostring(info.raw) .. ")")
    print(string.format("      %s -> %d %s", path:match("[^/]+$"), info.code, Config.styles[info.code].name))
  end
end)

print(string.format("\n%d passed, %d failed, %d skipped", passed, failed, skipped))
os.exit(failed == 0 and 0 or 1)
