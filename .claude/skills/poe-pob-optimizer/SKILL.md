---
name: poe-pob-optimizer
description: Analyse and upgrade Path of Exile 1 builds by running Path of Building (PoB Community) headlessly on Windows — real PoB numbers for DPS/EHP, not guesses. Use whenever the user shares a PoB code or pobb.in link, asks how to raise DPS or EHP, wants to compare their build with reference/ladder builds, asks what to buy with a divine budget, wants items/jewels/cluster jewels/Coven body parts/flasks/tinctures/gems price-checked or ranked, asks whether a gem/tree/mastery/timeless-jewel change is worth it, or wants a new PoB code with a planned respec. Trigger even if they only say "my build", "my char", "PoE", "poe trade", "how do I get to 150m dps", or paste an export code.
---

# PoE1 build optimiser (headless Path of Building)

Every claim about damage or defence should come from PoB itself. This skill runs the user's real PoB install headlessly, so you can swap items, change gems/config/tree, and read the exact DPS/EHP PoB would show. Prefer measured numbers over game-knowledge estimates; when you can't measure something (PoB doesn't model it), say so.

Scripts live in `scripts/` next to this file (call it `$S`). Windows PowerShell 5.1 only.

## Setup (check once per session)
- PoB install: `$env:POB_DIR`, else default `B:\random progreams\pob\Path of Building Community` (must contain `lua51.dll`). If missing, ask the user where PoB is.
- Workspace: a folder in the scratchpad, e.g. `<scratchpad>\poe`. Put builds there. Anything the user should keep (final codes) goes in their stated location or is printed in chat.
- If the user is the same person as in `references/my-build.md`, read it for context — but their build has probably changed; always work from the code they give now.

## Core tool: `pob.ps1`
```powershell
& "$S\pob.ps1" -build <file.xml|file.code> [-lua <name|path>] [-items <LABEL file>] [-tag <t>] [-work <dir>] [-out <log>] [-vars @{K='v'}]
```
- A `.code` file (PoB export string saved to a file) is decoded to `<tag>.xml` automatically.
- Prints the log: `BASE` (stats as loaded), optional `ITEM` lines (one per swapped item), whatever the Lua script logs, then `DONE`. **Grep for `EXTRAERR`** — Lua errors don't fail the process.
- Give the shell call a long timeout (up to 600000 ms); tree work takes minutes.

Bundled Lua scripts (`-lua <name>`):

| script | run on | does |
|---|---|---|
| `summary` | any build | main skill gems, key stats, items per slot, jewels, keystones, notables, masteries, all socket groups |
| `jewels` | any build | level, tree/cluster point split, every socketed jewel with its mods |
| `export` | user's build, `-tag mine` | writes `items_<tag>.txt`, `jewels_<tag>.txt`; logs config (`CFG`), gems (`GEM`), points (`PTS`), level, charges. Needed by the tree scripts |
| `transplant` | a reference build, `-vars @{MYTAG='mine'}` | puts user's gear, config, unique jewels (Watcher's Eye, timeless…) and gem levels onto their tree; logs what each of their config keys was worth (`CFGDIFF`); fixes attributes; trims to the user's point count keeping res/attrs. Answers "how much of their DPS is tree vs gear vs config?" |
| `tree_export` | a reference build | `transplant` then writes `treeout_<tag>.txt` (tree URL + all jewels) |
| `tree_import` | user's build, `-vars @{FROM='<ref tag>'; MASTERY_LOCK='Culling Strike;Marked Enemy'}` | replaces tree+jewels with the treeout, re-optimises masteries (dps%+ehp%, keeps res/attrs), saves `plan_tree_<ref>.xml` |
| `stack` | any build, `-vars @{STEPS='<steps file>'}` | applies upgrades cumulatively and logs DPS/EHP after each; `TRY` steps are measured then reverted; `SAVE` writes XML. Format in the script header |

Other scripts: `encode.ps1 <xml> <out.code>` (XML → PoB code), `decode.ps1`, `trade_search.ps1`, `price_check.ps1`, `rank_candidates.ps1`, `find_stat.ps1` — see the workflow below and `references/trade.md`.

