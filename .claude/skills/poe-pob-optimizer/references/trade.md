# PoE1 trade API cheat sheet

## Endpoints (no login needed)
- Search: `POST https://www.pathofexile.com/api/trade/search/<League>` with body `{"query":{...},"sort":{"price":"asc"}}` -> `{id, total, result:[listing ids]}`
- Fetch: `GET https://www.pathofexile.com/api/trade/fetch/<id1,...,id10>?query=<search id>` (max 10 ids per call)
- Stat ids: `GET https://www.pathofexile.com/api/trade/data/stats` (use `scripts/find_stat.ps1 "<regex>"`)
- Shareable link for the user: `https://www.pathofexile.com/trade/search/<League>/<search id>`
- Rate limits are strict: ~1.5 s between fetches for a few calls, ~4.5 s for long runs; on HTTP 429 wait 60 s. Send a normal browser User-Agent. Requests carry nothing about the user, keep it that way.
- Status: `{"option":"securable"}` = instant buyout (the user's preference), `"online"`, `"any"`.

## Query skeleton
```json
{"query":{
  "status":{"option":"securable"},
  "name":"Watcher's Eye", "type":"Prismatic Jewel",
  "stats":[{"type":"and","filters":[{"id":"explicit.stat_3556824919","value":{"min":10}}]},
           {"type":"count","value":{"min":2},"filters":[ ...ids... ]}],
  "filters":{
    "type_filters":{"filters":{"category":{"option":"jewel"},"rarity":{"option":"nonunique"}}},
    "trade_filters":{"filters":{"price":{"max":20,"option":"divine"}}},
    "misc_filters":{"filters":{"corrupted":{"option":"false"},"gem_level":{"min":21}}},
    "weapon_filters":{"filters":{"edps":{"min":300}}}
  }},
 "sort":{"price":"asc"}}
```
- Stat groups: `and`, `count` (at least N of), `weight` (weighted sum; sort by `"statgroup.0":"desc"`), `not`.
- Options-type stats (cluster enchants, timeless seeds) take `"value":{"option":<n>}`.
- Categories: `weapon.dagger`, `weapon.claw`, `armour.shield`, `armour.helmet`, `armour.chest`, `armour.gloves`, `armour.boots`, `accessory.amulet`, `accessory.ring`, `accessory.belt`, `jewel`, `jewel.cluster`, `jewel.abyss`, `flask`, `gem`, `tincture`; Coven body parts: `viscera` (if a category is rejected, look it up in `https://www.pathofexile.com/api/trade/data/filters`).

## Search file for trade_search.ps1
```json
[
  {"name":"shield clusters", "slot":"Jewel",
   "query":{"query":{"filters":{"type_filters":{"filters":{"category":{"option":"jewel.cluster"}}}},
            "stats":[{"type":"and","filters":[{"id":"enchant.stat_3948993189","value":{"option":8}}]}]},
            "sort":{"price":"asc"}}}
]
```
`slot` becomes the `@slot` of each LABEL and must be a real PoB slot name for swaps (`Weapon 1`, `Weapon 2`, `Helmet`, `Body Armour`, `Gloves`, `Boots`, `Amulet`, `Ring 1`, `Ring 2`, `Belt`, `Flask 1..5`, `Head`/`Body`/`Arm`/`Leg` for Coven parts). Jewels can't be swapped by slot; test them with a custom Lua script that sockets them (see pob-headless.md).

## Stat ids that were useful (PoE1, Dec 2026; verify with find_stat.ps1 if a search returns 0)
| stat | id |
|---|---|
| You and Allies within 5 metres deal # to # additional Cold Damage (Coven part implicit) | implicit.stat_2567747215 |
| #% increased Attack and Cast Speed (implicit) | implicit.stat_2672805335 |
| +1 to Maximum Frenzy Charges (implicit) | implicit.stat_4078695 |
| #% increased Attack Speed while holding a Shield | explicit.stat_3805075944 |
| +#% to Global Critical Strike Multiplier | explicit.stat_3556824919 |
| +#% to Melee Critical Strike Multiplier | explicit.stat_4237442815 |
| +#% Critical Strike Multiplier for Elemental Skills | explicit.stat_1569407745 |
| Melee Weapon Damage Penetrates #% Elemental Resistances (tincture) | explicit.stat_2499808413 |
| Large cluster enchant "...while holding a Shield" | enchant.stat_3948993189, option 8 |
| Cluster: Adds # Passive Skills | enchant.stat_3086156145 |
| Notables: Heavy Hitter 3640252904, Strike Leader 282062371, Feed the Fury 3944525413, Martial Prowess 1152182658, Prodigious Defence 1705633890, Fuel the Fight 3599340381 | explicit.stat_<n> |

## Prices
- Get the current divine price before converting chaos listings (poe.ninja currency page for the league via WebFetch, or ask the user). Last session it was ~172 chaos (Covens, Dec 2026) — stale by the next league.
- Report listing prices from instant-buyout results; quote the cheapest few, not the single cheapest (outliers/price-fixers exist).
