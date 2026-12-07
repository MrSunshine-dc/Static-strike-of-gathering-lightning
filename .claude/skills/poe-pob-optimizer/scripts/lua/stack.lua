-- Apply a list of upgrades CUMULATIVELY and log DPS/EHP after each one; optionally save the result.
-- env: STEPS = path to a steps file (tab-separated, one step per line, '#' comments):
--   GEMLEVEL <name> <level> [quality]          set every gem with that exact name
--   SWAPGEM  <old> <new> <level> [quality]     replace a gem in the MAIN socket group
--   EQUIP    <items file> <label> [slot]       label = exact LABEL text or a substring of it; slot defaults to label's @slot
--   CONFIG   <key> <value>                      true/false/number/string
--   SAVE     <xml path>                         write the build at this point
-- Prefix any GEM/SWAPGEM/EQUIP step with "TRY " to measure it and then revert it (for "should I?" checks).
local itemsTab, sk = build.itemsTab, build.skillsTab
local function recalc() build.buildFlag = true; build.calcsTab:BuildOutput(); return build.calcsTab.mainOutput end
local function rd(p) local fh = assert(io.open(p, "rb"), "cannot open " .. p); local s = fh:read("*a"); fh:close(); return (s:gsub("\r\n", "\n")) end
local B = recalc(); local D0, E0 = B.TotalDPS, B.TotalEHP
local prev = B
local function show(tag)
  local o = recalc()
  log("STEP", string.format("%-44s DPS=%7.1fM (%+6.1f%% step, %+6.1f%% total) EHP=%7.0f (%+5.1f%%) res=%d/%d/%d attr=%s mana=%s",
    tag, o.TotalDPS / 1e6, (o.TotalDPS / prev.TotalDPS - 1) * 100, (o.TotalDPS / D0 - 1) * 100, o.TotalEHP, (o.TotalEHP / E0 - 1) * 100,
    o.FireResist, o.ColdResist, o.LightningResist,
    ((o.Str or 0) >= (o.ReqStr or 0) and (o.Dex or 0) >= (o.ReqDex or 0) and (o.Int or 0) >= (o.ReqInt or 0)) and "ok" or "SHORT", tostring(o.ManaUnreserved)))
  prev = o
end
local function gemData(name) for id, g in pairs(build.data.gems) do if g.name == name then return id, g end end end
local function snapshot(gi) local s = {} for k, v in pairs(gi) do s[k] = v end return s end
local function restore(gi, s) for k in pairs(gi) do gi[k] = nil end for k, v in pairs(s) do gi[k] = v end end
local function conv(v) if v == "true" then return true elseif v == "false" then return false elseif tonumber(v) then return tonumber(v) end return v end
log("STEP", string.format("%-44s DPS=%7.1fM EHP=%7.0f", "start", D0 / 1e6, E0))
for line in rd(os.getenv("STEPS") or error("set STEPS=<steps file>")):gmatch("[^\n]+") do
  if not line:match("^%s*#") and line:match("%S") then
    local try = line:match("^TRY ") ~= nil
    local f = {}; for x in (try and line:sub(5) or line):gmatch("[^\t]+") do f[#f + 1] = x end
    local op, undo = f[1], nil
    if op == "GEMLEVEL" then
      local saved = {}
      for _, g in ipairs(sk.socketGroupList) do for _, gi in ipairs(g.gemList) do if gi.nameSpec == f[2] then
        saved[#saved + 1] = { gi, gi.level, gi.quality }; gi.level = tonumber(f[3]); gi.quality = tonumber(f[4] or gi.quality) end end sk:ProcessSocketGroup(g) end
      if #saved == 0 then log("WARN", "no gem named " .. f[2]) end
      undo = function() for _, s in ipairs(saved) do s[1].level, s[1].quality = s[2], s[3] end for _, g in ipairs(sk.socketGroupList) do sk:ProcessSocketGroup(g) end end
    elseif op == "SWAPGEM" then
      local grp = sk.socketGroupList[build.mainSocketGroup]
      for _, gi in ipairs(grp.gemList) do if gi.nameSpec == f[2] then
        local s = snapshot(gi); local id, g = gemData(f[3])
        if not id then log("WARN", "unknown gem " .. f[3]) else
          gi.gemId = id; gi.gemData = g; gi.skillId = g.grantedEffectId; gi.nameSpec = g.name; gi.level = tonumber(f[4]); gi.quality = tonumber(f[5] or 20)
          sk:ProcessSocketGroup(grp); undo = function() restore(gi, s); sk:ProcessSocketGroup(grp) end
        end
        break
      end end
      if not undo then log("WARN", "main group has no gem " .. f[2]) end
    elseif op == "EQUIP" then
      local src = rd(f[2])
      for block in (src .. "\n#####\n"):gmatch("(.-)\n#####\n") do
        local label, text = block:match("^LABEL:([^\n]*)\n(.*)$")
        if label and (label == f[3] or label:find(f[3], 1, true)) then
          local slot = f[4] or label:match("@(.+)$")
          local item = new("Item"):Item(text); item:BuildAndParseRaw(); itemsTab:AddItem(item, true)
          local old = itemsTab.slots[slot].selItemId
          itemsTab.slots[slot]:SetSelItemId(item.id)  -- SetSelItemId (not .selItemId=) so SaveDB keeps it
          undo = function() itemsTab.slots[slot]:SetSelItemId(old or 0) end
          break
        end
      end
      if not undo then log("WARN", "no item matching '" .. f[3] .. "' in " .. f[2]) end
    elseif op == "CONFIG" then
      build.configTab.input[f[2]] = conv(f[3]); build.configTab:BuildModList()
    elseif op == "SAVE" then
      local fh = io.open(f[2], "wb"); fh:write(build:SaveDB("plan")); fh:close(); log("SAVED", f[2])
    else log("WARN", "unknown step: " .. line) end
    local desc = op == "EQUIP" and ("EQUIP " .. f[3] .. (f[4] and (" -> " .. f[4]) or "")) or table.concat(f, " ")
    if op ~= "SAVE" then
      if try then
        local before = prev; show("TRY " .. desc); prev = before
        if undo then undo() end; recalc()
      else show(desc) end
    end
  end
end
