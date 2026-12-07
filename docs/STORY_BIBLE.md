# Story bible: Acts 2 to 4 (draft, 2026-12-08)

Written by Claude overnight at Alex's request ("flesh out act 2, 3 and 4 with rich dialogue, story arcs
for all the characters with interesting twists and cutscenes that reward interaction ... and a finale in
act 4"). **Every name, line and number here is a DRAFT until Alex approves it.** It builds on his own
lore: Nora ages (25, 50, 75, 100) and Maple Grove's people don't, kept young by sweaters knit from a rare
thread from an animal in the cold mountains; Act 4's choice is to grow old, or give 90% of her wealth for
the God Sweater.

## The secret

- Maple Grove was founded about three hundred years ago by **Wren**. Its people wear, under their clothes,
  an **evergreen sweater**: knit from **everfleece**, the wool of the **Everlamb**, a lamb in the cold
  mountains that never grows up. While they wear it they don't age.
- **Rosa** knits them. Her hands are finally failing, and the town needs a new knitter. Gran (**Ellie**)
  was meant to be that knitter. She chose love and an ordinary life instead, took her sweater off and grew
  old. That is why Nora was sent the farm.
- **The cost.** An evergreen sweater takes one small thing from its wearer, a thing each of them has
  stopped noticing: Giorgio can't taste, Sabrina doesn't dream, Barbara forgets who a letter is for the
  moment she posts it, Steve has never finished anything for himself, Lars can't keep count of years (he
  thinks he's 34), Gary can't keep anything he owns, Rowan can't leave the valley, Wren can't rest, and the
  children (Lily, Pip) can't grow up. Rosa's cost is her hands.
- **Rebecca** is the exception: she came five years before Nora, was never given a sweater, and ages
  alongside her. She is Nora's friend through all four acts and the one who puts the clues together.
- **The God Sweater** is different. It is knit by its own wearer, from everfleece the Everlamb gives
  freely, and its price is wealth, not a piece of herself: 90% of her coins, given away to the town.
  Gran worked the pattern out and hid it in three parts (her letters at 50, 75 and 100).
- **Max** is not in Acts 2 to 4. Don't write him.

## The acts

- **Act 2 (age 50), "Loose Threads".** She comes back to her life twenty-five years on and sees that nobody
  has aged. Clues that reward talking to people and poking about: Barbara's bag of dead letters, a
  bakery photograph dated ninety years back, Lily still seven, Lars still "thirty-four". Rebecca compares
  notes with her. Gran's first posthumous letter (kept by Barbara "for when you're fifty") gives her
  **Gran's bell** and the first third of the pattern. Gary has been selling land that belongs to the giant
  Brannoch, who comes to collect; Nora settles it. The act ends with Wren telling her the truth at the
  fountain at night, and Rosa handing over the **moonstone needles**. Themes in play: hire help, grow the
  town, raise its reputation.
- **Act 3 (age 75), "The Whole Cloth".** Wren, three hundred years tired, asks Nora to be mayor (election
  or straight hand-over; Wren stays as deputy and, if Nora allows it, takes her sweater off at last). As
  mayor Nora decides whether the children may choose to grow up. Thistle and the Spirit of Winter turn out
  to be a married couple mid-quarrel; reconciling them opens a warm path through the vale and earns the
  **starlight needles**. Sabrina turns out to have written every book in the café under pen names. Her
  partner offers to take his sweater off and grow old with her. Gran's second letter (the pattern's second
  third). Themes: found new towns, buy the town's shops, passive income, reputation.
- **Act 4 (age 100), "Cast Off".** Gran's last letter, the pattern's final third and her own **evergreen
  needles** (hidden under the floorboard by her rocking chair). She rings Gran's bell in Frostfell Vale at
  dawn; the Everlamb comes; she combs three everfleece. She knits the God Sweater in the hardest knitting
  game there is. Then the choice, on the porch, with her partner (or Rebecca if she has none): **wear it**
  (25 again, plays on for ever, 90% of her coins go to the town), **fold it away** (she keeps her age; an
  ending plays that tells her life back to her from the save's own numbers, and she may keep playing
  afterwards: never lock or delete a save), or **give it away** (to Rebecca, who has aged beside her all
  along: the kindest ending). Each ending has its own scene and a card.

## Character arcs (one twist each)

