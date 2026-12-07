-- Export a build's equipped items, jewels, config, gems and point count so other scripts can reuse them.
-- Writes  <EXP_DIR>\items_<tag>.txt   (LABEL format, LF only)
--         <EXP_DIR>\jewels_<tag>.txt  (JEWEL<TAB>socketNodeId<TAB>raw with \n escaped)
-- Logs    CFG / GEM / PTS / LEVEL / OUT / CH lines (keep the log as exp_<tag>.txt: tree.lua reads it)
local tag, D = os.getenv("EXP_TAG"), os.getenv("EXP_DIR")
local itemsTab, spec = build.itemsTab, build.spec
local function clean(s) return (s:gsub("\r", "")) end
local f = io.open(D .. "\\items_" .. tag .. ".txt", "wb")
for _, s in ipairs({ "Weapon 1", "Weapon 2", "Weapon 1 Swap", "Weapon 2 Swap", "Helmet", "Body Armour", "Gloves", "Boots", "Amulet", "Ring 1", "Ring 2", "Ring 3", "Belt",
  "Flask 1", "Flask 2", "Flask 3", "Flask 4", "Flask 5", "Head", "Body", "Arm", "Leg", "Graft 1", "Graft 2" }) do
  local sl = itemsTab.slots[s]
  local it = sl and itemsTab.items[sl.selItemId]
  if it then f:write("LABEL:" .. tag .. " " .. (it.title or it.name):gsub("[\r\n]", "") .. "@" .. s .. "\n" .. clean(it.raw) .. "\n#####\n") end
end
f:close()
local j = io.open(D .. "\\jewels_" .. tag .. ".txt", "wb")
for id, sock in pairs(itemsTab.sockets) do
  local it = itemsTab.items[sock.selItemId]
  if it and spec.allocNodes[id] then j:write("JEWEL\t" .. id .. "\t" .. clean(it.raw):gsub("\n", "\\n") .. "\n") end
end
j:close()
local keys = {}
for k in pairs(build.configTab.input) do keys[#keys + 1] = k end
table.sort(keys)
for _, k in ipairs(keys) do log("CFG", k, tostring(build.configTab.input[k])) end
for gi_, g in ipairs(build.skillsTab.socketGroupList) do
  for _, gi in ipairs(g.gemList) do log("GEM", gi.nameSpec, tostring(gi.level), tostring(gi.quality or 0), gi_ == build.mainSocketGroup and "main" or "") end
end
local pts = 0
for id, n in pairs(spec.allocNodes) do if not n.ascendancyName and n.type ~= "ClassStart" and not n.isProxy then pts = pts + 1 end end
log("PTS", tostring(pts)) -- passive points incl. masteries and cluster nodes, excl. ascendancy
log("LEVEL", tostring(build.characterLevel))
local o = build.calcsTab.mainOutput
log("OUT", string.format("dps=%.1fM ehp=%.0f hitRate=%.2f crit=%.1f mult=%.2f avgHit=%.0f", o.TotalDPS / 1e6, o.TotalEHP or 0, o.Speed or 0, o.CritChance or 0, o.CritMultiplier or 0, o.AverageHit or 0))
for _, k in ipairs({ "PowerChargesMax", "FrenzyChargesMax", "EnduranceChargesMax", "PowerCharges", "FrenzyCharges", "EnduranceCharges" }) do log("CH", k, tostring(o[k])) end