## Workflow

Adapt to the question; a "is X worth it?" needs only steps 1 and 4.

1. **Baseline.** Save the user's code to `mine.code`. Run `summary` and `export` with `-tag mine`. Note DPS, EHP, resists, attributes, points, and anything unusual (where Rage/charges/ailments come from, uniques that enable the build). Ask about the budget if they want purchases and haven't said.
2. **Compare with references** (when the user has other builds to compare, or asks why others hit harder). For each ref: `summary` (what they run), then `transplant` with `MYTAG=mine`. Read the stages: THEIRS → MYGEAR (gear gap) → MYCFG (config inflation) → MYJEWEL/MYGEMS → FINAL (their tree at the user's point count, with everything else the user's). The FINAL vs user's baseline is the tree's value. Rank refs by FINAL. Then diff notables/masteries/jewels/body parts/flasks of the best ones against the user's.
3. **Build the tree plan.** `tree_export` on the best ref, then `tree_import` on the user's build. Ask the user (or check their build) for masteries PoB undervalues and pass them in `MASTERY_LOCK`. Check `EMPTYSOCKETS` and that res ≥75 and attributes are met. List notables lost/gained and points to respec (regret orbs ≈ points refunded).
4. **Test individual upgrades.** Put candidate items in a LABEL file (`LABEL:<name>@<slot>\n<item text>\n#####\n`, LF line endings) — take them from refs' `items_<tag>.txt` (run `export` on the ref) or from trade — and run `pob.ps1 -items`. Each `ITEM` line is a one-at-a-time swap against the build. For gems/config/flasks-into-specific-slot use `stack` with `TRY` lines.
5. **Shop.** Write a search JSON and run `trade_search.ps1` (defaults to instant-buyout listings), then `rank_candidates.ps1 -chaosPerDiv <current rate>` to swap every listing into the build and rank by DPS%/EHP% with an `ok` flag (res/attrs still satisfied). Use `price_check.ps1` for quick "what does X cost" questions and `find_stat.ps1` to get stat ids. Respect the trade API rate limits (see references/trade.md).
6. **Stack and verify.** Write a steps file with the chosen upgrades in a sensible buying order (cheapest DPS-per-divine first) and run `stack` on the plan XML, ending with `SAVE`. Encode with `encode.ps1`, then reload the code with `pob.ps1 -lua summary` and confirm `BASE` matches the last step — this catches items that didn't persist.

## Reporting
Lead with the answer (can they reach the goal, at what cost). Then:
- A cumulative step table: step, DPS, EHP, cost — every number from a PoB run.
- Shopping list with real listing prices (cheapest few instant-buyout), in divine, plus regret orbs for respecs.
- Respec: notables lost / gained, mastery changes.
- Trade-offs PoB numbers hide: suppression/block changes, effects that need conditions (ignite, kills, charges), anything locked or not modelled.
- What was tested and rejected, briefly, so they don't wonder.
- Full absolute paths of the `.code` files (the scratchpad path is long; print it whole).

## Things that went wrong before (and why)
- Ref builds often show inflated DPS from config (Killed Recently, Blinded, max charges). Always compare under the user's config — `transplant` does.
- Gear usually isn't the gap; trees, cluster jewels and cheap rare jewels in cluster sockets often are. Test the tree before recommending expensive gear.
- Don't replace the item that grants a mechanic (e.g. Rage source) just because another item has bigger stats — check with a swap.
- The full list of headless pitfalls (CRLF, `SetSelItemId`, cluster decoding, point counting) is in `references/pob-headless.md`. Read it before writing new Lua.
- Treat the user's account/character details as private: nothing about them goes into trade queries or other web requests.

## References
- `references/pob-headless.md` — host internals, Lua recipes (items, gems, config, tree, masteries, jewels, saving), pitfalls, output fields. Read before writing custom Lua.
- `references/trade.md` — trade API endpoints, query skeleton, search-file format, known stat ids, rate limits.
- `references/my-build.md` — the user's character and the plan from 2026-12-07.
