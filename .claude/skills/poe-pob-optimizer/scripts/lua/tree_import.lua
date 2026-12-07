-- Run ON MY BUILD: replace my tree + jewels with a treeout_<FROM>.txt (from tree_export.lua), re-pick masteries, save XML.
-- env: FROM (tag of the treeout file, required)
--      MASTERY_LOCK  ';'-separated text fragments; masteries whose text contains one are never changed
--                    (use for things PoB does not value: e.g. "Culling Strike;Marked Enemy")
--      MASTERY_OPT=0 skip the mastery optimiser
--      SAVE          output xml path (default <EXP_DIR>\plan_tree_<FROM>.xml)
local spec, itemsTab = build.spec, build.itemsTab
local D, FROM = os.getenv("EXP_DIR"), os.getenv("FROM") or error("set FROM=<ref tag>")
local function recalc() build.buildFlag = true; build.calcsTab:BuildOutput(); return build.calcsTab.mainOutput end
local function rd(p) local fh = assert(io.open(p, "rb")); local s = fh:read("*a"); fh:close(); return (s:gsub("\r\n", "\n")) end
local B = recalc(); local D0, E0 = B.TotalDPS, B.TotalEHP
local function tot() local c = 0 for id, n in pairs(spec.allocNodes) do if not n.ascendancyName and n.type ~= "ClassStart" and not n.isProxy then c = c + 1 end end return c end
local function show(tag) local o = recalc(); log("STEP", string.format("%-28s DPS=%6.1fM (%+6.1f%%) EHP=%6.0f (%+5.1f%%) life=%d res=%d/%d/%d str=%d/%d dex=%d/%d int=%d/%d block=%d/%d supp=%d mana=%s pts=%d",
  tag, o.TotalDPS / 1e6, (o.TotalDPS / D0 - 1) * 100, o.TotalEHP, (o.TotalEHP / E0 - 1) * 100, o.Life, o.FireResist, o.ColdResist, o.LightningResist, o.Str, o.ReqStr or 0, o.Dex, o.ReqDex or 0, o.Int, o.ReqInt or 0, o.BlockChance or 0, o.SpellBlockChance or 0, o.SpellSuppressionChance or 0, tostring(o.ManaUnreserved), tot())) end
show("current")
local src = rd(D .. "\\treeout_" .. FROM .. ".txt")
local url = src:match("URL\t([^\n]+)")
local jewels = {}
for id, raw in src:gmatch("JEWEL\t(%d+)\t([^\n]*)") do jewels[#jewels + 1] = { tonumber(id), (raw:gsub("\\n", "\n")) } end
local function socket(id, raw)
  local it = new("Item"):Item(raw); it:BuildAndParseRaw(); itemsTab:AddItem(it, true)
  if itemsTab.sockets[id] then itemsTab.sockets[id].selItemId = it.id end
  spec.jewels[id] = it.id
end
-- socket jewels BEFORE decoding so cluster jewels can create their subgraphs; decode 3x so nodes inside clusters survive
for _, j in ipairs(jewels) do socket(j[1], j[2]) end
for pass = 1, 3 do
  local ok, err = pcall(function() spec:DecodeURL(url) end)
  if not ok then log("DECODEERR", tostring(err)) end
  spec:BuildClusterJewelGraphs(); spec:BuildAllDependsAndPaths()
  log("DECODEPASS", pass, tot())
end
for _, j in ipairs(jewels) do if itemsTab.sockets[j[1]] and (itemsTab.sockets[j[1]].selItemId or 0) == 0 then socket(j[1], j[2]) end end
spec:BuildAllDependsAndPaths()
show("new tree + jewels")
local missing = {}
for id, sock in pairs(itemsTab.sockets) do if spec.allocNodes[id] and (sock.selItemId or 0) == 0 then missing[#missing + 1] = id end end
if #missing > 0 then log("EMPTYSOCKETS", table.concat(missing, ",")) end
-- mastery optimiser: score = dps% + ehp%, must keep 75% res and attribute requirements
if os.getenv("MASTERY_OPT") ~= "0" then
  local locks = {}
  for p in (os.getenv("MASTERY_LOCK") or ""):gmatch("[^;]+") do locks[#locks + 1] = p end
  local function okAll(o) return (o.Str or 0) >= (o.ReqStr or 0) and (o.Dex or 0) >= (o.ReqDex or 0) and (o.Int or 0) >= (o.ReqInt or 0) and o.FireResist >= 75 and o.ColdResist >= 75 and o.LightningResist >= 75 end
  local function txt(eid) return table.concat(spec.tree.masteryEffects[eid] and spec.tree.masteryEffects[eid].sd or {}, " / ") end
  local function apply(node, eid) local eff = spec.tree.masteryEffects[eid]; node.sd = eff.sd; node.allMasteryOptions = false; spec.tree:ProcessStats(node); spec.masterySelections[node.id] = eid end
  for pass = 1, 2 do
    for id, node in pairs(spec.allocNodes) do
      if node.type == "Mastery" and node.masteryEffects then
        local cur = spec.masterySelections[id]
        local locked = false
        for _, p in ipairs(locks) do if txt(cur):find(p, 1, true) then locked = true end end
        if not locked then
          local base = recalc(); local bD, bE = base.TotalDPS, base.TotalEHP
          local used = {}; for nid, e in pairs(spec.masterySelections) do if nid ~= id then used[e] = true end end
          local best, bestS = cur, 0
          for _, opt in ipairs(node.masteryEffects) do
            if opt.effect ~= cur and not used[opt.effect] then
              apply(node, opt.effect); local o = recalc()
              local s = (o.TotalDPS / bD - 1) + (o.TotalEHP / bE - 1)
              if okAll(o) and s > bestS + 0.002 then best, bestS = opt.effect, s end
            end
          end
          if best then apply(node, best) end
          recalc()
          if best ~= cur then log("MASTERY", node.dn, txt(cur), "->", txt(best), string.format("%+.1f%%", bestS * 100)) end
        end
      end
    end
  end
  show("+mastery optimise")
end
local out = os.getenv("SAVE") or (D .. "\\plan_tree_" .. FROM .. ".xml")
local fh = io.open(out, "wb"); fh:write(build:SaveDB("plan")); fh:close()
log("SAVED", out)
