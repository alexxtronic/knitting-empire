# The town revival: Acts 1 and 2 (design, 2026-12-11)

Alex, 2026-12-11 (two messages; quoted in the session, summarised here):
- When Nora arrives, Maple Grove has litter everywhere, its buildings are messy and its people unhappy. It
  used to be a beach town full of summer visitors; they stopped coming once the snow and cold came.
- Paying coins to fix up a building makes her an investor with passive income from it. The starter town is
  her first town to fix up; ultimately she owns every building and is elected mayor.
- The current mayor is upset. Every month in game the town votes on its mayor. She is probably voted in by
  the end of Act 2 if she has picked up litter, hired grannies and kids, and restored the local businesses.
- People talk about the town's state when she first arrives (it used to be nice, someone should fix it),
  and about investing in their businesses as she starts earning from her knits.
- A main plot: working with the Spirit of Winter so he stops snowing on the town.
- Sweaters are how she saves it: knitted for people so they don't mind the snow, and tourists come to see it
  as a cozy Christmas getaway.
- The first snow is a dramatic cutscene: everyone upset ("this never usually happens"), they all run into
  the café to hide from the cold, and she has to knit each of them a sweater, one at a time, before they
  come out.
- Christmas lights: bought with coins for the businesses and for any tree while it snows; each makes the
  town cozier and raises the town's perception (reputation) a little.
- The four townsfolk with Alex's Hyper3D models (Theo the skater, Hank the old hippie, Dev, Marcus) are not
  in town at the start: they arrive as tourists, upset at all the snow, asking for sweaters to survive the
  cold.

Every line, name and number in this rework is a DRAFT until Alex approves it.

## How the two messages fit (decisions, flagged to Alex)

- **Why it snows.** In the last few years the Spirit of Winter's cold crept down from Frostfell: grey,
  chilly summers, and the tourists stopped coming. Snow had never fallen on the town itself. In Act 2
  (fixed Winter already) it does, for the first time: that is the dramatic first snow.
