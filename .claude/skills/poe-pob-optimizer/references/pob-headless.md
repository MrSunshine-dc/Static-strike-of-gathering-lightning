# Headless PoB: internals and pitfalls

Read this before writing a new Lua script for `pob.ps1 -lua <path>`.

## Contents
1. How the host works
2. Globals available to scripts
3. Recipes (recalc, swap an item, equip permanently, gems, config, tree, masteries, jewels, save)
4. Pitfalls that cost hours last time
5. Output fields worth knowing

## 1. How the host works
- `run.ps1` compiles `LuaHost.cs`, which loads PoB's own `lua51.dll` (LuaJIT) and runs `headless.lua` with the PoB install as the working directory. `headless.lua` stubs the SimpleGraphic API, boots `Launch.lua`, loads the build XML and logs `BASE` stats.
- If `-items` is given, every LABEL block is swapped into its `@slot` one at a time via `calcFunc({repSlotName, repItem})` and logged as an `ITEM` line. Nothing is equipped permanently.
- Then the `-extra` Lua script runs with `build`, `calcFunc`, `log`, `stats` as globals. Errors appear as `EXTRAERR` in the log, so always grep for it.
- **One build per process.** `pob.ps1` spawns a fresh `powershell.exe` each time. Do not try to load two builds in one run.
- The PoB install path comes from `-pob`, then `$env:POB_DIR`, then the default in `run.ps1`. When PoB updates, nothing needs changing. If PoB moves, set `POB_DIR`.
- Runs take ~10-40 s; a tree trim on a ref build can take several minutes. Give the shell tool a long timeout (600000 ms).

## 2. Globals
| name | what |
|---|---|
| `build` | the Build mode object: `build.spec` (tree), `build.itemsTab`, `build.skillsTab`, `build.configTab`, `build.calcsTab`, `build.characterLevel` |
| `calcFunc(opts)` | what-if calculator; `opts`: `addNodes={[node]=true}`, `removeNodes={...}`, `repSlotName=`, `repItem=`. Returns an output table without changing the build |
| `log(...)` | tab-joined line in the output log |
| `stats(o)` | the standard `TotalDPS=... EHP=... Fire=...` string |
| env | `EXP_DIR` (workspace), `EXP_TAG`, `HL_DIR` (scripts\lua), plus anything passed with `-vars @{}` |

## 3. Recipes
```lua
local function recalc() build.buildFlag = true; build.calcsTab:BuildOutput(); return build.calcsTab.mainOutput end
-- read a text file safely (strip CR!)
local function rd(p) local fh = io.open(p, "rb"); local s = fh:read("*a"); fh:close(); return (s:gsub("\r\n", "\n")) end

-- equip permanently (survives SaveDB)
local item = new("Item"):Item(text); item:BuildAndParseRaw()
build.itemsTab:AddItem(item, true); build.itemsTab.slots["Helmet"]:SetSelItemId(item.id)

-- gem level / swap gem in main group
local grp = build.skillsTab.socketGroupList[build.mainSocketGroup]
for _, gi in ipairs(grp.gemList) do if gi.nameSpec == "Trinity" then
  for id, g in pairs(build.data.gems) do if g.name == "Ruthless" then gi.gemId = id; gi.gemData = g; gi.skillId = g.grantedEffectId; gi.nameSpec = g.name end end
  gi.level = 21; gi.quality = 20 end end
build.skillsTab:ProcessSocketGroup(grp)

-- config
build.configTab.input["conditionKilledRecently"] = true; build.configTab:BuildModList()

-- tree nodes
local n = build.spec.nodes[id]; build.spec:AllocNode(n); build.spec:BuildAllDependsAndPaths()
build.spec:DeallocSingleNode(n); build.spec:BuildAllDependsAndPaths()
-- n.path = nodes needed to reach an unallocated node; n.depends = nodes that drop if this one is removed

-- mastery choice
local eff = build.spec.tree.masteryEffects[effectId]
node.sd = eff.sd; node.allMasteryOptions = false; build.spec.tree:ProcessStats(node); build.spec.masterySelections[node.id] = effectId

-- jewel into socket node id
build.itemsTab:AddItem(it, true); build.itemsTab.sockets[id].selItemId = it.id; build.spec.jewels[id] = it.id; build.spec:BuildAllDependsAndPaths()

-- save
local fh = io.open(path, "wb"); fh:write(build:SaveDB("plan")); fh:close()   -- then encode.ps1 -> PoB code
```

## 4. Pitfalls (each one silently produced wrong numbers before)
- **CRLF.** Lua on Windows writes CRLF in text mode. The item splitter matches `\n#####\n`, so CRLF files make item swaps silently do nothing. Open files with `"wb"` and strip `\r` when reading.
- **Relative paths** resolve against the PoB install folder, not the workspace. Always use `EXP_DIR .. "\\file"` or absolute paths.
- **`.selItemId = x` on a slot** is enough for calculations but is NOT saved by `SaveDB`. A saved plan then reloads without the new items. Use `slot:SetSelItemId(id)`.
- **Points.** Count passive points including masteries and cluster nodes, excluding ascendancy, ClassStart and proxies (that is what `export.lua` logs as `PTS`). Comparing without masteries made trees look 10+ points cheaper than they are.
- **Cluster jewels and DecodeURL.** Cluster nodes (ids >= 65536) only exist after the cluster jewel is socketed. Socket the jewels first, then `DecodeURL` three times with `BuildClusterJewelGraphs()` + `BuildAllDependsAndPaths()` after each pass. One pass dropped 14 points.
- **Mastery optimisers drop effects PoB doesn't model** (Culling Strike, "Frenzy Charge on hitting your Marked Enemy", many utility ones). Lock them with `MASTERY_LOCK`.
- **Rage needs `Condition:CanGainRage`.** Rage-on-hit sources (e.g. Gladiator's Heart Coven body part, some ascendancies) grant it; removing that source costs all Rage damage and PoB shows it as a large drop from an unrelated-looking item.
- **Reference builds' config is often inflated** ("Killed Recently", "Enemy Blinded", max charges, Shock values). Compare everything under the user's config (`transplant.lua` does this and logs `CFGDIFF` per key).
- **Low-level gems in non-main groups are often deliberate** (CWDT loops, level-1 auras). Don't blanket-set them to 20.
- **Attribute/res checks.** A plan must keep 75% elemental res and meet Str/Dex/Int requirements, otherwise PoB still computes DPS but the gear can't be worn.
- **PowerShell 5.1**: `Out-File`/`>` write a UTF-8 BOM; `decode.ps1`/`encode.ps1` handle that. `TrimEnd('}')` strips all trailing braces (use Substring). Adler-32 needs int64 math (fixed in `encode.ps1`).

## 5. Output fields
`TotalDPS` (main skill DPS shown in PoB sidebar), `CombinedDPS`, `FullDPS` (if set), `TotalEHP`, `Life`, `EnergyShield`, `ManaUnreserved`, `FireResist/ColdResist/LightningResist/ChaosResist` (+`...OverCap`), `Str/Dex/Int` + `ReqStr/ReqDex/ReqInt`, `BlockChance`, `SpellBlockChance`, `SpellSuppressionChance`, `Armour`, `Evasion`, `CritChance`, `CritMultiplier`, `Speed`, `PhysicalMaximumHitTaken` etc., charges `FrenzyChargesMax`...
