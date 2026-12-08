# Reputation (agent `reputation`, 2026-12-08)

## AGENTS.md section

## The town's reputation: `scripts/reputation.gd`, `data/reputation.json` (2026-12-08)

- Alex, 2026-12-08: "a new town reputation meter will be in the top right, influenced by things like how many sweaters have been sold, how clean the town is (add a clean up litter mechanic with a grabber) and getting people jobs in the businesses". Every name, line and number is a draft.
- **The chip** sits left of the coin chip (placed every frame from `hud.coin_chip`, so it follows it): a code-drawn gold star, the level's name and a thin bar to the next level. Built by `reputation.gd` into `hud.root` (hud.gd itself is untouched). Hidden before `act1_done`, in a story scene, on the title, in the cinematic camera and asleep. A click opens the breakdown panel (left of the minimap; `main.extra_panels`; Esc or Close shuts it): each source's points of its cap, litter lying / picked / binned, the tidy streak, the grabber, and a Staff line.
- **API** (the bible's): `add(source, points)` (kept in `st()["bonus"]`, all of it capped together by `sources.bonus.cap`), `score()` 0..100, `level()` 0..5, `mult()` = `mult_min + level * mult_step`, 0.9..1.25. `breakdown()` lists the sources; `level_name()`.
- **Sources** (`sources`, each capped so none maxes it): face-to-face and stall sweaters (`EmpireGoals.stat("face_sales")`, lifetime), cleanliness, jobs found, her companies (`towngrowth.shops()`) and a hall, hamlets found, town parties joined (counted the day `party_joined` is today), good deeds (every truthy `Game.flags` key starting `deed_`), and `add()`'s bonus (the tidy streak adds to it as `tidy`).
- **Levels and perks** (`levels`: Sleepy, Pleasant, Charming, Renowned, Beloved, Legendary at 0/10/25/45/65/85): gaining one plays a toast, the journal chime and a flourish on the chip, and once per level its `perk`: a catalogue piece for nothing (`Game.flags["given"]`, through the item reveal), `Game.flags["rep_newcomers"]` += n (nothing reads it yet), and Wren's line. `st()["level"]` is the highest announced, `st()["perks"]` the ones given.
- **Litter**: `dropped(day)` seeds the day's pieces (`hash("litter/<day>")`): `base` + (`per_company` + `per_newcomer`) per company of hers + `event_extra` on a party day, on walkable, outdoor cells (`main._walkable`, not `main.building_at`) in `Town.TOWN` and within `near_company` of each company's door. `lying()` is the last `keep_days` days' drops less what she picked (`st()["gone"]`, "day:i" keys), up to `cap`; a reload agrees. Pieces are `Reputation.Litter` nodes (four kinds: cup, can, paper, bottle, plain shapes with a pulsing glint ring), a click box on layer 2 with `ke_actions` ("Pick it up"), hidden in scenes and past `cull`. Never in the world editor, the layout or the bag.
- **Picking up**: by hand, the row walks her there and `player.start_activity("Picking up litter", hand_secs)` costs `hand_energy`. With the grabber (`Game.flags["rep_grabber"]`, a flag, not a bag item; Steve's Tools tab through `main._shop`, `grabber.price` 45c) a left click on a piece within `grab_reach` snaps it up at once (`reputation._unhandled_input`, screen-space pick, no ring); sound is `needle_2` (a stand-in). Picked pieces are carried and go into any `trash_can` Furniture she walks within `bin_reach` of. Cleanliness = half the morning-smoothed value (`smooth`) + half how little lies now. A morning after a day she left none: `streak` += 1 and `streak_points` of bonus (up to `streak_cap`). Rebecca or Wren thanks her every `thanks_every` pieces.
- **Jobs**: a townsperson (`tf_*`) she has talked to on `talk_days` different days gets "Offer <name> a job at <company>…" while a company of hers has a free post (`jobs.posts` by kind). Taken: `st()["jobs"][vid] = {co, kind, name, day}`, a line and a toast, reputation, a Staff entry. **Record only: they don't move to the company** (townsfolk.gd's routines are another agent's ground). `sales_lift(f)` = 1 + staff × `sales_lift`, for the lead to wire.
- **Objectives** (`main.extra_objectives`, side): "Tidy up Maple Grove: N pieces of litter" when at least `heavy` lie (target the nearest piece), "Find someone a job at <company>" while a post is free (target its door).
- `Reputation.on` is off in the autotest but for `--only=reputation` (`scripts/checks/reputation_check.gd`, ~40 s, 17 checks): hidden before act1_done; the chip's place clear of the coins and the minimap; each source moving the score; a cap; mult/level ranges; a level gained with its perk; litter the same for the same day, on open ground outdoors; picking up by hand via the ring row; buying the grabber from Steve's row; a screen-space click finding a piece and the grab; the bin; a café company opened, two days' talk, two jobs filling its two posts, a third refused with no row; both objectives; the panel and Esc; a JSON save round trip. Saves `99_rep_hud.png`, `99_rep_litter.png`, `99_rep_grab.png`, `99_rep_panel.png`.
- Not built: townsfolk actually working at the company; newcomers' own litter (newcomers are approximated by company count); `rep_newcomers` read anywhere; a grabber model in her hand.

## For the lead to wire (files I may not edit)
- `town_growth.gd` `commission_for()`: multiply by `main.reputation.mult() * main.reputation.sales_lift(f)` (f the company furniture) when `main.reputation != null`.
- `sweater_sale.gd` `reserve()`: multiply the top price by `main.reputation.mult()` (it's 0.9 at level 0: consider `maxf(1.0, mult())` if a fresh Act 2 shouldn't pay less than today).
- `town_growth.gd` newcomers: add `int(Game.flag("rep_newcomers", 0))` to how many come.

## Models still needed
- Litter: cup, can, crumpled paper, bottle (plain shapes now).
- The litter grabber (none shown in her hand).

## Worked round / suspect
- The other agents' quests.gd was mid-edit for a while and blocked every run; it parsed by the end.
- Viewport in the lock script's runs is wider than 1280 (window scaling), so the check uses the viewport's own width.
- The level-up line uses `hud.show_dialogue` with Wren as speaker; if a story scene is about to start it may be overwritten.
