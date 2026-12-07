-- Minimal headless host for Path of Building (stubs the SimpleGraphic API)
local outPath = os.getenv("POB_OUT")
local OUT = io.open(outPath, "w")
local function log(...) OUT:write(table.concat({...}, "\t"), "\n"); OUT:flush() end
print = function(...) local t = {} for i = 1, select("#", ...) do t[#t+1] = tostring((select(i, ...))) end log(table.concat(t, " ")) end

package.path = "lua/?.lua;lua/?/init.lua;" .. package.path
package.cpath = "./?.dll;" .. package.cpath

-- zlib via FFI for Inflate/Deflate
local ffi = require("ffi")
ffi.cdef[[
typedef struct z_stream_s {
  const unsigned char *next_in; unsigned int avail_in; unsigned long total_in;
  unsigned char *next_out; unsigned int avail_out; unsigned long total_out;
  const char *msg; void *state; void *zalloc; void *zfree; void *opaque;
  int data_type; unsigned long adler; unsigned long reserved;
} z_stream;
const char *zlibVersion(void);
int inflateInit2_(z_stream *strm, int windowBits, const char *version, int stream_size);
int inflate(z_stream *strm, int flush);
int inflateEnd(z_stream *strm);
int deflateInit2_(z_stream *strm, int level, int method, int windowBits, int memLevel, int strategy, const char *version, int stream_size);
int deflate(z_stream *strm, int flush);
int deflateEnd(z_stream *strm);
]]
local zlib = ffi.load("zlib1")
local function doInflate(data, wbits)
  local strm = ffi.new("z_stream")
  if zlib.inflateInit2_(strm, wbits, zlib.zlibVersion(), ffi.sizeof(strm)) ~= 0 then return nil end
  local inbuf = ffi.new("unsigned char[?]", #data); ffi.copy(inbuf, data, #data)
  strm.next_in = inbuf; strm.avail_in = #data
  local chunk = 262144
  local outbuf = ffi.new("unsigned char[?]", chunk)
  local parts = {}
  local ret
  repeat
    strm.next_out = outbuf; strm.avail_out = chunk
    ret = zlib.inflate(strm, 0)
    if ret ~= 0 and ret ~= 1 then zlib.inflateEnd(strm); return nil end
    parts[#parts+1] = ffi.string(outbuf, chunk - strm.avail_out)
  until ret == 1 or (strm.avail_in == 0 and strm.avail_out ~= 0)
  zlib.inflateEnd(strm)
  return table.concat(parts)
end
function Inflate(data) return doInflate(data, 47) or doInflate(data, -15) or "" end
function Deflate(data)
  local strm = ffi.new("z_stream")
  zlib.deflateInit2_(strm, 9, 8, -15, 9, 0, zlib.zlibVersion(), ffi.sizeof(strm))
  local inbuf = ffi.new("unsigned char[?]", #data); ffi.copy(inbuf, data, #data)
  strm.next_in = inbuf; strm.avail_in = #data
  local cap = #data + 1024
  local outbuf = ffi.new("unsigned char[?]", cap)
  strm.next_out = outbuf; strm.avail_out = cap
  zlib.deflate(strm, 4)
  local s = ffi.string(outbuf, cap - strm.avail_out)
  zlib.deflateEnd(strm)
  return s
end

arg = {}
local callbackTable = {}
local mainObject
function runCallback(name, ...) if callbackTable[name] then return callbackTable[name](...) elseif mainObject and mainObject[name] then return mainObject[name](mainObject, ...) end end
function SetCallback(name, func) callbackTable[name] = func end
function GetCallback(name) return callbackTable[name] end
function SetMainObject(obj) mainObject = obj end

local imageHandleClass = {}
imageHandleClass.__index = imageHandleClass
function NewImageHandle() return setmetatable({}, imageHandleClass) end
function imageHandleClass:Load() self.valid = true end
function imageHandleClass:Unload() self.valid = false end
function imageHandleClass:IsValid() return self.valid end
function imageHandleClass:SetLoadingPriority() end
function imageHandleClass:ImageSize() return 1, 1 end

function RenderInit() end
function GetScreenSize() return 1920, 1080 end
function GetScreenScale() return 1 end
function GetVirtualScreenSize() return 1920, 1080 end
function GetDPIScaleOverridePercent() return 1 end
function SetDPIScaleOverridePercent() end
function SetClearColor() end
function SetDrawLayer() end
function SetViewport() end
function SetDrawColor() end
function DrawImage() end
function DrawImageQuad() end
function DrawString() end
function DrawStringWidth() return 1 end
function DrawStringCursorIndex() return 0 end
function StripEscapes(text) return text:gsub("%^%d", ""):gsub("%^x%x%x%x%x%x%x", "") end
function GetAsyncCount() return 0 end
function NewFileSearch() end
function SetWindowTitle() end
function GetCursorPos() return 0, 0 end
function SetCursorPos() end
function ShowCursor() end
function IsKeyDown() return false end
function Copy() end
function Paste() return "" end
function GetTime() return os.clock() * 1000 end
function GetScriptPath() return "." end
function GetRuntimePath() return "." end
function GetUserPath() return os.getenv("POB_USERDIR") end
function MakeDir() end
function RemoveDir() end
function SetWorkDir() end
function GetWorkDir() return "." end
function LaunchSubScript() end
function AbortSubScript() end
function IsSubScriptRunning() return false end
function LoadModule(fileName, ...)
  if not fileName:match("%.lua") then fileName = fileName .. ".lua" end
  local func, err = loadfile(fileName)
  if func then return func(...) else error("LoadModule() error loading '" .. fileName .. "': " .. err) end
end
function PLoadModule(fileName, ...)
  if not fileName:match("%.lua") then fileName = fileName .. ".lua" end
  local func, err = loadfile(fileName)
  if func then return PCall(func, ...) else error("PLoadModule() error loading '" .. fileName .. "': " .. err) end
end
function PCall(func, ...)
  local ret = { pcall(func, ...) }
  if ret[1] then table.remove(ret, 1); return nil, unpack(ret) else return ret[2] end
end
function ConPrintf(fmt, ...) end
function ConPrintTable() end
function ConExecute() end
function ConClear() end
function SpawnProcess() end
function OpenURL() end
function SetProfiling() end
function Restart() end
function Exit() end
function TakeScreenshot() end
function GetCloudProvider() return nil, nil, nil end

local l_require = require
function require(name)
  if name == "lcurl.safe" then return end
  return l_require(name)
end

dofile("Launch.lua")
runCallback("OnInit")
runCallback("OnFrame")
if mainObject.promptMsg then log("PROMPT: " .. tostring(mainObject.promptMsg)) end

local function readFile(p) local f = assert(io.open(p, "rb")); local s = f:read("*a"); f:close(); return s end
local xmlText = readFile(os.getenv("POB_BUILD"))
mainObject.main:SetMode("BUILD", false, "test", xmlText)
runCallback("OnFrame")
local build = mainObject.main.modes["BUILD"]

local function stats(o)
  return string.format("TotalDPS=%.0f\tCombinedDPS=%.0f\tCrit=%.2f\tSpeed=%.3f\tLife=%.0f\tEHP=%.0f",
    o.TotalDPS or 0, o.CombinedDPS or 0, o.CritChance or 0, o.Speed or 0, o.Life or 0, o.TotalEHP or 0)
    .. string.format("\tFire=%d\tCold=%d\tLight=%d\tChaos=%d\tFireOC=%d\tColdOC=%d\tLightOC=%d\tStr=%d\tDex=%d\tInt=%d\tReqStr=%d\tReqDex=%d\tReqInt=%d\tArmour=%d\tEvasion=%d",
    o.FireResist or 0, o.ColdResist or 0, o.LightningResist or 0, o.ChaosResist or 0, o.FireResistOverCap or 0, o.ColdResistOverCap or 0, o.LightningResistOverCap or 0,
    o.Str or 0, o.Dex or 0, o.Int or 0, o.ReqStr or 0, o.ReqDex or 0, o.ReqInt or 0, o.Armour or 0, o.Evasion or 0)
end
log("BASE", stats(build.calcsTab.mainOutput))

local calcFunc = build.calcsTab:GetMiscCalculator()
local itemsPath = os.getenv("POB_ITEMS")
if itemsPath and itemsPath ~= "" then
  local all = readFile(itemsPath)
  for block in (all .. "\n#####\n"):gmatch("(.-)\n#####\n") do
    local label, text = block:match("^LABEL:([^\n]*)\n(.*)$")
    if label then
      local ok, err = pcall(function()
        local item = new("Item"):Item(text)
        item:NormaliseQuality()
        item:BuildAndParseRaw()
        local slot = label:match("@(.+)$") or "Weapon 1"
        local out = calcFunc({ repSlotName = slot, repItem = item })
        log("ITEM", label, stats(out))
      end)
      if not ok then log("ITEMERR", label, tostring(err)) end
    end
  end
end
local extra = os.getenv("POB_EXTRA")
if extra and extra ~= "" then
  _G.build = build; _G.calcFunc = calcFunc; _G.log = log; _G.stats = stats
  local ok, err = pcall(dofile, extra)
  if not ok then log("EXTRAERR", tostring(err)) end
end
log("DONE")
OUT:close()
