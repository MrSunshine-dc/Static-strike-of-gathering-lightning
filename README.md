# Static Strike of Gathering Lightning

Path of Exile 1 build work for a Slayer using Static Strike of Gathering Lightning (dagger + shield).

## Claude Code skill: `poe-pob-optimizer`

`.claude/skills/poe-pob-optimizer/` is a Claude Code skill that runs **Path of Building Community headlessly** so every DPS/EHP number comes from PoB itself. Claude loads it automatically when you open Claude Code in a clone of this repo (or invoke it with `/poe-pob-optimizer`).

What it does:
- summarise a build from a PoB code, export its items/jewels/config/gems
- compare with reference builds fairly (their tree with *your* gear, config, unique jewels, gem levels and point count)
- move a reference tree + cluster jewels onto your build and re-pick masteries
- swap candidate items one at a time, stack upgrades cumulatively, save a new PoB code
- search the PoE trade site (instant buyout by default), price check, and rank listings by DPS/EHP gain per divine

### Requirements
- Windows with Windows PowerShell 5.1
- Path of Building Community installed. Default path is `B:\random progreams\pob\Path of Building Community`; set `POB_DIR` if yours is elsewhere:
  ```powershell
  [Environment]::SetEnvironmentVariable('POB_DIR', 'C:\path\to\Path of Building Community', 'User')
  ```

### Use it on another PC without this repo
Copy `.claude/skills/poe-pob-optimizer` to `%USERPROFILE%\.claude\skills\poe-pob-optimizer`.

### Quick manual use
```powershell
$S = '.claude\skills\poe-pob-optimizer\scripts'
& "$S\pob.ps1" -build .\mine.code -lua summary          # paste a PoB export code into mine.code first
& "$S\pob.ps1" -build .\mine.code -lua export -tag mine
```
See `.claude/skills/poe-pob-optimizer/SKILL.md` for the full workflow.
