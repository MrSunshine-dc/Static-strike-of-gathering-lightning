local o = build.calcsTab.mainOutput
local function f(x) return x and string.format("%.1f", x) or "nil" end
local ms = build.skillsTab.socketGroupList[build.mainSocketGroup]
local mainName = "?"
if ms then local t = {} for _, gi in ipairs(ms.gemList) do t[#t + 1] = gi.nameSpec .. " " .. gi.level .. "/" .. (gi.quality or 0) end mainName = table.concat(t, ", ") end
log("MAIN", mainName)
log("STAT", "DPS=" .. f((o.FullDPS ~= nil and o.FullDPS > 0) and o.FullDPS or o.TotalDPS), "Total=" .. f(o.TotalDPS), "EHP=" .. f(o.TotalEHP), "Life=" .. f(o.Life), "ES=" .. f(o.EnergyShield), "Mana=" .. f(o.Mana),
  "Block=" .. f(o.BlockChance), "SpBlock=" .. f(o.SpellBlockChance), "Supp=" .. f(o.SpellSuppressionChance), "Armour=" .. f(o.Armour), "Eva=" .. f(o.Evasion),
  "Crit=" .. f(o.CritChance), "CritMult=" .. f(o.CritMultiplier), "Speed=" .. f(o.Speed), "PhysMax=" .. f(o.PhysicalMaximumHitTaken), "EleMaxCold=" .. f(o.ColdMaximumHitTaken), "ChaosRes=" .. f(o.ChaosResist), "Str=" .. f(o.Str), "Dex=" .. f(o.Dex), "Int=" .. f(o.Int))
for _, s in ipairs({ "Weapon 1", "Weapon 2", "Helmet", "Body Armour", "Gloves", "Boots", "Amulet", "Ring 1", "Ring 2", "Ring 3", "Belt", "Flask 1", "Flask 2", "Flask 3", "Flask 4", "Flask 5" }) do
  local sl = build.itemsTab.slots[s]
  local it = sl and build.itemsTab.items[sl.selItemId]
  if it then log("SLOT", s, it.rarity, it.title or it.name, it.baseName or "") end
end
-- jewels
for id, sock in pairs(build.itemsTab.sockets) do
  local it = build.itemsTab.items[sock.selItemId]
  if it and build.spec.allocNodes[id] then log("JEWEL", it.rarity, it.title or it.name, it.baseName or "") end
end
-- grafts / other slots
for name, sl in pairs(build.itemsTab.slots) do
  if type(name) == "string" and (name:find("Graft") or name:find("Tincture")) then
    local it = build.itemsTab.items[sl.selItemId]
    if it then log("SLOT", name, it.title or it.name, it.baseName or "") end
  end
end
local ks, asc, nots = {}, {}, {}
for id, n in pairs(build.spec.allocNodes) do
  if n.type == "Keystone" then ks[#ks + 1] = n.dn
  elseif n.ascendancyName and n.type == "Notable" then asc[#asc + 1] = n.dn
  elseif n.type == "Notable" and not n.ascendancyName then nots[#nots + 1] = n.dn end
end
table.sort(ks); table.sort(asc); table.sort(nots)
log("KEYS", table.concat(ks, "; "))
log("ASC", table.concat(asc, "; "))
log("NOTABLES", table.concat(nots, "; "))
local m = {}
for nodeId, effId in pairs(build.spec.masterySelections or {}) do
  local n = build.spec.nodes[nodeId]
  if n and n.alloc then
    local eff = build.spec.tree.masteryEffects and build.spec.tree.masteryEffects[effId]
    m[#m + 1] = eff and table.concat(eff.sd, " / ") or tostring(effId)
  end
end
table.sort(m)
log("MASTERY", table.concat(m, " || "))
for i, g in ipairs(build.skillsTab.socketGroupList) do
  local t = {}
  for _, gi in ipairs(g.gemList) do t[#t + 1] = gi.nameSpec .. " " .. gi.level .. "/" .. (gi.quality or 0) .. (gi.enabled and "" or "(off)") end
  log("GRP", i == build.mainSocketGroup and "*" or "", g.slot or "-", (g.enabled and "" or "[DISABLED] ") .. table.concat(t, ", "))
end
log("BANDIT", build.bandit, build.pantheonMajorGod, build.pantheonMinorGod)