| Who | Act 2 | Act 3 | Act 4 |
|---|---|---|---|
| Wren | deflects, then confesses she founded the town | hands over the mayoralty; may take her sweater off | old at last and glad of it, or still mayor's deputy |
| Rosa | hands failing; tests Nora's knitting; moonstone needles | teaches the evergreen stitch | watches the last knit |
| Rowan | can't leave the valley and has never said why | (partner) offers to age with her; (not) asks her to walk him past the sign | at the choice if partner |
| Lars | "thirty-four"; the barn radio plays broadcasts from sixty years ago | learns his age, takes it well, throws himself a 140th birthday | at the choice if partner |
| Gary | sold the giant's land; owes Brannoch | goes straight as her town clerk; keeps one thing at last | at the choice if partner |
| Giorgio | asks her to taste for him | bakes from memory for the mayor's feast | tastes one thing again (her choice decides how) |
| Sabrina | cool; doesn't dream | every café book is hers; asks Nora to read the new one | dedicates it |
| Barbara | the dead letters; Gran's letter at 50 | Gran's letter at 75 | Gran's last letter |
| Steve | the plans in his cellar show a second town never built | builds it with her (new towns) | finishes his own porch |
| Rebecca | compares notes; ages with Nora | retires as officer, becomes her deputy and confidante | the third ending |
| Lily, Pip | still seven and nine | may choose to grow up (the mayor's decision) | grown, if she allowed it |
| Thistle, the Spirit | the cauldron feud (built) | a marriage; the reconciliation | bless or dye the fleece |
| Brannoch | comes to collect on Gary's sales | guards the Everlamb's pass; wants a giant scarf | lets her through |
| Gran (Ellie) | letter at 50 | letter at 75 | letter at 100 |

## Interfaces every agent relies on (flags are the glue)

Scenes can only set flags, give items and move people. Code modules poll flags. So:

- **Story flags** are named `a2_*`, `a3_*`, `a4_*` (owned by that act's agent). Shared ones, set by the
  owner and read by anyone:
  `a2_truth_told` (Wren's confession: the end of Act 2's story), `a2_gran_letter` (the bell and pattern 1),
  `a3_mayor` (Nora is mayor), `a3_children_choice` ("grow" or "stay"), `a3_reconciled` (Thistle and the
  Spirit), `a3_gran_letter`, `a4_gran_letter`, `a4_everfleece` (combed), `a4_god_sweater` (knitted),
  `a4_ending` ("wear", "fold" or "give").
- **Needles** (quests.gd owns them): setting the flag `needles_moonstone`, `needles_starlight` or
  `needles_evergreen` (a scene's `@set`) gives that pair; quests.gd notices, shows the item reveal and
  raises the needle floor (6, 7, 8 above ebony's 5). `main.quests.has_needles(id) -> bool`.
- **Gran's bell** (quests.gd): the flag `has_bell` gives it. `main.quests.rang` is a signal
  `(pos: Vector3, hour: float)` emitted whenever she rings it; finale.gd listens for the Everlamb.
- **Reputation** (reputation.gd): `main.reputation.add(source: String, points: float)`,
  `main.reputation.score() -> float` (0 to 100), `main.reputation.level() -> int` (0 to 5),
  `main.reputation.mult() -> float` (what it multiplies town income and buyers' offers by). Any flag whose
  name starts `deed_` counts once as a good deed (points in data/reputation.json), so a scene earns
  reputation with `@set deed_<something>`.
- **Goals**: each act's agent writes `data/goals_act<N>.json` (`{"goals": [...]}`, same shape as
  data/goals.json, each with `"act": N`). New check kinds: `{"check": "flag", "flag": "x"}` and
  `{"check": "stat", "stat": "x", "n": 5}` (a lifetime count kept with `EmpireGoals.note("x")`). An act's
  last goal is its "ready" goal, which exists already for Acts 2 and 3.
- **Hooks in main.gd** (don't edit main.gd; append a Callable in your module's `_ready`):
  `main.extra_rows` `(v) -> Array` of menu rows (`{"id", "label", "enabled"}`; `main._act(id, label,
  enabled)` makes one, `main._shop(row, tab, item, price)` puts it in a seller's shop menu),
  `main.extra_actions` `(v, id) -> bool`, `main.extra_ground_rows` `(g) -> Array`,
  `main.extra_ground_actions` `(id, g) -> bool`, `main.extra_keys` `(keycode, shift) -> bool`,
  `main.extra_panels` `() -> bool`, `main.extra_objectives` `() -> Array` of
  `{"id", "kind": "main"|"side", "text", "target"}`, and `Acts.extra_shift` `(days)`.
- **Checks**: `scripts/checks/<name>_check.gd` runs with `--only=<name>` (no edit to main.gd needed).
- **Cast**: only people who exist: the ten villagers, the seven townsfolk, the keepers (Thistle `witch`,
  Brannoch `giant`, the Spirit `winter`), Nora. No new character models. A new animal is an existing
  model restyled (`WildAnimal.restyle()`), never the horse's or the cashmere goat's.