- **What the Spirit plot wins.** Not "no snow ever": his blizzards stop, and gentle snow is left for
  Christmas, so the town has its summer beach back in later acts and a cozy Christmas now. The existing
  quest (the cauldron, Thistle's curse, `winter_eased`) stays; its framing changes. Act 3's reconciliation
  (the storms in the mountains, a feud) stays as it is.
- **The mayor is Wren.** She has run the town, unelected, for a very long time (Act 2's secret). Her being
  "upset" is pride and grief that a newcomer is fixing what she let go; it softens at Act 2's fountain
  confession, and when she loses a vote she concedes with grace and becomes deputy (Act 3, as before).
  The monthly vote comes from an old town charter the townsfolk invoke once Nora gives them hope.
- **A month is 28 days** (a season, and the act skip). Votes are on every day that is a multiple of 28,
  from the first after `act1_done`; a vote day the act skip jumps over is held on the new act's first
  morning. That gives about three votes by the end of Act 2. The monthly vote is an Acts 1 and 2 system;
  if she hasn't won by Act 3, Act 3's existing path (Wren asks, hand-over or election) still makes her mayor.
- **Investing.** Restoring a building costs coins (priced to the Act 1 and Act 2 curve, paying back in
  about two weeks) and pays her a share of its takings every morning; the takings grow with the town
  (reputation and tourism). Act 3's existing shares (`towns.gd`, 20,000c to 40,000c) read as buying the
  rest of it: "ultimately she owns every building". This is passive income that isn't a sweater, by
  Alex's word.

## The flags and functions everyone shares (the contract)

Modules are made by `main._add_revival_modules()`: `main.revival`, `main.town_vote`, `main.first_snow`,
`main.xmas_lights`, `main.tourists`. Each script `extends Node`, has `var main: Node` (set before it is
added) and `static var on := true`, and in `_ready()` sets `on = bool(main.module_on.get("<key>", true))`.
Off, a module does nothing per frame and adds no rows. Checks: `scripts/checks/<name>_check.gd`, run with
`--only=<name>` (revival, townvote, firstsnow, xmaslights, tourists; `revival_all` turns every module on). They are OFF
for every other check, `--only=journey` included, so the existing checks run unchanged.

Hooks in main (no module edits main.gd): `extra_rows` (v) and `extra_actions` (v, id), `extra_ground_rows`
(g) and `extra_ground_actions` (id, g), `extra_tree_rows` (tree) and `extra_tree_actions` (id, tree),
`extra_objectives` (), `extra_panels` (), `Acts.extra_shift` (days). Talk lines go through `main._say()`.

Flags (in `Game.flags`; scenes test booleans only):
- `town_rundown`: true from the arrival until the town is mostly restored (revival.gd keeps it).
- `revival` (dict, revival.gd's own state): `restored` {building id: day}, `takings` (yesterday's card).
- `revival_first`, `revival_n` (count), `revival_three` (3 or more restored), `revival_<id>` (true once
  that building is restored), `revival_pitch` (the keepers may talk about investing),
  `revival_all` (every business). Building ids: `yarn` (Rosa, model shop), `bakery` (Giorgio),
  `homegoods` (Steve, Builder's Delight), `office` (Gary, Willow Homes), `cafe` (Sabrina), `stall` (the
  market stall, Rosa), `fountain` (public, no keeper), `mayor` (the Mayor's Office: restored free when she
  becomes mayor).
- `vote` (dict, town_vote.gd's state); `vote_called` (the charter invoked), `vote_n` (votes held),
  `vote_last_nora`, `vote_last_wren`, `vote_won` (she has won one), `vote_day_due` (a scene may play the
  count). On a win town_vote.gd also sets the Act 3 contract: `a3_mayor` true, `a3_mayor_route` "elected",
  `a3_win_any` true, and `town_mayor_day`.
- `first_snow_seen` (the cutscene played), `first_snow_hiding` (people are in the café), `first_snow_done`
  (everyone is out), `cafe_rescued_<id>`.
- `xmas_lights` (dict: `b` building keys, `t` tree keys "kind@x,z"); `xmas_ok` (lights can be bought:
  Winter and `first_snow_done`).
- `tourist_<id>` (theo, hank, dev, marcus: arrived), `tourists_n`.
- `winter_eased` (existing: the Spirit's blizzards stopped).

Functions others call:
- `revival.restored(id) -> bool`, `revival.count() -> int`, `revival.ids() -> Array`, `revival.tourism() ->
  float` (1.0 and up: tourists arrived, lights strung, `winter_eased`), `revival.building_node(id)`.
- `town_vote.preview() -> Dictionary` {nora, wren, need, total, parts: [[label, n]]}, `town_vote.next_day()`.
- `first_snow.holds(id) -> bool` (a villager is in the café; other routines leave them be).
- `xmas_lights.count() -> int`.

## What each part does

1. **The run-down town** (revival.gd, data/revival.json). Each business looks run-down until restored:
   a dirty, faded tint on its walls and trim (per-instance material overrides, `BuildingSkin`), boards over
   some windows, weeds at its base, a bin bag or two. Restored: its own look again, with flower boxes.
   Litter from the arrival (reputation.gd: a starting backlog that only picking up clears; the chip from
   `act1_toured`).
2. **Investing** (revival.gd). The keeper's menu has "Fix up the Yarn Barn and invest (Nc)", greyed with
   the reason; the fountain and the market stall by the ground ring near them. Restoring pays, plays the
   keeper's line, raises reputation, swaps the look, and from the next morning pays her a share of its
   takings (a morning card). An Objectives side line points at the cheapest she can afford.
3. **The monthly vote** (town_vote.gd, data/town_vote.json, data/scenes/vote.scene). In Act 1 people
   grumble about Wren and an old charter nobody uses. The charter is invoked in Act 2 by the people she
   warmed (`first_snow_done`; `vote_called`). A count each month at the fountain (Barbara counts), Wren
   against Nora. 25 votes in all, 13 to win; Nora's are min(25, villagers but Wren with 4+ hearts (0-9)
   + restored buildings (0-7) + the reputation level (0-5) + grannies and kids hired (0-4)); Wren gets the
   rest. A side line shows the next vote's day and her count, a panel or card the breakdown.
   **Schedule:** `vote.next` is a due DAY in her save. The charter sets it 7 days on; after each vote it is
   that day + 28; `Acts.extra_shift` moves it with the act skip, so a skip never eats a vote or makes two
   in a row. A vote that falls due is held the next time she is free in the daytime (not in a scene,
   asleep, on the title). **Earliest win:** no vote is held before `a2_truth_told` (Wren's fountain
   confession) while saga2 is on; a due vote waits for it. **Early vote:** from `a2_truth_told`, once her
   count reaches 13, Barbara's menu has "Call a vote now (the charter allows it)", at most once every 7
   days. Votes stop once she has won. A win sets the Act 3 contract and plays Wren's concession (Wren
   offers to help; she becomes deputy in Act 3 as before). A loss plays a short line and the next date.
4. **The first snow and the café** (first_snow.gd, data/first_snow.json, data/scenes/first_snow.scene).
   **No snow lies on the town before it** (weather.gd: until `first_snow_seen`, the cover is 0 and nothing
   falls in Acts 1 and 2, while FirstSnow is on). On Act 2's first free morning (after `a2_morning` has played
   when saga2 is on; 9:00 to 16:00; not in a scene) it snows: a cutscene on the square, everyone upset
   ("this never happens here"), and they hurry into the café. Snow then lies as Act 2's winter always did.
   - **Who hides:** `hiders` in the data (draft: rosa, giorgio, sabrina, steve, gary, wren, rowan,
     rebecca). Barbara (the post) and Lars (the animals) don't. A sweater from Act 1 doesn't keep anyone
     out (changed after the review: most of the eight buy one in Act 1, and Alex said "all ... one at a
     time"); only someone who bought one that same day stays out.
   - **How:** borrowed the way town_events.gd borrows guests for a party (keep `home`, `roam`, `route`,
     `_route_i`, `rest_yaw`, `talk_spot`; set their home inside the café, seated or standing; put back
     when dressed), and `town_events.holds(id)` also answers true for them (one edit there), so suburb's
     bedtime, the café visits, the barista, the market stall, gossip and the party leave them be. They
     sleep in the café. The townsfolk stay home until it's over (`tf_off` held and put back as it was).
   - **Their menus work in the café:** Rosa still sells wool, Giorgio pastries and so on; Rosa's stall
     mornings wait. Story talk scenes still play there (a scene may walk them; when it ends they go back).
   - **The hand-over:** each hider's menu has "Give <name> a sweater (Nc)": her plainest sweater, sold
     through `main.sell_sweater_to(v, i, price, "cafe")` at `main.sale.fair()`; greyed "Knit one at the
     rocking chair first" with none. Dressed, they thank her, put it on and walk back out.
   - **Objectives:** first_snow's main line LEADS while people hide (it inserts its callable at index 0 of
     `main.extra_objectives`): "Warm the town: a sweater each for the people in the café (3 of 8)".
   - **The Spirit:** winter_spirit.gd's own first-storm trigger (`winter_storm_seen`, the gold stars on
     Wren, Rosa and Giorgio) waits for `first_snow_done` while FirstSnow is on; first_snow sets
     `winter_storm_seen` when everyone is out. winter.scene's ask lines become: the snow came because the
     Spirit is angry; ask him to stop the blizzards and leave a gentle Christmas snow.
   - All out: `first_snow_done`; the vote's charter, the lights and the tourists follow.
