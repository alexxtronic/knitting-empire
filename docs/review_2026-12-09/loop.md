# loop: the gameplay loop and how fun it is (reviewer `loop`, 2026-12-09/10)

Read only. Godot was not run. Tags: [measured] a tool printed it, [arithmetic] computed from data, [read]
read in code, data or a screenshot, [opinion] my judgement. Nothing in Acts 2 to 4 has been played by a
person, so every statement about how those acts feel is [opinion]. Money arithmetic is economy.md's (cited
as "economy §n"); the first two hours and tutorial design are onboarding.md's. Not repeated here.
`stress_loaded.txt` frame times were taken at a load average of 19 to 37 and contradict each other: only
its triangle and draw-call columns are used (100 penned animals: about 830k to 2.0M triangles, 590 to 930
draw calls; 400 fence edges changed in 503 ms, a grid rebuild 151 ms) [measured].

## 0. The loop as built, in one paragraph

Play the dog (Tab), click to run him at a wild animal, right-click to bark; at full fright it follows him
and walks into the nearest pen with room (`wildlife.gd:485-527`). Click a ready animal to shear or comb it
(`main.gd:2836` `shear_click`, 2.0 to 2.5 s). Put 2 or 3 units in the knit menu, play a 37-second rhythm
chart or watch a 6 to 20 s bar, see the sweater turn on a reveal screen. Sell it face to face (haggle
panel, one per buyer a day), at the stall (afternoons, 12c), on the web shop (set a price, post from the
mailbox within 48 game hours), or bulk-ship from the mailbox at 0.55 of fair. Spend on pens, land, dogs,
grannies and kids, towns. Everything after Act 1 adds income streams; very little adds new verbs.

## 1. The most fun ten minutes and the most tedious, as built

**Most fun [opinion, from code]: the first wild-fibre run, end of Act 1 / start of Act 2.** Tab to the dog,
gallop into the woods at 4.2 m/s (`dog.gd:62`), find a fox (shy 5.5 m, runs 2.6 m/s), bark: the "Fright"
bar fills, the fox bolts, chase, bark again; "Following!" goes green and it falls in behind him
(`wild_animal.gd` meter). Lead it home past the "3/5" label over the pen, click it with the shears cursor,
knit fox fluff with two lamb wool, and the reveal screen turns a Rare sweater with its own chime and glow
(`knit_reveal.gd`, `knit_done_rare.wav`). Then a red-pin buyer who wants fox fluff pays full price
(`sweater_sale.gd:298` `reserve()`). Every verb the game has appears once, each with feedback (meter,
label, cursor, chime, toast), and the yarn you chased is visibly the thing you sell. Playing the dog is
the game's most original idea (REVIEW_2026-11-30 said so too).

**Most tedious [read + arithmetic]: a mid-Act-2 "chore day" with 20 to 30 animals.**
- Shear: one click and a 2.0 to 2.5 s activity per animal plus the walk between pens; a kid does 6 a day
  (`workers.json` `shears_a_day` 6) [read]. 25 animals = 25 clicks, about 1 to 1.5 real minutes standing
  still, more walking [arithmetic, my estimate of walking].
