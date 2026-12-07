local spec = build.spec
local function isPt(n) return not n.ascendancyName and n.type ~= "ClassStart" and not n.isProxy and n.type ~= "Mastery" end
local c = 0 for id, n in pairs(spec.allocNodes) do if isPt(n) and id < 65536 then c = c + 1 end end
local cc = 0 for id, n in pairs(spec.allocNodes) do if isPt(n) and id >= 65536 then cc = cc + 1 end end
log("LEVEL", tostring(build.characterLevel), "treePts=" .. c, "clusterPts=" .. cc)
for id, sock in pairs(build.itemsTab.sockets) do
  local it = build.itemsTab.items[sock.selItemId]
  if it and spec.allocNodes[id] then
    local mods = {}
    for _, l in ipairs(it.explicitModLines or {}) do mods[#mods + 1] = l.line end
    for _, l in ipairs(it.implicitModLines or {}) do mods[#mods + 1] = "[i]" .. l.line end
    for _, l in ipairs(it.enchantModLines or {}) do mods[#mods + 1] = "[e]" .. l.line end
    log("JWL", id, it.title or it.name, it.baseName or "", table.concat(mods, " | "))
  end
end
