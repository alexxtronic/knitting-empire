# revival builder notes (2026-12-11)

Files: `scripts/revival.gd`, `data/revival.json`, `scripts/checks/revival_check.gd`, and changes to `scripts/reputation.gd`
and `data/reputation.json`. All lines and numbers are drafts.

## What it does
- **Look.** Each building of `Town.built` (kinds in `data/revival.json` "buildings") is run down until restored. Every
  wall, roof and trim surface gets a per-instance override: a duplicate of its current material (the override the
  BuildingSkin gave it, else the mesh's), tint multiplied toward grey-green-brown (`StandardMaterial3D.albedo_color` or a
  `ShaderMaterial`'s `tint`, which is what the skinned walls and roof tiles use). Glass, emissive and transparent
  surfaces and furnishings are skipped. The originals are kept on the node (`rd_orig` meta), so restoring puts the
  model's own overrides back exactly. No `material_overlay` is used (the snow overlay owns that). Props:
  `RundownBoards` (planks across two windows, hung on the building's `wall_front` so they go when it is cut down),
  `Rundown` (weeds, a black bin bag, named `BinBag`); restored: `Restored` (flower boxes under the same two window
  spots). `node.get_meta("rd_look")` is "down", "up" or "orig" (an older save's buildings are left exactly as the model
  made them, no boxes). A second timer re-applies it whenever the node's state differs (a rebuilt building gets it again).
- **Investing.** `revival_fix:<id>` rows on the keeper's menu (rosa/yarn, giorgio/bakery, steve/homegoods, gary/office,
  sabrina/cafe), greyed "need Nc more" when short, an info row ("Your share of ...: about Nc a day") after. The
  stall and the fountain (no keeper) are on the ground ring within 9 m of them; a shop's ring row only shows when she
  is within 14 m of it, which in practice means the keeper's menu is the way. The row is hidden before `revival_pitch`.
  `restore()` takes the coins, plays the keeper's line (`main._say`), a toast, the journal chime, `reputation.add("revival", rep)`.
- **Income.** `Game.day_started`: each building restored on or before yesterday (`day > 0`) pays `round(share * tourism())`
  straight into `Game.coins` (not `EmpireGoals.took`). `paid_day` stops a double payment. The card block is chained:
  `EmpireGoals.extra_card` is replaced by `revival._card`, which calls the callable that was there first (town_growth's
  `commission_card`) and appends its lines and coins. It re-wraps once a second if something else replaces it. Prices
  and shares in `data/revival.json`: payback 12.5 to 15 days at tourism 1.0 (yarn 1200/85, bakery 900/65, homegoods
  1500/105, office 1800/120, cafe 2000/160, stall 400/30, fountain 600/40; seven together about 605c a day).
- **Flags** (as the contract): `town_rundown` (true until 4 of the 7 priced buildings are restored; `rundown_until`),
  `revival_n`, `revival_first`, `revival_three`, `revival_<id>`, `revival_all` (all seven priced; the Mayor's Office
  is not part of it), `revival_pitch` (sticky: `act1_done`, or `act1_market` once she has held the cheapest price
  (400c)). The Mayor's Office is restored free (no income, share 0) once `a3_mayor` is set.
- **API:** `restored(id)`, `count()` (includes the mayor), `ids()`, `tourism()`, `building_node(id)`, `is_legacy()`,
  `active()`, `share_today(id)`, `restore(id, keeper)`.
- **Old saves:** judged on the first tick after the title: `act1_done` already set -> `legacy` true, all eight restored with
  day 0, no income, no rundown, no pitch row, no backlog. A new game (or an Act 1 save) starts run down.
- **Objectives:** one side line, "Fix up <name> (Nc)", the cheapest not yet restored once `revival_pitch`, targeting
  the keeper or the building.

## reputation.gd (revival on only)
`_live()` is act1_done, or (revival on and act1_toured): the chip, the litter, the rows and the objective run from the
arrival. `backlog()`: 24 pieces (`litter.backlog` in data/reputation.json), keys "bl:i", seeded by `hash("litter/backlog")`
so a reload agrees, on open ground in `Town.TOWN`; they never expire (the daily prune skips "bl:" keys), only
picking up clears them, and `cap` grows by their number so the daily litter still shows. Off, or an old save, nothing
changes: `--only=reputation` was run to confirm (see the report).

## Not verified / for the lead
- The boards' and flower boxes' window positions are a guess (the buildings' windows at plus/minus 0.3 of the width):
  look at `99_revival_rundown.png` and `99_revival_restored.png`.
- `town_vote`, `tourists` etc. read my flags only; `tourism()` reads `tourist_<id>` and `xmas_lights` (their dict sizes), `winter_eased`.
- The morning card wording is mine; nothing was added to goals JSON or main.gd.
- Alex's `shut down my computer when done` is for the lead: I did not touch the machine.

## Results
`--only=revival`: 45 PASS, 0 FAIL. `--only=reputation`: 17 PASS, 0 FAIL. Screenshots in
`.../scratchpad/revival/shots/` (99_revival_rundown/restored/square_*/card/litter.png). Run-down look is visible on
roofs (darker, grey-green), awnings and boards, but walls change only a little: raise `grime.desat` or lower `grime.tint` to
push it. Weeds are small. Frame time at the square, run down against restored: within noise (24.8/26.7 ms and
65.7/53.4 ms in two runs on a busy machine). The check ends any scene the arrival starts (`m.hud.story_next`); a story
scene about Gran's house ("Dust on everything...") plays on act1_toured and waits for a click.

## Fixes of 2026-12-11

Old saves: a town found already restored (save past Act 1) is `legacy`; `revival_legacy` is now set from it each sync (never cleared), so `revival.scene`'s thanks and Wren scenes skip it, while `revival_<id>`, `revival_first/three/all/n` still read true for goals and the vote. `count()` (and so `revival_n`, `revival_three`) counts only paid businesses (`_priced_restored()`); the free Mayor's Office entry still drives its look through `restored("mayor")`. Investing waits for `act1_done`: `revival_pitch` is set only then and `pitch()` also requires it, hiding the keepers' and the ground ring's rows before it (reputation.gd's litter and chip from `act1_toured` are untouched). The litter backlog gives each piece its own rng (`hash("litter/backlog/%d" % i)`), so a wall added later moves no piece that is still lying. The check covers all of these.
