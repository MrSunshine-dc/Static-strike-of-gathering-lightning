-- Run ON A REFERENCE BUILD. Puts MY gear, config, unique jewels and gem levels onto THEIR tree,
-- then trims their tree to my point count. Answers: "how much of their DPS is their tree?"
-- Needs export.lua run on my build first (pob.ps1 -lua export -tag <MYTAG>), which leaves export_<MYTAG>.txt, items_<MYTAG>.txt, jewels_<MYTAG>.txt in the workspace.
-- env: MYTAG (my export tag, default "mine"), GEARFILE (default items_<MYTAG>.txt), TARGET (points incl. masteries; default my PTS),
--      KEEP_JEWELS=0 to skip moving my unique jewels, SKIP_CFG=1 to keep their config.
local spec, itemsTab = build.spec, build.itemsTab
local D, MY = os.getenv("EXP_DIR"), os.getenv("MYTAG") or "mine"
local function recalc() build.buildFlag = true; build.calcsTab:BuildOutput(); return build.calcsTab.mainOutput end
local function isPt(n) return not n.ascendancyName and n.type ~= "ClassStart" and not n.isProxy and n.type ~= "Mastery" end
local function tot() local c = 0 for id, n in pairs(spec.allocNodes) do if not n.ascendancyName and n.type ~= "ClassStart" and not n.isProxy then c = c + 1 end end return c end
local function rd(p) local fh = io.open(p, "rb"); if not fh then return nil end local s = fh:read("*a"); fh:close(); return (s:gsub("\r\n", "\n")) end
local function show(tag, o) log(tag, string.format("DPS=%.1fM EHP=%.0f life=%d res=%d/%d/%d chaos=%d str=%d/%d dex=%d/%d int=%d/%d pts=%d block=%d/%d supp=%d mana=%s",
  o.TotalDPS / 1e6, o.TotalEHP, o.Life, o.FireResist, o.ColdResist, o.LightningResist, o.ChaosResist, o.Str, o.ReqStr or 0, o.Dex, o.ReqDex or 0, o.Int, o.ReqInt or 0, tot(), o.BlockChance or 0, o.SpellBlockChance or 0, o.SpellSuppressionChance or 0, tostring(o.ManaUnreserved))) end
local exp = rd(D .. "\\export_" .. MY .. ".txt") or error("missing export_" .. MY .. ".txt - run: pob.ps1 -build <mine> -lua export -tag " .. MY)
show("THEIRS", recalc())
-- 1) my gear
local gear = rd(D .. "\\" .. (os.getenv("GEARFILE") or ("items_" .. MY .. ".txt")))
for block in (gear .. "\n#####\n"):gmatch("(.-)\n#####\n") do
  local label, text = block:match("^LABEL:([^\n]*)\n(.*)$")
  local slot = label and label:match("@(.+)$")
  if slot and itemsTab.slots[slot] then
    local item = new("Item"):Item(text); item:NormaliseQuality(); item:BuildAndParseRaw()
    itemsTab:AddItem(item, true); itemsTab.slots[slot]:SetSelItemId(item.id)
  end
end
show("MYGEAR", recalc())
-- 2) config: first report what each of THEIR differing config keys is worth, then switch to mine
if os.getenv("SKIP_CFG") ~= "1" then
  local mycfg = {}
  for k, v in exp:gmatch("CFG\t([^\t\n]+)\t([^\n]*)") do mycfg[k] = v end
  local function conv(v) if v == "true" then return true elseif v == "false" then return false elseif tonumber(v) then return tonumber(v) end return v end
  local base = recalc().TotalDPS
  for k, v in pairs(build.configTab.input) do
    if mycfg[k] ~= tostring(v) then
      build.configTab.input[k] = mycfg[k] and conv(mycfg[k]) or nil; build.configTab:BuildModList()
      local r = recalc(); log("CFGDIFF", k, tostring(v) .. " -> mine " .. tostring(mycfg[k]), string.format("dps%+.1f%%", (r.TotalDPS / base - 1) * 100))
      build.configTab.input[k] = v; build.configTab:BuildModList()
    end
  end
  for k in pairs(build.configTab.input) do build.configTab.input[k] = nil end
  for k, v in pairs(mycfg) do build.configTab.input[k] = conv(v) end
  build.configTab:BuildModList()
  show("MYCFG", recalc())
