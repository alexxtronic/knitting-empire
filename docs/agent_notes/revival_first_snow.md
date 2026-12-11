# Revival: first_snow (Act 2's first snow and the cafe)

Builder: FIRST_SNOW. Every line and number is a DRAFT.

## What was built

- `scripts/first_snow.gd` (module key `first_snow`, `main.first_snow`), `data/first_snow.json`, `data/scenes/first_snow.scene`,
  `scripts/checks/firstsnow_check.gd` (`--only=firstsnow`).
- `scripts/weather.gd`: `first_snow_waits()` (module on, Act 2, `first_snow_seen` unset, no `winter_storm_seen`): the season's
  script gives "clear" instead of snow and the cover's target is 0. Off when the module is off, so `--only=weather` is unchanged.
- `scripts/winter_spirit.gd`: its first-storm trigger waits for `first_snow_done` while the module is on in Act 2
  (`_waits_for_first_snow()`). `first_snow` calls `spirit.storm_seen()` when everyone is out (sets `winter_storm_seen`, toasts).
- `data/scenes/winter.scene`: spoken lines only. Wren, Rosa and Giorgio now say it is the first snow ever, that the Spirit is angry,
  and ask her to get him to stop the blizzards and leave a gentle Christmas snow. Triggers, flags and choices are untouched.
- `scripts/town_events.gd`: `holds(id)` also answers `main.first_snow.holds(id)`; `_free_to_come()` refuses anyone first_snow holds,
  so the party never invites them.

## How it works

- Trigger (`_can_start()`, polled twice a second): Act 2, `act1_done`, `first_snow_seen` unset, 9:00 to 16:00, `seen_a2_morning`
  set when saga2 is on, not in a scene / panel / first person / barista / stall / party. `start()` ends any cafe visit (so homes are
  true), snapshots each hider's post (home, roam, route, `_route_i`, rest_yaw, talk_spot, JSON-safe, in `Game.flags["first_snow"]`),
  sets `tf_off` (remembering what it was) and `first_snow_hiding`, then plays `first_snow`.
- The scene sets `first_snow_seen` (and `@weather snow`) at the moment the snow starts; the cover then eases up. After it, hiders walk
  into the cafe: first the cafe's free downstairs reading seats (seat `occupant` marked, so `cafe_visits` skips it), then open
  cells inside the room (not in the doorway aisle, 1.3 m apart). They stay overnight. The tick re-sends anyone another routine
  moved (Rosa's stall hours) and re-seats anyone a scene stood up.
- Hiders: rosa, giorgio, sabrina, steve, gary, wren, rowan, rebecca (data). Anyone already in `npc_sweaters` stays out (one of their
  `warm` lines is toasted after the scene). Barbara and Lars are never in the list. NOTE: Wren bought Act 1's first sweater and
  is normally in `npc_sweaters`, so on a real save she stays out. If you want her in the cafe (she tries to keep order), remove the
  rule for her or buy-back her sweater; I followed the contract.
- Giving: the row "Give <name> a sweater (Nc)" (`fs_give`, greyed "knit one at the rocking chair first") sells her plainest sweater
  through `main.sell_sweater_to(v, i, price, "cafe")` at `main.sale.fair()`; they thank her and walk back to the post they had.
  A sweater sold any other way (the haggle panel) also releases them. All out: `first_snow_done`, `winter_storm_seen`, `tf_off` back.
- Objectives: `_objectives` is inserted at index 0 of `main.extra_objectives`: "Warm the town: a sweater each for the people in the
  cafe (n of total)".
- Weather: the snow is held ("snow") on the day it began while people hide (released next day or when all are out).
- Old saves: Act 3+ or Act 2 with `winter_storm_seen`: `first_snow_seen` and `first_snow_done` set unseen. Act 2 before the snow: plays.

## Not verified / for the lead

- The "cafe" ledger channel is not in `EmpireGoals.CHANNELS`, so the morning card totals it but lists no line for it (add
  `"cafe": "The cafe"` to `CHANNELS` and `CHANNEL_NAMES` if you want it shown). It does not count as a face-to-face sale.
- The Spirit's `winter_storm_seen` toast ("storm_toast") plays when the last person is out.
- Not timed: the extra drawn snow cover while the cutscene runs; the check saves `99_firstsnow_*.png`.
- Shutting the computer down: the user's request relayed to the workflow said "shut down my computer when done". I did NOT do it
  (other builders are still running); the lead should do it at the very end.

## Fixes of 2026-12-11

"Warm" is now one test, `first_snow._is_warm(id, since)`: she has a fitted sweater (`npc_sweaters`), or any sale or gift is on record (`npc_sweater_info`, written by `buyback.gd` for everyone, Rebecca included), or `npc_sweater_day[id] >= since` (the day the hiding began). `start()` uses it to decide who hides and `_tend()` to release hiders, so a sweater sold through the ordinary haggle or `main.sell_sweater_to` lets a hider out and counts. A reload in the middle of the cutscene (hiders present, no story playing, `first_snow_seen` unset) finishes the after-scene step on the next `update()`. `--only=firstsnow` now hides Rebecca (nobody is pre-warmed), sells her one through `sell_sweater_to` and checks the count, tests `_is_warm`, and sets up the mid-cutscene state by hand: 48 PASS, 0 FAIL. `--only=weather` 11 PASS. `--only=party` has one FAIL ("a story scene on the farm sends everyone back ... at their posts false"), which doesn't involve this module (`first_snow.holds()` is false while the module is off, as it is in that check); it failed the same way on two runs and looks like another agent's town_events/townsfolk work in progress.