- Knit 10 sweaters: on Common yarn the game always plays `cast_on`, the same 30-note chart
  (`knit.json` `song_difficulty` [1,2,3,4,4,4]; `data/songs/cast_on.json` 30 notes, `chart_seed` 1),
  to the same `placeholder.ogg` all four songs share (99.4 bpm, open since 16 Nov, REVIEW_2026-11-26 #13).
  Or watch the skip bar: 10 x 6 to 20 s = 1 to 3.5 minutes of bars [arithmetic]. Each knit ends on a
  reveal screen to dismiss.
- Sell: the fun modes are per sweater (walk to a buyer, open the panel, set a price; once per buyer a
  day). At ten a day this becomes the mailbox button at 0.55 of fair (`haggle.ship_share`, economy §2).
The scale the game asks for in Act 2 turns its three best verbs into repetition, and the fastest way to
get through it (sleep, section 5 RF1) skips the day entirely.

## 2. Top ten friction points, with evidence

| # | Rank | Friction | Evidence |
|---|---|---|---|
| F1 | SHOULD FIX | **Playing the knitting game can only help poor yarn and can only hurt the best yarn, and the ask screen doesn't say so.** Autopilot = the units' average; played = `max(game stars, average - 1)`. 5-star yarn: autopilot 5, played 4 or 5. 1-star yarn: autopilot 1, played up to 5. The ask reads "Skip the game and settle for ★★★★★?" with no warning. A good player turns every 1-star ball into a 4x sweater (star_price 0.6 vs 2.4), so animal stars stop mattering to the players most likely to care about them. | [read] `knit_craft.gd:113-118` `final_stars()`, `knit.json` `craft.game_floor` 1; thresholds 97% (easy) to 93% (hardest) for 5 stars, `knit_game.gd:47-52`; ask text `knit_game.gd:804`; `economy.json` `star_price` [0.6,0.8,1.0,1.5,2.4] |
| F2 | SHOULD FIX | **One chart per difficulty, one audio file, and the progress bar stops at 61%.** All 4 songs: `placeholder.ogg`, 99.4 bpm, `length` 60.27, but the last note is at 34 to 36 s and the song ends at last note + 1.6 s. The bar divides by `length`, so it ends at about 37 / 60.27 = 0.61. Levels 4, 5 and 6 (Legendary, Mythic, Fabled) all play `fair_isle`. | [read] `data/songs/*.json`; end test `knit_game.gd:474` (in the PLAYING state); bar `knit_game.gd:735`. [arithmetic] 30 / 48 / 87 / 157 notes |
| F3 | SHOULD FIX | **Catching has a skill ceiling in Act 1 and none after.** Dog gallop 4.2 m/s against the fastest animal's 3.2 (coyote); fright fades only 0.07 a second after a 2 s pause, so nothing escapes the meter; a caught animal stays caught until penned (`caught = false` only in `make_penned`), so leading home cannot fail. With a pack, every pack dog within 12 m barks from its own spot (`kennel.gd:206-222`): twelve dogs = up to twelve barks a click against a Fabled animal's 13. | [read] `dog.gd:62`, `wild_animal.gd:32-33,567`, `wildlife.json` `barks` {2,3,5,7,10,13}; [arithmetic] |
| F4 | SHOULD FIX | **The fun selling modes don't scale and the one that scales is a button.** Face to face is one sweater per buyer a day; the stall's customers are the cast and townsfolk (at most about 17, `market_stall.gd:254` `pool()`, nobody twice); the web shop needs a price picked per sweater. Bulk shipping at 0.55 (Rosa 0.6) is the only outlet for 10+ a day, and from Act 2 the dawn auto-ship does it with no input. | [read] `market_stall.gd:229-254`, `online_store.gd` (listing per sweater), `main.gd:4313-4335`; economy §2 |
| F5 | SHOULD FIX | **Shearing scales by clicks.** One click per animal per regrow; kids cap at 6 a day each, so 100 animals with 1 to 7 day coats need about 17 kids (economy §4 table) or a lot of clicking. No "shear the whole pen". | [read] `main.gd:3725` (2.5 s), `wild_animal.gd:337` (2.0 s), `workers.json` `shears_a_day` 6 |
| F6 | SHOULD FIX | **Happiness and love do nothing that pays.** Their only non-HUD readers are fitness (walk/run speed, `main.gd:2059-2060`) and a bonfire snapshot. Minigames, parties, bonfires, books and coffee all pay in happiness. Alex decided on 18 Nov that happiness gives up to 20% on sales (`docs/DIRECTION.md` "What the bars do"). Open three weeks. | [read] grep of `Game.happiness` / `Game.love` in `scripts/` (only checks and `bonfire.gd:447`) |
| F7 | SHOULD FIX | **A big house is decoration.** Nothing reads its size, rooms, floors or furniture except: a granny's own knitting chair indoors (`workers.gd:380-409`, two free chairs needed), wardrobes (10 sweaters each), seats and shelves for reading. The new knitted house pieces (`knit_home.gd`, 3469a95) are explicitly cosmetic; nothing counts them. No comfort or room score exists. | [read] grep for comfort/appeal/room_score: none; `knit_home.gd:1-10` header; readers of `knit_home` are build/placement only |
| F8 | SHOULD FIX | **The daily catch cap is either a wall or meaningless.** Act 1 allows 3 a day (`catch_per_day` [3,5,8,12] +1 per extra dog), while a pen of 5x5 holds 5; but the cap resets on `Game.day`, and sleep has no hour gate (RF1), so a player who sleeps at 6:00 gets another 3 in about 5 seconds. "He can only herd 24" (12 dogs x 2) never happens: Act 4's cap is 12 + 11 = 23. | [read] `wildlife.gd:317,328`, `game_state.gd:339-353`; [arithmetic] |
| F9 | NICE TO HAVE | **Every knit ends on a reveal screen to dismiss.** Lovely for the first few and the rare ones; at 10 to 14 a day it is a click each. The only off switch is the data's `reveal.on`. | [read] AGENTS.md "The finished-knit reveal" + `knit_reveal.gd`; [opinion] |
| F10 | NICE TO HAVE | **Long dead stretches with nothing new to want** (Act 1 days 13 to 25 for a strong player; Act 3 from about its day 15 to the end). See economy §6. From a fun angle: in those stretches the verbs are the same and the story's day gates (`a2_dayN`, `a3_dN`) are the only new content. | economy §6 [arithmetic]; `data/saga2.json` day_gates |

Still open from earlier reviews, in this slice [read]: the placeholder songs (16 Nov, 26 Nov #13); "Buy a
sheep" and `MAX_SHEEP` 6 (`economy.json` `max_sheep`, 16 Nov); happiness paying (18 Nov decision); the
knitting game's empty swatch box (30 Nov U4, `/tmp/ke_lead/95_knit_play.png`). Older items are a stronger
flag than new ones.

## 3. Alex's endgame, from a fun point of view

Alex wants: a ton of land, a massive house, about 100 animals, crazy expansion, two or three towns earning
passively. economy §4 shows none of it pays or is asked for. The fun-side question is different: **what
does the loop reward a player for doing, minute to minute, and does any of it get better at scale?**

**What it rewards instead [read + opinion]:**
- **Rarity, not size.** Price per sweater climbs 24x from Common to Fabled; per pen place only 4x (economy
  §4). The best play is ten rare animals, not a hundred.
- **Story flags.** Acts 2 to 4 end on flags (clues, mayor, needles, the Everlamb); `ready2` and the act
  goals ask for 3 catches, 5 face sales, 2 hamlets, a plot.
- **Towns.** A cafe earns 1,000c a day with nothing to do (economy §4). The towns are the endgame the
  numbers point at, and they are a menu, not a place she does anything in.
- **Skill: only in Act 1 and in the knitting game on poor yarn** (F1, F3).

**Nothing at scale is a spectacle or unlocks anything.** A herd of 100 is 10+ pens of animals standing in
squares. Twelve dogs are a conga line. A four-storey house has no visitor, no score, no use but chairs.
Nothing is only possible at 50 animals, 3 floors or 3 towns.

**What would make the expansion irresistible (fun side; the goals and price changes are economy §4 1-5):**
1. **Milestones you see.** At 10 / 25 / 50 / 100 animals, a cinematic flyover of her pens (the camera
   from `cinematic.gd` on a fixed orbit, 6 s) and a card naming the herd ("Fifty animals. The valley knows
   your name."), with a thing, not coins (a new dog coat, a barn piece, a herd bell). Size S to M.
2. **Things only scale unlocks.** e.g. at 25 penned animals of 5+ species, a "blend" knit: three different
   fibres in three slots roll a tier above the rarest (a rule beside `by_count`); at 50, Lars's "show"
   (the town event at 10-day steps, `town_events.gd`) judges her best animal of each species by stars and
   pays in reputation and a ribbon piece. Breadth then matters, which a big herd gives. Needs Alex on the
   rarity rule (he set "rarity from yarn alone" on 3 Dec).
3. **A reason for a big house that is play, not a stat.** Grannies already need a chair indoors. Make the
   room matter: a granny whose chair is in a room with a fireplace and two knitted house pieces knits
   `cozy_speed` faster; a bedroom of hers lets a granny live in, so she needs no wage day. Then the house
   is the factory floor and every new room is visibly more output. Uses `builder.compute()`, `workers.gd`
   `knit_hours()`, `knit_home`.
4. **Visitors to the house.** Turn `companies.json` `tourists_buy` on (coded, never tried) and send
   newcomers from her towns to her farm when it has a "showroom" (a room with a wardrobe and her knitted
   pieces), where they buy her listed sweaters. Her towns then feed her knitting instead of replacing it.
5. **Spectacle at scale, cheaply.** A "Great Round-up" day (a town event kind) when the catch cap doubles
   and the herd limit applies: twelve dogs driving 24 animals across the downs is the trailer shot the
   current caps never allow.

## 4. Twelve suggestions, ranked by fun per effort

| # | Size | Suggestion | Tied to |
|---|---|---|---|
| 1 | S | **Bed sleep only from 18:00** (a nap before), so a day can't be skipped in seconds. New `economy.json` `sleep.from_hour` 18; the bed row greyed "Not tired yet: from 6 PM" before it. Kills RF1 and gives the daily caps meaning. | `main.gd:3453`, `game_state.gd:339` |
| 2 | S | **Playing never lowers the knit**: `final_stars()` uses `maxi(game, stars_of(units))` (`craft.game_floor` 0). Skill then always lifts, never risks. Keeps rarity from yarn alone. | `knit_craft.gd:115-118` |
| 3 | S | **Progress bar to the last note** (`_last_time() + 1.6`, not `length`), and trim `length` in the four song files. | `knit_game.gd:735` |
| 4 | S | **Happiness pays as decided**: up to `happy_sale_bonus` 0.2 on `reserve()` above 50 happiness. Makes minigames, parties, books, coffee part of the loop. | `sweater_sale.gd:298`, DIRECTION.md |
| 5 | S | **"Shear every ready animal in this pen"** on a pen click: one activity of 2 s each, back to back. Keeps the single-click cursor. | `main.gd:2836`, `homestead.gd` |
| 6 | S | **Pack barks count less**: new `wildlife.json` `pack_bark_power` 0.35 per pack dog (12 dogs ~ 4.9 barks, not 12), so Mythic and Fabled stay a chase. | `kennel.gd:206-222` |
| 7 | S | **Auto-ship spares** the worn sweater, her own patterns and anything at or over `auto_ship_keep_stars` 4 unless she turns it off. | `main.gd:4335` |
| 8 | M | **Leading home can fail**: a follower more than 10 m behind the dog for 5 s, or one passing a wolf at night, breaks away with its meter half full. Tension on the walk home with the meter that already exists. | `wild_animal.gd` follow + `_show_meter()` |
| 9 | M | **Charts per play**: generate each knit's notes from the song's pattern with `chart_seed` = the knit counter, and one new CC0 track per difficulty. Music needs Alex. | `knit_game.gd`, `data/songs/*.json` |
| 10 | M | **The cozy room** (section 3 item 3): granny speed from her room's fireplace and knitted pieces; a granny who lives in needs no wage. Gives the big house and `knit_home` a job. | `workers.gd`, `builder.compute()` |
| 11 | M | **Herd milestones with a flyover and a gift** (section 3 item 1) and the "Great Round-up" event day (item 5). | `cinematic.gd`, `town_events.gd`, `wildlife.gd:328` |
| 12 | M | **Showroom visitors** (section 3 item 4): `tourists_buy` true plus a route to her house. Needs a played hour. | `town_growth.gd:1882-1899` |

**Cut or merge:** remove "Buy a sheep" and `max_sheep` (open since 16 Nov; strays and wild sheep are the
flock). Drop `barn_stalls` from `pen_capacity()` or put it back into `pen_room()`: one or the other
(economy dead-numbers table). Merge Rosa's "Sell sweaters" and the mailbox's bulk ship into one "sell in
bulk" rule so there is one lazy outlet, not two at different rates [opinion]. Turn the reveal into a
short toast for Common, 1 to 2 star knits after the first ten (F9) [opinion].

## 5. Red flags: contradictions, soft-locks, mechanics that don't do what they say

| # | Rank | Finding | Evidence |
|---|---|---|---|
| RF1 | **RED FLAG** | **Sleep at any hour turns the day over: town commission, shop shares, coat regrowth, respawns, the daily catch cap, grannies' clock and the story's day gates all advance with no play.** The bed always offers "Sleep until morning"; `Game.sleep()` does `day += 1`, hour 6, energy 100, fullness -8 (never under 15), and emits `day_started`. Commission pays yesterday's sales for any company placed on or before yesterday, with no test of how long the day was. One cycle takes about 5 to 8 real seconds (1.8 s lying down, 2.0 s eyes shut, the fades, the click). **Cost side:** each skipped night rolls wolves at `asleep_chance` 0.125 (one animal at risk, none if the barn's four stalls hold them); web-shop orders expire after 48 game hours (the dawn auto-ship posts them anyway). **Size:** with one full town (3,850c a day, economy §4) at 8 s a cycle, about 29,000c a real minute; three towns about 84,000c [arithmetic]. Active play earns a few thousand coins per 20-minute day. Whether this is a bug or a choice needs Alex; as built it makes every number in economy.md moot for anyone who finds it. Not flagged by economy.md or onboarding.md. | [read] `main.gd:3453` (bed row), `main.gd:3671-3676` (`sleep` action), `main.gd:4352` `_go_to_sleep`, `game_state.gd:339-353`, `town_growth.gd:1208-1217` and `_town_commission()` (`record ... day > day` only), `wolves.json` `asleep_chance` 0.125, `store_orders.json` `ship_hours` 48 |
| RF2 | **RED FLAG** | **Act 3 can't always be finished** (requests): economy finding 1, cited, not redone. | economy §1 #1 |
| RF3 | SHOULD FIX | **The knitting game's ask screen offers a choice whose downside is hidden** (F1): "settle for ★★★★★?" when playing can give four. | `knit_game.gd:804`, `knit_craft.gd:115` |
| RF4 | SHOULD FIX | **The progress bar never fills** (F2): ends near 61%. | `knit_game.gd:474,735` |
| RF5 | SHOULD FIX | **Auto-ship takes everything**, the sweater she is wearing (taken off by `_check_worn`), her rare hand-knits and her own-pattern sweaters, at 0.55 of fair. Only web listings are safe. | [read] `main.gd:4335` `Game.take_item("sweater", Game.count("sweater"))` |
| RF6 | SHOULD FIX | **Promises with nothing behind them:** reputation perks write `rep_newcomers` (3 of 5 perks promise visitors), nothing reads it; "herds 24" can't happen (F8); `barn_stalls` count in `pen_capacity()` but not `pen_room()` (`wildlife.gd:424-447`), so the barn shields from wolves but adds no room; `towns_rank_market` and `shops_all` are set and no goal reads them. | [read] `reputation.gd:371`, economy dead-numbers table |
| RF7 | SHOULD FIX | **The played dog has no leash and no needs.** `dog_playable()` has no distance test; cold, wading, hunger and midnight read only Nora. He can roam the whole map while she stands alone, and Frostfell's cold (the "no locked areas, challenges instead" rule) doesn't touch him. | [read] `main.gd:2660-2665`; `hazards.gd` reads the player |

## 6. Side systems: in the loop or beside it?

Checked [read] where a reader was grepped; the rest is from AGENTS.md and unchecked.

| System | Feeds the loop? | Note |
|---|---|---|
| Wolves | Yes, a cost on herds | 1 night in 8, one animal; nothing against 100 (economy §4) [read] |
| Bonfires | Beside | Lets her stay up to herd at night; pays in warmth and happiness (F6) |
| Horse | Yes (travel) | 2x run; makes far lands' rare animals reachable |
| Chests, treasure, hamlets | Partly | Needles and coins; hamlet keepers buy at 1.35 to 1.5x: a real selling reason to travel [AGENTS.md] |
| Witch, giant, goat | Partly | Potion removes needs (economy #10); giant sells the goat's hours: the best "hunt" in the game [AGENTS.md] |
| Town events | Beside | Happiness only (F6) |
| Cafe, barista, jobs | Beside | Petty cash and friendship, by design |
| Grannies, kids | Yes, replaces Nora | They automate the loop; they don't add a verb |
| Reputation, litter | Beside | Multiplies commission and sale tops a little (economy #14) |
| Bell, hunts, minigames | Partly | Hunts give five-star fibre (a real loop hook); minigames pay friendship and happiness |
| Towns, shares | Replaces the loop | Passive and bigger than knitting from mid Act 2 (economy §1 #2) |
| Mayor's desk | Beside | Petitions every 2 days, one choice each [AGENTS.md] |
| Partners, act skips, finale | Story | Pranks touch the loop (a knit a grade lower, a sheep out) [AGENTS.md] |
| Knitted house pieces | Beside | Cosmetic sink for yarn; no reader (F7) |

**What is left to DO in Acts 3 and 4 once automation runs [opinion]:** talk to people for story beats on
day gates, answer a petition every two days, ring the bell for six hunts, play two minigames three times a
day, and knit by choice. The economy runs itself and grows by buying the next plot. The player's hands are
idle unless she chooses the old loop, which by then pays a fifth to a third of her income (economy §1 #2).