end
-- 3) my unique jewels (Watcher's Eye, timeless, etc.): same-named jewel's socket in their tree, else same socket id if allocated
if os.getenv("KEEP_JEWELS") ~= "0" then
  for l in (rd(D .. "\\jewels_" .. MY .. ".txt") or ""):gmatch("[^\n]+") do
    local id, raw = l:match("^JEWEL\t(%d+)\t(.*)$")
    raw = raw and raw:gsub("\\n", "\n")
    if raw and raw:find("Rarity: UNIQUE") then
      local it = new("Item"):Item(raw); it:BuildAndParseRaw()
      local target
      for sid, sock in pairs(itemsTab.sockets) do local t = itemsTab.items[sock.selItemId]; if t and spec.allocNodes[sid] and t.title == it.title then target = sid end end
      if not target and spec.allocNodes[tonumber(id)] and itemsTab.sockets[tonumber(id)] then target = tonumber(id) end
      if target then
        itemsTab:AddItem(it, true); itemsTab.sockets[target].selItemId = it.id; spec.jewels[target] = it.id
        spec:BuildAllDependsAndPaths(); show("MYJEWEL " .. (it.title or "?") .. "@" .. target, recalc())
      else log("NOSOCKET", it.title or "?", "socket " .. id .. " not allocated in their tree") end
    end
  end
end
-- 4) gem levels like mine: same-named gems get my level/quality, others 20/20 (awakened 5, enlighten untouched)
local mygem = {}
for name, lvl, q in exp:gmatch("GEM\t([^\t\n]+)\t(%d+)\t(%d+)") do mygem[name] = { tonumber(lvl), tonumber(q) } end
-- Other groups are only capped at 20: low levels there are often deliberate (CWDT loops, level-1 auras for mana).
local function special(n) return n:find("Enlighten") or n:find("Empower") or n:find("Enhance") end
for gidx, g in ipairs(build.skillsTab.socketGroupList) do
  for _, gi in ipairs(g.gemList) do
    local m = mygem[gi.nameSpec]
    if m then gi.level, gi.quality = m[1], m[2]
    elseif special(gi.nameSpec) then -- leave
    elseif gidx == build.mainSocketGroup then gi.level = gi.nameSpec:find("Awakened") and 5 or 20; gi.quality = 20
    elseif gi.level and gi.level > 20 then gi.level = 20 end
  end
  build.skillsTab:ProcessSocketGroup(g)
end
show("MYGEMS", recalc())
-- 5) trim to my point count; repair attributes first
local target = tonumber(os.getenv("TARGET") or exp:match("PTS\t(%d+)") or "0")
log("TOTALPTS", tot(), "target", target)
local protect = {}
for id, sock in pairs(itemsTab.sockets) do if spec.allocNodes[id] and (sock.selItemId or 0) ~= 0 then protect[id] = true end end
local function okAttr(o) return (o.Str or 0) >= (o.ReqStr or 0) and (o.Dex or 0) >= (o.ReqDex or 0) and (o.Int or 0) >= (o.ReqInt or 0) end
local function okRes(o) return (o.FireResist or 0) >= 75 and (o.ColdResist or 0) >= 75 and (o.LightningResist or 0) >= 75 end
local function score(o, CD, CE) return (o.TotalDPS / CD - 1) + (o.TotalEHP / CE - 1) end
for iter = 1, 6 do
  local cur = recalc()
  if okAttr(cur) then break end
  local best, bestS
  for id, n in pairs(spec.nodes) do
    if not n.alloc and n.path and #n.path >= 1 and #n.path <= 3 and id < 65536 and not n.ascendancyName and n.type ~= "Mastery" and n.type ~= "Socket" then
      local set = {}; for _, pn in ipairs(n.path) do set[pn] = true end
      local o = calcFunc({ addNodes = set })
      local need = 0
      for _, a in ipairs({ "Str", "Dex", "Int" }) do if (cur[a] or 0) < (cur["Req" .. a] or 0) then need = need + (o[a] or 0) - (cur[a] or 0) end end
      if need > 0 then local s = need / #n.path + score(o, cur.TotalDPS, cur.TotalEHP) * 50; if not bestS or s > bestS then best, bestS = n, s end end
    end
  end
  if not best then break end
  local nm = {}; for _, pn in ipairs(best.path) do nm[#nm + 1] = pn.dn end
  spec:AllocNode(best); spec:BuildAllDependsAndPaths(); log("ADDATTR", table.concat(nm, " + "))
end
while target > 0 and tot() > target do
  local cur = recalc(); local CD, CE = cur.TotalDPS, cur.TotalEHP
  local bestScore, bestSet
  for id, n in pairs(spec.allocNodes) do
    if isPt(n) and not protect[id] and n.depends then
      local set, pts, ok = {}, 0, true
      for _, d in ipairs(n.depends) do if protect[d.id] or d.ascendancyName then ok = false break end set[d] = true pts = pts + 1 end
      if ok and pts >= 1 and pts <= tot() - target then
        local o = calcFunc({ removeNodes = set })
        if (okAttr(o) or not okAttr(cur)) and (okRes(o) or not okRes(cur)) then
          local loss = -score(o, CD, CE) / pts
          if not bestScore or loss < bestScore then bestScore, bestSet = loss, set end
        end
      end
    end
  end
  if not bestSet then log("STUCK", "cannot trim further without breaking res/attributes") break end
  local names = {}
  for d in pairs(bestSet) do names[#names + 1] = d.dn; if d.alloc then spec:DeallocSingleNode(d) end end
  spec:BuildAllDependsAndPaths(); log("TRIM", table.concat(names, " + "))
end
show("FINAL", recalc()); log("TOTALPTS", tot())
local nb = {}
for id, n in pairs(spec.allocNodes) do if n.type == "Notable" and not n.ascendancyName then nb[#nb + 1] = n.dn end end
table.sort(nb); log("NOTABLES", table.concat(nb, "; "))