5. **Christmas lights** (xmas_lights.gd, data/xmas_lights.json). While `xmas_ok`: "String Christmas lights
   (Nc)" on a business (the ground ring near it) and on any tree (its menu). Bulbs along the eaves or in a
   spiral round the crown, twinkling, brighter at night; packed away outside Winter; a little reputation
   each.
6. **Tourists** (tourists.gd). After `first_snow_done`, one every couple of days: Theo, Hank, Dev, Marcus
   walk in from the town's way in (the bus stop), grumbling about the snow, and want a sweater (the red
   pin; `tf_want_<id>` set each day until they have one). They aren't in town before (townsfolk.json
   `"from_flag": "tourist_<id>"`, honoured only while Tourists is on, so `--only=townsfolk` is unchanged).
   Once dressed they say they came for Christmas and are staying. **Lore:** Marcus owns a holiday home in
   Bretton Oaks, empty since the snow came; his favour and the house sale (house_sale.gd) wait for
   `tourist_marcus` and are reworded so. Act 3's Pip story calls Pip's parent "his mum, June" instead of
   Marcus; Act 2's Steve lines about Hank's shed become a newcomer's shed.
7. **The words.** Act 1's arrival and hellos tell the town's decline; villagers' talk is unhappy about the
   town until their building is restored, then grateful; as she earns they raise investing; Wren is proud
   and prickly about it; the Spirit's ask scenes are about gentle snow for Christmas; Act 3's mayor scenes
   are skipped when she has already won.

## Decisions for old saves (each module)

A save the module has never seen (no state of its own) is judged on its first tick:
- **revival:** a save with `act1_done` already set keeps the town as it was: every building restored
  unseen, no income for them (`restored` days are 0, no card). A new game (or an Act 1 save before
  `act1_market`) starts run down.
