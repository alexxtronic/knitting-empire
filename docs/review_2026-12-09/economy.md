# Economy, balance and the endgame arithmetic (reviewer `economy`, 2026-12-09)

**How this was done.** I read the data files and the code that reads them, and built a model:
`economy_model.py` (run as `python3 economy_model.py <repo>`), output in
`economy_model_output.txt` (sections 1 to 9). Nothing was played and Godot was not run.
Every figure is tagged [read] (read in code or data), [arithmetic] (computed from data; the sum is shown
or is in the model), [measured] (a tool printed it) or [opinion]. Nothing in Acts 2 to 4 has been played
by a person, so every income figure for those acts is arithmetic resting on the assumptions in section 2.

Line numbers are as the files stood on 9 December; `main.gd` moved by about 40 lines while I worked, so
function names are given too.

---

## 1. The findings that matter, ranked

| # | Rank | Finding | Evidence | Size |
|---|---|---|---|---|
| 1 | **RED FLAG** | **Act 3 can become impossible to finish.** Its goal "fill three locals' requests" counts from the day it first shows. There are only 13 requests in the game, they never repeat, and the 13th can't come due before Act 4. A player who filled ten before that goal shows has two left: no `ready3`, no Act 4. The players who like requests most are the ones it stops. | [read] `data/requests.json`: 13 entries; 1 to 7 need Common or Rare yarn, 8 to 10 Ultra Rare (open in Act 2), 11 and 12 Legendary (Act 3), 13 chinchilla, Mythic (Act 4). `empire.gd:301` `due()` skips filled ones and fibres above the open tiers. `empire.gd:434` is the only place `requests_done` rises. `empire_goals.gd:449-450` counts `requests` from a baseline. `goals_act3.json` `a3_requests3` n 3 is 4th of 12, so its baseline is taken early in Act 3. Act 1 has its own request goal, which starts players on them. Not run. | S |
| 2 | **RED FLAG** | **From the middle of Act 2 the towns out-earn everything she knits, and by Act 3 sweaters are a fifth to a third of her income.** Three towns and four shop shares bring about 17,000c a day with no input from her; 100 animals, 14 hand-sold sweaters a day and eight grannies bring about 3,700c. Passive towns are in the direction (`docs/DIRECTION.md:100,113`) and Alex made commission the one stated exception to "every coin comes from a sweater" (`DIRECTION.md:21`). The finding is the ratio, not the feature. Even if she knitted every coat on the map herself (34 sweaters a day, about 6,100c on autopilot stars) sweaters would be about a quarter. | [arithmetic] model section 5: Act 3, sweaters 64,773 + grannies 37,939 of 518,782c = 20%; Act 4, 17%. Upper bound in Act 3: 6,113 / (6,113 + 11,650 commission + 5,700 shares) = 26%; 38% if every one of the 34 were a 4-star game. [read] `town_growth.gd:1208` `_on_day_started` pays commission straight into coins. | needs Alex, then S (data) |
| 3 | **RED FLAG** | **The loop does not lead to the endgame Alex described, and nothing pays for it.** No goal counts a herd, rooms, floors or land. A fully automated 100-animal farm nets about 1,100 to 1,950c a day, under a third to half of one seven-shop town (3,850c). Grannies run out of lamb wool long before they run out of fibre. Walls are refused on land bought from Gary. | Section 4. [read] `data/goals*.json`; `house_builder.gd:1646`; [arithmetic] model section 7. | S to M |
| 4 | SHOULD FIX | **A granny's share is taken from the whole payment, not from her sweaters' part of it.** `each = coins / pend.size()` divides the payment by the number of *granny* sweaters in it. Ship ten of Nora's own with one of a granny's for 1,000c and the granny takes her 35% of 1,000c, not of about 100c. | [read] `workers.gd:1441` `_on_took`. Not run. | S |
| 5 | SHOULD FIX | **The game's own "full farm nets about 3,300c a day" is overstated by 70%.** `farm_day()` gives every sheep two lamb wool. A penned wild sheep gives one (`wildlife.gd:752` `combed()`), and only six flock sheep can exist (`max_sheep` 6). My port reproduces the game's 3,310c for the check's herd; with the real yield the same farm nets 1,942c. The helpers lesson quotes these sums to the player. | [read] `workers.gd:330-345`; [arithmetic] model section 7. | S |
| 6 | SHOULD FIX, needs Alex | **Gran's furniture sells for 3,740c on day one.** AGENTS.md records that Alex was told start pieces and gifts sell at full price and chose it (2 December). The new fact is the sum: 21 starting pieces at catalogue price come to 3,740c, which is the computer (2,000c) plus the horse (1,500c) before the first sweater. | [arithmetic] `data/world_layout.json` "house" x `data/furniture.json` prices. [read] `build_plus.gd:329` `sell_value()` and `main.gd:4944` `_sell_ghost()` have no act or "was paid for" test; only `w`, `pw` and her own knitted pieces (`kh`, an uncommitted change in the working tree) are worth 0. Whether Build mode is open during the guided days was not run. | S |
| 7 | SHOULD FIX, needs Alex | **The God Sweater's 90% is taken from the coins in her purse only.** Keeping her assets is by design (Alex: "they still keep their assets (the town, any passive income streams)", `DIRECTION.md:189`). The hole is narrower: every catalogue piece sells back at 100% and every wall refunds 100%, so coins can be parked in furniture, the choice made, and the pieces sold back. Played straight, the model's player hands over about 500,000c because by then nothing is left to buy. | [read] `finale.gd:445` `keep_of()`, `finale.gd:544`; `build_plus.gd:329`; `economy.json` `building.refund` 1.0, `build_prices.sell_share` 1.0. | S |
| 8 | SHOULD FIX | **The crate can out-earn the flock.** Ten villagers each take 1 to 3 of one crop a day at its `sell` price, from whatever is in the crate. Thirty potato beds meet that demand for about 445c a day from the first week (two sheep make about 150 to 300c). Eighty strawberry beds: 2,370c a day. Ninety ember pepper beds: 3,550c. The brake is watering each bed daily and the rare seeds' stock days, not a rule. Alex allowed crop coins through the crate; the ceiling may not have been in front of him. | [arithmetic] model section 8, from `crops.json` (`max_take` 3, `sell`) and `store.seeds`. [read] `food.gd:383-396` `wants()`, `food.gd:400` `rows_for()` (no act gate), called only from `_villager_actions()` (`main.gd:14750`), the cast's menu; the townsfolk and keepers have menus of their own. Not run. | S (data) |
| 9 | SHOULD FIX | **Rosa buys any number of Common sweaters at 100% of the fair price, at once.** That matches a buyer who isn't looking (0.94 on average) and the online shop (1.0). Haggling a Common sweater only pays at the stall or with a keen buyer. | [read] `main.gd:14882` ("sell_sweater"), `sweater_sale.gd:184` `bulk_worth()`. | S |
| 10 | SHOULD FIX | **Thistle's potion keeps all six needs full for 7 days and can be had again 9 days after the last.** Food, sleep, warmth and Frostfell's cold cost nothing for 7 days in 9, from the end of Act 1, for a 20c pastry. | [read] `data/witch.json` `potion_days` 7, `rest_days` 9. | S (data) |
| 11 | SHOULD FIX, needs Alex | **No running costs after Act 1, and too few things to buy.** Barn rent is 14 to 54c a day against 4,000 to 20,000c a day of income. Every other sink is one-off. All of them together come to 677,000c (model section 9). The model's player has bought everything that earns (405,000c of plots, halls, companies and shares) by day 68 and holds 291,000c at the end of Act 3 and 552,000c in Act 4. | [arithmetic] sections 5 and 9 of the model. | needs Alex |