- **town_vote:** `a3_mayor` already set: `vote_won` and votes over. Act 2 or later with
  `first_snow_done` (or marked done unseen): the charter is called now, the first vote 7 days on.
- **first_snow:** Act 3 or later, or Act 2 with `winter_storm_seen` already set: `first_snow_seen` and
  `first_snow_done` marked unseen, nobody hides.
- **tourists:** `first_snow_done` marked unseen, or Act 3 or later: all four already here (flags set);
  a save that already did Marcus's favour or owns his house: `tourist_marcus` set.
- **xmas_lights:** nothing to judge.

## Rules for the builders

- **One owner per file** (an agent edits only what it owns; ask the lead for anything else):
  - revival: `scripts/revival.gd`, `data/revival.json`, `scripts/checks/revival_check.gd`,
    `scripts/reputation.gd`, `data/reputation.json` (litter and the chip from the arrival while revival is
    on; `--only=reputation` unchanged with revival off).
  - town_vote: `scripts/town_vote.gd`, `data/town_vote.json`, `data/scenes/vote.scene`,
    `scripts/checks/townvote_check.gd`, `scripts/saga3.gd`, `data/saga3.json`, `data/scenes/act3.scene`
    (skip Wren's ask, the hand-over and the election when `vote_won`; June for Marcus).
  - first_snow: `scripts/first_snow.gd`, `data/first_snow.json`, `data/scenes/first_snow.scene`,
    `scripts/checks/firstsnow_check.gd`, `scripts/weather.gd`, `scripts/winter_spirit.gd`,
    `data/scenes/winter.scene`, `scripts/town_events.gd`.
  - xmas_lights: `scripts/xmas_lights.gd`, `data/xmas_lights.json`, `scripts/checks/xmaslights_check.gd`.
  - tourists: `scripts/tourists.gd`, `data/tourists.json`, `scripts/checks/tourists_check.gd`,
    `data/scenes/tourists.scene` (each arrival's few lines),
    `scripts/townsfolk.gd`, `data/townsfolk.json` (also the townsfolk's town-is-run-down and grateful
    lines), `scripts/house_sale.gd`.
  - words: `data/scenes/act1.scene`, `data/scenes/revival.scene` (new: each keeper's pitch to invest,
    once `revival_pitch`; thanks once `revival_<id>`; Wren's prickly reactions once `revival_first`),
    `data/dialogue.json`, `data/gossip.json`, `data/scenes/act2.scene` (Hank's shed lines only).
  - the lead: `scripts/main.gd`, `AGENTS.md`, `docs/`, the goals JSON files, `data/economy.json`.
- **Scenes:** change spoken lines only. Keep every `@set`, `@trigger`, `@requires`, `@if`, event name and
  `@goal` line exactly: Act 1's checks read the goal lines. New scenes go in new files or at the end.
- **`revival_pitch`:** revival.gd sets it once `act1_done` is set (Act 1's guided days need her coins for
  seed, yarn, the pen and rent; the rest of Act 1, about twenty days, is when she starts investing). The
  fix-up rows are hidden before it.
- **Old saves and scenes:** a town restored for an old save (`revival_legacy`) sets `revival_<id>` and the
  counts for goals and the vote, and revival.scene's thanks and Wren's reactions require
  `!revival_legacy`, so nobody thanks her for work she never paid for.
- **Counting:** `count()`, `revival_n`, `revival_three` and `town_rundown` count the businesses she paid
  for, never the Mayor's Office (restored free when she becomes mayor).
- **Income:** a restoration pays back in about 14 days at tourism 1.0 and never more than twice that;
  every restoration together stays well under Act 3's shares in the same shops (960 to 1,920c a day
  each). Prices are hundreds to about 2,000c. It goes straight into coins (not `EmpireGoals.took()`), on a
  morning card chained with the town's commission card (`EmpireGoals.extra_card` is one Callable: keep
  the one that was there and add to its result).
- **Lights:** bulbs are MultiMesh instances (emissive, twinkling by a per-instance phase), no OmniLights;
  at most 60 trees and every business; a tree's key is `Forage.key_of()`'s, its lights hidden while it is
  felled and dropped if it is cleared for good; packed away (hidden) outside Winter.
- **Godot:** one window at a time through the lock script; a new script needs its `.uid` (run the
  headless import through the lock script). If a run is ABORTED by a parse error in a file you don't own,
  wait a minute and run it again (another builder is mid-edit). Write each file in one go.