---

## 2. Income over a whole game

### What a sweater is worth [arithmetic from `economy.json`]

Fair price = Rosa's price (96c x a daily drift of 0.8 to 1.3, mean 100.8c, +4% a Rosa heart) x the stars'
price (0.6, 0.8, 1.0, 1.5, 2.4) x the tier's value, softened above the act's open tier
(`sweater_sale.gd:158` `fair()`).

| Tier | 3-star fair, Act 1 | Act 2 | Act 3 | Act 4 | Rosa pays | Mailbox pays |
|---|---|---|---|---|---|---|
| Common | 101 | 101 | 101 | 101 | 100% | 69% |
| Rare | 202 | 202 | 202 | 202 | 60% | 55% |
| Ultra Rare | 251 | 343 | 343 | 343 | 60% | 55% |
| Legendary | 371 | 463 | 685 | 685 | 60% | 55% |
| Mythic | 611 | 703 | 925 | 1,371 | 60% | 55% |
| Fabled | 995 | 1,087 | 1,310 | 2,470 | 60% | 55% |

- **Stars are the lever.** An autopilot knit from two animals' yarn averages 0.88 of the 3-star price
  (star odds 50/20/15/10/5, the two units' average, a half up). A 4-star knitting game is 1.5 and a 5-star
  2.4. Playing the game is worth 1.7 to 2.7 times autopilot. [arithmetic]
- **Two units beat three.** Since `min_slots` became 2, two lamb wool make a sweater: 0.50 fair per wool.
  A third wool adds a 25% chance of Rare: 0.36 to 0.42 fair per wool. The third slot is a trap for wool,
  and the "150c a day on two sheep" in `_about_balance` (three wool a sweater) is out of date. [arithmetic]
- **The online shop** sells at fair value in about 5 to 6 game hours at a 4-star rating, on up to 16
  listings: 60 or more sweaters a day at fair price. It is never the bottleneck.
  `online_store.gd:203-226` [arithmetic]

### The supply side [arithmetic from `wildlife.json`]

| Tier | On the map at once | Respawn (days) | New a day | Coats a day per animal |
|---|---|---|---|---|
| Common | 36 (16 sheep, 12 rabbits, 8 hares) | 2 | 18.0 | 1.00 |
| Rare | 25 | 5 | 5.0 | 0.50 |
| Ultra Rare | 15 | 10 | 1.5 | 0.33 |
| Legendary | 10 | 20 | 0.5 | 0.25 |
| Mythic | 3 | 40 | 0.07 | 0.14 |
| Fabled | 1 | 60 | 0.02 | 0.10 |
| **All** | **90** | | **25.1** | |

Every animal on the map penned once, plus six flock sheep, yields about 34 sweaters a day when Nora
knits (any two units make a sweater), worth 5,100c (Act 1) to 6,300c (Act 4) at autopilot stars and fair
price. That is the ceiling of the animal side. Few players would knit 34 a day [opinion]: on the skip
bar alone it is about 6 real minutes a game day with the clock stopped.

### Income by act and source

Three players from the model (section 5 of the output). **The assumptions that drive it:**
- how many sweaters she knits and sells by hand a day (the main driver in Acts 1 and 2);
- how many of those she plays the knitting game for, at 4 stars;
- the share of days she goes out catching;
- that hand-sold sweaters fetch fair price (Rosa for Common, her shop or face to face for the rest).

**Hours played.** A game day is 20 real minutes with the clock running (`game_state.gd:19-20`: 840 s
of day, 360 s of night) [read]. The model's 93 game days are 31 hours of running clock. The clock stops
while she knits (`main.gd:3825`), so knitting is extra real time: the skip bar takes 6 to 20 s a sweater
(`knit.json` `skip_seconds`), a played song a minute or more. Fourteen knits with three played is about
5 real minutes a game day, which puts the whole game near 40 hours, the top of the 30 to 40 hour target
[arithmetic]. So the cap of 10 to 14 hand-knits a day is a patience limit, not a clock limit [opinion].
The upper bound is every coat on the map knitted by her own hands: 34 sweaters a day, 5,700 to 6,300c at
autopilot stars, for about 6 more real minutes a day on the skip bar.

Guided days 1 to 5 are taken as 250c in all. Upkeep is 20c of food a day plus rent. The crate column is
a casual sideline (20 to 60c a day), not its ceiling (finding 8). The granny column is rough: plus or
minus a third. Section 7 of the model has the exact granny sums.

**Competent** (10 sweaters a day in Act 1, then 14; three a day are 4-star games; catches the daily limit
every day in Act 1, then on 60% / 50% / 30% of days; herd capped at 100; reinvests in towns):

| Act (days) | Sweaters by hand | Grannies | Town commission | Shop shares | Goal rewards | Crate | Mean a day | First day -> last day |
|---|---|---|---|---|---|---|---|---|
| 1 (25) | 23,907 | 0 | 0 | 0 | 924 | 400 | 1,009 | 625 -> 1,439 |
| 2 (28) | 63,109 | 32,233 | 69,120 | 0 | 11,000 | 1,680 | 6,326 | 2,468 -> 11,521 |
| 3 (28) | 64,773 | 37,939 | 268,070 | 131,820 | 14,500 | 1,680 | 18,528 | 11,646 -> 21,596 |
| 4 (12) | 27,760 | 16,260 | 139,800 | 68,400 | 8,500 | 720 | 21,787 | flat |

**Casual** (5 a day then 7, all autopilot, catches on 50% / 30% / 30% / 20% of days): mean 419c a day in
Act 1, 2,507 in Act 2, 10,700 in Act 3, 20,333 in Act 4. Same shape, about 15 game days later.

**Sweaters only** (the competent player, buying only what the acts' goals force): 1,009 / 3,858 / 5,172 /
5,397c a day. She ends the game holding 239,000c.

Sources not in the table, with their size:
- **Face to face and the stall**: a keen buyer's top price is 0.95 to 1.35 x fair (+4% a heart), anyone
  else's 0.82 of that; the stall adds 12%. About 21 people buy, each once in 3 days (`rebuy_days` 3), so
  about seven sales a day at up to +15%. [arithmetic, `sweater_sale.gd:298` `reserve()`]
- **Requests**: 13 in the whole game, 6,320c in all. **Mail orders**: one every 3 days, 110c plus 20c a
  star. **Chests**: ten, 15 to 200c each, up to 1,000c for a five-star one. Petty cash after day 10.
- **Barista**: 5c a cup with no daily cap (`barista.gd:21`), about 100 to 150c for a day of standing
  there. In Act 1's first week that still out-earns two sheep. Open since 16 November; Alex kept it.
- **Hired hands** [arithmetic, model section 3]: a new granny nets 80c a day on lamb wool (850c to set
  up, so 10.6 days), a fully trained one 220c (3,450c all in). Wool given to a new granny earns 11c a
  wool; the same wool knitted by hand two-and-two and sold to Rosa earns 44c. Grannies only pay on yarn
  she can't knit herself.

### Against the 24 November targets

| | Target (REVIEW_2026-11-24 section 7) | What the data gives (competent) |
|---|---|---|
| Act 1 | 50c -> about 1,000c a day | 50 -> 1,439c. On target, a little fast. |
| Act 2 | 1,000 -> about 10,000c | 2,468 -> 11,521c, but 6,000c of the last day is commission. |
| Act 3 | 10,000 -> about 100,000c | 11,646 -> 21,596c. **100,000c a day cannot be reached.** With every multiplier at its top the ceiling is about 36,000c: three towns of eight restaurants as Boroughs (3 x 28,000 x 24% = 20,160) x 1.25 reputation x staff, plus 5,700c of shares, plus about 4,000c of sweaters. [arithmetic] |

---

## 3. Sinks: what there is to spend on

| Sink | Coins | Recurring? | Gives back | Source |
|---|---|---|---|---|
| Gran's rent (Act 1) | 90 a week | yes | | `story.rent` |
| Barn rent | 120, then 400 / 900 / 1,500 per 28 days | yes | wolves kept off 4 animals | `story.barn_rent_by_act` |
| Food | about 20 a day | yes | needs | `pastry`, `bakery` |
| Kids' wages | 30 a day each | yes | 6 shears a day | `workers.json` |
| Needles, steel to ebony | 5,650 | no | an easier knitting game; nothing on autopilot | `gear.needles` |
| Computer, horse, Marcus's house | 2,000 + 1,500 + 1,000 | no | | |
| Wood bags | 4,620 | no | 20 -> 150 wood carried | `story.wood_bag` |
| 11 more dogs | 48,250 | no | +22 herd, +11 catches a day | `dogs` |
| A granny, fully trained | 3,450 each (20 = 69,000) | no | 220c a day each on lamb wool | `workers.json` |
| Plots | 1,600 + 2,000 + 18,000 + 30,000 + 60,000 | no | walls; towns on the three large ones | `building.plots` |
| Town halls | 5,000 each | no | switches commission on | `companies.townhall` |
| Companies | 6,000 to 12,000 each, 8 a town (24 = 183,000) | no | 380 to 1,000c a day each | `companies` |
| Shop shares | 20,000 to 40,000; 120,000 for all four | no | 5,700c a day for all four | `towns.json` |
| Land | 40c + 1.5c a m2; caps 2,000 / 12,000 / 40,000 / 120,000 m2 | no | room for pens and beds, nothing else | `land_sales` |
| Walls, floors, stairs | 80c a wall or 10 wood (30c at Steve's) | no, 100% refund | rooms | `building` |
| The whole furniture catalogue, one of each (188 pieces) | 39,355 | no, 100% refund | looks | `furniture.json` |
| Giant's goat ground | 2,000 + 60 a day | | the cashmere goat | `giant.json` |
| **All one-off sinks** | **677,031** (land to Act 3's cap) | | | model section 9 |

**Where money piles up.**
- Late Act 1 for a strong player: 16,000c in hand on day 25 with dogs, town pieces and shares still
  locked. Mild: ebony needles, plots and wood bags soak some of it. [arithmetic]
- **From about day 15 of Act 3 to the end.** The competent player has spent 425,595c by day 68 (405,000c
  of it on plots, halls, 22 companies and four shares). What is left to buy (ten more dogs, more
  grannies, land, furniture, a big house: about 250,000c) earns little or nothing. She holds 291,000c
  at the end of Act 3 and 552,000c in Act 4, so she could buy all of it and still hold 300,000c. [arithmetic]
- Coin prices for building are decoration. A wall is 80c or 10 wood, and Steve sells 10 wood for 30c. A
  sliding door is 90c or 4 wood (12c). Anyone who notices buys wood. [arithmetic]

**Where a player is stuck.**
- Nowhere for long. The longest wait is the casual player's Eastfield Acres: 16 days into Act 2 (day 41)
  to save 18,000c, with dogs and grannies affordable meanwhile. Act 2 can't end without that plot.
- Act 1's gate is `day1000`, "earn 1,000c from sweaters in one day". The casual player's best day is
  about 560c, and one wardrobe holds 10 sweaters (about 890c of autopilot Commons). She must add a
  wardrobe and save sweaters up, or learn the knitting game. Nothing tells her that. [arithmetic]

---

## 4. The endgame Alex described: does the loop lead there?

| Target | First possible | Days | Coins | Tightest constraint (file:line) | Does anything point at it? |
|---|---|---|---|---|---|
| **(a) 100 animals** | Act 1 in theory, Act 2 in practice | Catching flat out: 34 days in Act 1 (3 a day); 20 in Act 2 with one dog, 7 with twelve; 13 or 6 in Act 3; 9 or 5 in Act 4 | Fence: 4 edges a place, about 410 wood = 1,230c at Steve's or 52 trees. Dogs optional (48,250c for eleven). | **To own them:** the daily catch limit, `wildlife.gd:328` `catch_limit()` (`catch_per_day` [3,5,8,12], +1 a dog). Supply is fine: 25 new animals a day. **To profit from them:** lamb wool. A granny needs two lamb wool for every fibre (`workers.gd:1117` `_start()`), and only sheep give it: 16 wild sheep on the map at one wool a day, six flock sheep at two. | **Partly.** The coach's Next line loops "catch an animal" -> "your pens are full, build another pen for more animals" (`coach.gd:66-78`) with no upper end, but gives up the top slot after 300 s (`goals.json` `next_lead_secs`). The helpers lesson's closing card talks about growing a farm ("Big costs first, big margins later", `data/tutorial.json` "helpers") but names no number. No goal counts a herd: Act 1 asks for 3 pens, Act 2 for 3 catches, Act 3 for 6. |
| **(b) A massive house** | Act 1, day 6 | As fast as she clicks | Three floors of six rooms: about 14,000c in coins, 6,500c through Steve's wood, or 180 to 270 felled trees | Ground. Walls go only inside `main.LOT`, 32 x 31 m (`main.gd:120`; `house_builder.gd:1646`), or on Gary's plots. Floors upward are unlimited. The 20-wood bag is the practical brake: two walls a trip. | **No.** The tutorial teaches one room. No goal counts rooms or floors. The one real use: each granny needs a knitting chair indoors, so 20 grannies need 20 chairs under a roof. |
| **(c) A ton of land** | Act 1 (2,000 m2) | Instant | 3,040c (Act 1 cap), 18,040c (Act 2), 60,040c (Act 3), 180,040c (Act 4) | Purpose, not price. Bought land takes pens, beds and the farm kit; a wall on it is refused with "That's not your land" (`house_builder.gd:1646`). Act 4's cap (120,000 m2) is bigger than the whole walking grid (424 x 210 m = 89,040 m2), so it never binds. | **No.** No goal. The home land (the house grown by 20 m, about 2,000 m2) already holds pens for 100: a pen's size is its fence, not its area (`homestead.gd:577` `_pen_cap()`). |
| **(d) Two or three towns** | Two in Act 2, three in Act 3 (`from_act` on the plots, read at `main.gd:14725`) | Competent: town 1 full on day 42, town 2 on day 52, town 3 on day 68. Casual: days 57, 71, 84. | A town that earns: 18,000 + 5,000 + 6,000 = 29,000c. A full one: about 76,000c for 3,850c a day. Three: 279,000c for 11,250c a day (13,500 as Boroughs, 16,875 at top reputation). | Coins first, then room. Eight shops a town (`town_growth.gd:438` `road_why()`). Saltmeadow Front is 42 x 12 m: the 14 x 14 m cafe can't fit. On Eastfield Acres (46 x 16 m) Alex's saved layout has a Bretton Oaks house at x 117.5, z -25.8, inside the plot, splitting it into about 18 x 16 m and 13 x 16 m; the hall is 11.6 x 11.2 m. One of each kind plus a hall probably does not fit there. Not placement-tested. | **Partly.** Act 2 must buy a large plot; Act 3 must stand two halls and buy one share. But two empty halls pass (`towns.gd:152` counts halls only). No goal asks for a company, a rank or a third town. `towns_rank_market` and `shops_all` are set and no goal reads them. |

**What 100 animals take to run** [arithmetic, model section 7, the game's own `farm_day()` rule with the
real wool yield]:

| Herd | Shears a day (kids) | Lamb wool a day | Sweaters a day (trained grannies) | Fibre left unknitted | Net a day |
|---|---|---|---|---|---|
| Every animal on the map (90) + 6 flock sheep | 63 (11) | 28 | 14.0 (6) | 26.5 units | 1,375c (974c with new grannies) |
| 6 flock + 50 wild sheep + the 44 rarest | 72 (12) | 62 | 25.8 (9) | 0 | 1,953c |
| 6 flock + 94 wild sheep | 100 (17) | 106 | 35.3 (9) | 0 | 1,115c |
| The helpers check's "full farm" (158 animals, 20 + 20), real yield | 119 (20) | 66 | 33.0 (20) | 25.7 units | 1,942c |
| The same, as `farm_day()` counts it | 119 (20) | 120 | 59.6 (20) | 0 | 3,310c |

Also needed: a knitting chair indoors for each granny; a wardrobe for every ten sweaters waiting
(`knit_craft.gd:451` `full_reason()`). Wolves take one animal on one night in eight if she sleeps
through it (`wolves.json` 0.125): nothing against 100.

**What 100 animals cost in frame rate: not known yet.** [measured, `stress_loaded.txt`] The
run was made under a load average of 37 falling to 19, and its timings contradict themselves: at Medium,
no animals gave 35 and 80 ms, 100 animals gave 83 and 120 ms, and 100 animals with twelve dogs gave 43
ms later in the run. The columns that don't depend on load: 100 penned animals take the frame from about
830,000 to about 2,000,000 triangles and from about 590 to about 930 draw calls. Changing 400 fence edges
took 503 ms and a grid rebuild 151 ms, as one-off hitches. It needs a rerun on a quiet machine.

**Why the loop doesn't lead there** [arithmetic]:
- A place in a pen earns about the same whatever lives in it. Per place per day when Nora knits, net of
  its wool partner, uncapped: Common 50c, Rare 60c, Ultra Rare 83c, Legendary 133c, Mythic 159c, Fabled
  209c. Per sweater the ladder is 1 : 2 : 3.4 : 6.8 : 13.6 : 24.5; per place it is 1 : 1.2 : 1.7 : 2.6 :
  3.2 : 4.2, because slower coats cancel dearer yarn. This is the 26 November finding, moved, not fixed.
- If she knits 10 to 14 sweaters a day herself [assumption], yarn from more than about 30 animals goes
  to a granny, who ships at 55 to 69% of fair, keeps 8 to 35%, and needs two lamb wool per fibre. The
  31st to 100th animals then add about 15 to 20c a day each. If she knits every coat herself they add
  about 60c a day each, for about 6 real minutes of skip bar a game day.
- One cafe (12,000c) pays 1,000c a day with no yarn, labour or risk. That is the same as about 55 more
  animals with their kids and grannies.

### The smallest set of changes that would make it the natural destination

All drafts to play before trusting. Sizes are agent work.

1. **Goals that name the scale** (data plus four small cases in `empire_goals.gd` `metric()`): `herd`
   (penned + flock), `land_m2`, `rooms` (from `builder.compute()`), `town_shops`. Then:
   - `goals_act2.json`: herd 25 (800c), rooms 4 (800c), a first company (1,000c), land_m2 3,000 (600c).
   - `goals_act3.json`: herd 60 (1,500c), a second floor (1,200c), the existing flag
     `towns_rank_market` (2,000c); change `a3_second_town` to need three shops in each town.
   - `goals_act4.json`: optional "legacy" goals that don't gate the ending: herd 100, three towns,
     `shops_all`, land_m2 20,000. Size S to M.
2. **Make a herd pay at scale.** `haggle.ship_share` 0.55 -> 0.75, `sell_prices.sweater` 70 -> 85, and
   let a granny knit two-unit sweaters as Nora does (`workers.gd:1117` `_start()`, a few lines). The
   whole-map farm then nets 3,072c a day instead of 1,375c, and the tuned 100-animal farm 3,541c instead
   of 1,953c: about one town. Prices alone give 2,028c; the recipe alone 2,186c. [arithmetic, model
   section 7] Size S.
3. **Give land a job.** Either let walls stand on bought land (`house_builder.gd:1646`: accept
   `main.land.encloses(r)`; size M, roofs and the walking grid need a look), or make pens need ground: a
   new `pen_m2_per_place` of 6 in `wildlife.json`, read in `homestead.gd:577` `_pen_cap()` as
   `min(edges / 4, cells / 6)`. Then 100 animals need 600 m2 of pen and the home land runs short near
   40. Size S.
4. **Tie the towns to her knitting.** `companies.json` `tourists_buy` false -> true is already coded
   (`town_growth.gd:1882-1899`: newcomers buy her sweaters). It has never been on. Size S plus a played
   hour.
5. **Keep the top of the game spending.** An upkeep of 5% of a company's price every 28 days, or a
   fourth, dearer plot. Needs Alex.

---

## 5. Balance red flags, ranked

1. **Act 3's request goal can't always be met** (finding 1). Fix: take `requests` out of `_counted()`
   (`empire_goals.gd:450`) and make the goals lifetime (Act 1 n 1, Act 3 n 8), or add requests that
   repeat. S.
2. **Passive income swamps sweaters from the middle of Act 2** (finding 2). Commission is about 5,300c a
   day when the first town is full, against about 3,500c from everything she knits and ships. Alex
   asked for passive towns and a two-week payback, so this is his call. If he wants knitting to stay
   half the money: `companies.commission` 0.20 -> 0.12 and the shares' `cut` 0.30 -> 0.20 (paybacks go
   from 15 to 25 days and from 21 to 31), or change 4 above. [arithmetic, opinion]
3. **The endgame has no pull** (finding 3, section 4).
4. **The granny share bug** (finding 4). Fix: take each granny's share of her own sweater's part. S.
5. **`farm_day()` overstates** (finding 5). Fix: one wool for a penned wild sheep, two for the flock. S.
6. **Eight of one kind.** Nothing stops eight restaurants in a town (`road_why()` counts shops, not
   kinds): 5,600c a day for 77,000c, against 3,850c for one of each. And they are small, so they fit
   where one of each may not. Fix: one of a kind per town, or falling sales for a duplicate. S.
   [read, arithmetic]
7. **Starting furniture and gifts at full price** (finding 6). If Alex still wants full price for what
   she bought: mark the new game's pieces, job loot and reputation gifts `w` (worth nothing). S.
8. **The God Sweater's refund loop** (finding 7). Smallest fix that keeps "her assets stay hers": on
   choosing to wear it, pieces and walls already standing refund nothing from then on, or the choice
   scene says the price is the coins she carries and leaves it. Needs Alex.
9. **The crate's ceiling** (finding 8). Fix: `crate.max_take` 3 -> 2 and a daily cap on crate coins by
   act (say 150 / 400 / 800 / 1,200), or buyers who want variety. S.
10. **Rosa at 100% for Common sweaters, unlimited** (finding 9). Fix: a new `haggle.rosa_common_share`
    of 0.8, or five a day. S. [opinion]
11. **The potion** (finding 10). `potion_days` 7 -> 2, `rest_days` 9 -> 7. S.
12. **Needles do nothing for a player on autopilot.** Since 3 December they only ease the knitting game.
    5,650c of Rosa's stock, two Act 1 goals and three story rewards (moonstone, starlight, evergreen)
    change nothing for someone who skips the game. [read, `empire.gd` `needle_floor()`, `knit.json`
    "difficulty"] Accept it (it rewards playing), or give each step a small star chance on autopilot.
    [opinion]
13. **Dogs are a toy.** The second is 1,500c on Act 2's first day, when the competent player holds
    16,000c and the casual one 1,800c. All eleven cost 48,250c, four days of late Act 2 income. A fair
    price; but since a bigger herd doesn't pay, nothing they unlock is worth having.
14. **Reputation** multiplies commission by up to 1.25 and a staffed company's sales by more, and a
    sweater's top price by up to 1.125 (`town_growth.gd:1198` `_rep_lift()`, `sweater_sale.gd:298`). It
    widens the gap in item 2. Only seven townsfolk exist to take jobs. [read]
15. **Safe, checked:** buy-back at 1.25x has no loop, friendship or goal count (`buyback.gd`). Wood
    against coins is safe: wood can't be sold and refunds come back in what paid. [read]

### Dead numbers and contradictions [read]

| Key | Status |
|---|---|
| `economy.json` `land` (Greyspine Hollow 21,000c, Saltmeadow Point 36,000c) | Read only by `main.gd:14378` `land_plots()` for a "cheapest" figure. Can't be bought. Open since 16 November. |
| `economy.json` `expand_costs`, `cottage_price`, `start_coins` | The Expand House button and the cottage are hidden; a new game starts with no coins. |
| `economy.json` `sell_prices` wool / turnip / pumpkin, `market_base` turnip / pumpkin | Crops sell through `crops.json` `sell`; wool can't be sold. Open since 16 November. |
| `wildlife.json` `pen_size` 4 | Not used for capacity. |
| `wildlife.json` `barn_stalls` 4 | Added in `pen_capacity()` (`wildlife.gd:424`), which no rule reads; `pen_room()` (`:442`) leaves it out. It only shields four animals from wolves. |
| `workers.json` `granny.skill` | Sets nothing since 3 December. |
| `reputation.json` perks' `newcomers` | Written to `rep_newcomers` (`reputation.gd:371`); nothing reads it. Three of five perks promise visitors that never come. |
| `towns_rank_market`, `shops_all` flags | Set in `towns.gd:155` and `:216`; no goal reads them. |
| `house_builder.gd:1646` | Says "That's not your land. Gary at Willow Homes sells building plots" on land she did buy from Gary. |
| `land_sales.cap_by_act[3]` 120,000 | Larger than the map. |
| `AGENTS.md` | "150c a day on two sheep" (three-wool sweaters); granny share "15 to 30%" (data: 30 to 40%); "`from_act` is not read yet" (it is); the full farm's 3,300c (finding 5). |

---

## 6. Pacing

**First day she can afford each thing** [arithmetic, model section 5; day 26 is Act 2's first, day 54
Act 3's]:

| Purchase | Price | Competent | Casual | Note |
|---|---|---|---|---|
| Horse | 1,500 | day 9 | day 12 | Pinned goal. |
| Computer | 2,000 | day 11 | day 22 | The design aim was about day 15. Day one if she sells Gran's furniture (finding 6). |
| Second dog | 1,500 | day 26 | day 26 | Locked to Act 2; affordable the moment it unlocks. |
| Eastfield Acres | 18,000 | day 26 | day 41 | Act 2 can't end without it. Its goal's reward is under a tenth of its price. |
| Town hall | 5,000 | day 26 | day 30 | |
| Northfield Rise | 30,000 | day 46 | day 66 | With a hall, required in Act 3. |
| Cheapest shop share | 20,000 | day 54 | day 60 | Locked to Act 3; one is required. |
| Saltmeadow Front | 60,000 | day 64 | day 81 | Nothing requires it. |
| God Sweater | 90% of coins | about 500,000c | about 175,000c | See finding 7. |

**Goal rewards against prices** [arithmetic, `data/goals*.json`]: Act 1's 27 goals pay 1,155c in all (a
day of late Act 1 income). Act 2's 13 pay 11,000c (three days of income; 61% of Eastfield Acres). Act 3's
12 pay 14,500c (less than one day). Act 4's 5 pay 8,500c (under half a day). From Act 3 on the coin
rewards are too small to notice; they could be things instead.

**Stretches with nothing new to afford or unlock:**
- Act 1, days 13 to 25, for a strong player: everything Act 1 sells is bought and up to 16,000c sits
  idle while dogs, town pieces and shares wait for Act 2. Hired hands unlock at 30 knits, which helps.
- Act 3 from about its day 15 (day 68) and all of Act 4: no purchase left that changes anything. About
  25 game days, the longest dead stretch for money in the game. The story carries it; the economy doesn't.
- Act 2 has none: a dog, grannies, a plot, a hall and seven companies arrive about two days apart.

---

## 7. Number changes, before and after

| Key | Now | Proposed | Why |
|---|---|---|---|
| `goals_act3.json` `a3_requests3` (and `empire_goals.gd:450`) | counted from its baseline, n 3 | lifetime, n 8 | Only 12 requests can exist by Act 3 (finding 1). |
| `workers.gd` `_on_took` | payment / granny sweaters | each granny sweater's own part | Over-charges mixed shipments (finding 4). |
| `workers.gd` `farm_day` wool for a wild sheep | 2 | 1 (flock 2) | 3,310c -> 1,942c for the lesson's herd (finding 5). |
| `haggle.ship_share` | 0.55 | 0.75 | With the next two: an automated herd nets 3,072 to 3,541c, not 1,375 to 1,953c. |
| `sell_prices.sweater` | 70 | 85 | Common sweaters ship at 69% of fair. |
| granny recipe (`workers.gd` `_start`) | 1 fibre + 2 wool, or 3 wool | 1 fibre + 1 wool, or 2 wool | Lamb wool is what stops a big herd paying. |
| new-game furniture, job loot, reputation gifts | sell for 100% | sell for 0 (`w`) | 3,740c on day one (finding 6). Alex's call. |
| `crops.json` `crate.max_take` + a daily cap | 3, none | 2, and 150 / 400 / 800 / 1,200c a day by act | 30 potato beds beat the flock in week one (finding 8). |
| `witch.json` `potion_days` / `rest_days` | 7 / 9 | 2 / 7 | Needs are off 78% of the time. |
| `companies.json` duplicates in a town | allowed | one of a kind, or -30% sales each | Eight restaurants beat one of each by 45%. |
| `haggle` Rosa for Common | 100% of fair | 80% (new `rosa_common_share`) | Keeps a reason to haggle. Opinion. |
| `companies.commission` / shares' `cut` | 0.20 / 0.30 | 0.12 / 0.20, **only if** Alex wants sweaters at half of late income | Otherwise leave: he set the two-week payback. |
| `companies.json` `tourists_buy` | false | true, after a played hour | Ties towns to knitting; already coded. |
| `wildlife.json` new `pen_m2_per_place` | none | 6 | Gives land a reason (section 4, change 3). |
| `land_sales.cap_by_act` | [2000, 12000, 40000, 120000] | [2000, 8000, 20000, 40000] | The last never binds; smaller caps make each act's land a goal. |
| new goals (section 4, change 1) | none | herd 25 / 60 / 100, rooms, a company, a Market Town, three towns | Nothing names the scale today. |

---

## 8. Earlier reviews: what is still open in this slice

| Item | First raised | Status |
|---|---|---|
| The economy has never been measured by play (coins a day, day of the computer, end of Act 1) | 30 Nov; 5 Dec (Steam step 1) | **Open.** Everything here is arithmetic too. One played game to day 10 with a stopwatch would replace section 2's Act 1 row. |
| Rare animals aren't worth their pen place | 26 Nov, section 3.2 | **Moved, not fixed.** Tier values rose, but per place per day the ladder is still 1 : 1.2 : 1.7 : 2.6. |
| Rarity counted twice; the knitting game sidelined | 26 Nov, 3.3 | Fixed (rarity from yarn, stars from the knit). The game now matters a great deal: 1.7 to 2.7x. |
| Needles do nothing for a decent player | 26 Nov, 3.4 | Changed: now nothing for an autopilot player (red flag 12). |
| Rosa ignores fibre | 26 Nov | Fixed (`rosa_share` 0.6). New: she pays 100% for Common. |
| Barista uncapped | 16 Nov | Open by Alex's choice. |
| Wood-built furniture sells for coins | 16 Nov | Fixed (wood back; new pieces are coins only). |
| Job-loot furniture sells for coins | 16 Nov | **Open and larger**: 100% now, and the start furniture too (finding 6). Alex chose it on 2 December. |
| Gary's two land listings can't be bought; crop prices in `sell_prices` | 16 Nov, 26 Nov | Open (dead data). |
| Buying a sheep for 400c | 16 Nov, 26 Nov | No longer a problem: a flock sheep gives two wool a day, the only double yield in the game, and grannies starve for lamb wool. If anything `max_sheep` 6 is now too low. |
| "Small surprises on a timer" for mid Act 1 | 24, 26, 30 Nov | Quests and hunts arrived on 8 December. No price or demand event exists yet. |
| Reputation's `sales_lift` and `mult` wired | reputation agent note, 8 Dec | Done (`town_growth.gd:1198`, `sweater_sale.gd:298`). `rep_newcomers` still unread. |
| `from_act` on Gary's rows | towns agent note, 8 Dec | Done (`main.gd:14725`). |
| Act 3 target of 100,000c a day | 24 Nov | Not reachable with today's numbers (section 2). |

---

## 9. What I did not verify

- Nothing was run. The softlock (finding 1), the granny over-charge (finding 4) and the day-one furniture
  sale (finding 6) are read from code; each wants a two-minute check in the game.
- The hand-knitting cap (10 to 14 sweaters a day) is my assumption, and a patience limit, not a rule:
  the clock stops while she knits. Halve it and Acts 1 and 2 slow by about half; Acts 3 and 4 barely
  move. Lift it to all 34 and sweaters reach about a quarter of Act 3's income, not a fifth.
- The day-by-day simulation's granny income is approximate (per-tier, no lamb-wool limit). The farm
  table in section 4 is the exact one: model section 7 ports `farm_day()` species by species and
  reproduces the game's own 3,310c before the wool yield is corrected.
- The simulation's first town has one of each kind, the cafe included. If the cafe doesn't fit beside
  the Bretton Oaks house on Eastfield Acres, that town earns 2,850c (six small kinds) to 4,250c (two
  more restaurants) instead of 3,850c. The conclusions don't change. No placement was tested.
- The crate's sums assume she waters every bed every day and that the rare seeds can be bought in any
  number on the days Steve has them (`food.gd:168` `in_stock()` has no count).
- Frame rate with a big herd is not known (section 4).
