# finale: Act 4, "Cast Off" (2026-12-08)

## For AGENTS.md

## Act 4, "Cast Off": `scripts/finale.gd`, `data/finale.json`, `data/scenes/act4.scene`, `data/goals_act4.json` (2026-12-08)

- Alex: "a finale in act 4 ... play on until she dies, or give 90% of her wealth for the God Sweater and stay young forever, keeping her assets." Nora is 100. Every line and number is a DRAFT.
- **Nothing before Act 4** (`finale.live()`: `Game.act >= 4` and `act1_done`). On its first tick `start()` sets `a4_started` and, for a save that skipped them, `a2_truth_told`; the letter scene sets `has_bell`, `a2_gran_letter` and `a3_gran_letter` too, so a bare Act 4 save can't dead-end.
- **The spine**, each step a flag, so a save mid-way works:
  1. Barbara's row "Ask about Gran's last letter" (`main.extra_rows`) plays `a4_letter`: Gran's last letter in full (memory mode), the pattern's last line ("the wearer knits it"), where her needles are. `a4_gran_letter`.
  2. **The floorboard** (`Floorboard`, a click box and a stand-in board, a child of Gran's rocking chair: the first rocking chair in `main.furniture` no hired granny sits in, rebuilt if it moves or goes). "Lift the loose floorboard" plays `a4_floorboard`: `needles_evergreen` (quests.gd's flag for the needles) and `a4_needles`. Furniture menus don't call `extra_rows`, which is why it's its own click box.
  3. Reaching Frostfell Vale (`regions.defs["frostfell"]["walk"]`) with the needles plays `a4_giant` once (`a4_giant_met`). The cold is the vale's own cost (hazards.gd); nothing is locked.
  4. **Gran's bell**: `finale.ring(pos, hour)`, from quests.gd's `rang` signal when it exists, else the ground ring's "Ring Gran's bell" in the vale while `has_bell`. Outside the vale or outside `dawn` (5:00 to 7:00) it says why in a toast (`last_hint`); at dawn **the Everlamb** comes: `Everlamb`, finale's own node (not in data/wildlife.json), the woolly sheep restyled small and pale gold (`WildAnimal.restyle()`) with `Stars.badge()`'s five-star glow and no stars, appearing `appear` m off on open ground and walking up to her; then `a4_everlamb`. Its menu's "Comb the Everlamb" gives `a4_everfleece` = 3 (a flag count, not a bag item) and plays `a4_combed`. It never comes twice.
  5. Optional: Thistle's and the Spirit's menus get "Show her/him the everfleece" (`a4_thistle`, `a4_spirit`: `a4_dyed`, `a4_blessed`, deeds).
  6. **The God Sweater**: the floorboard's "Knit the God Sweater" seats her in Gran's chair and opens `main.knit` at level 6 (`KnitCraft.level_opts(6)`) on the hardest, longest song (`Finale.hardest_song()`); main's own `_on_knit_finished` is unhooked for the run and put back. The first go must be played; after it the "play or skip?" question allows autopilot. A poor result still makes it ("The stitches hold. Barely."). `a4_god_sweater`, `a4_knit_stars`, `a4_knit_great`/`a4_knit_poor`. It is not in `Game.sweaters`.
  7. **The choice**: on the porch (`porch` in the data, the house's porch as acts.scene has it) at dusk (from 17:30, once an evening by itself, or the floorboard's or the porch's ground row) `a4_choice` plays with her partner (Rowan, Lars, Gary; their Act 3 "aged with her" variants on `a3_partner_ages`) or Rebecca, and Wren. Options set `a4_pick_*`; `_on_scene_finished` makes the ending once (`choose()`) and plays its scene; "Not tonight" changes nothing.
     - **wear**: she keeps `floor(coins * keep_share)` (10%), the rest is `a4_paid`, given to the town (not a sale, not on the ledger; `main.reputation.add("god_sweater", ...)` if reputation.gd has it). `Game.age()` is 25 for good (game_state.gd) and `act_frame.apply_model()` uses Act 1's model (acts.gd, one line). Card "And she lived."
     - **fold**: her age and everything kept; `a4_end_fold` tells her life back from the save (`finale.tokens()`: days, sweaters knitted, animals, the ledger's lifetime total, her three closest friends, her partner, the children, Wren); the card's "Keep playing" sleeps her to the next morning on the porch. Nothing is locked or deleted.
     - **give**: to Rebecca (`deed_gave_rebecca`), or, a fourth option only when `a3_children_choice` is "stay", to Lily (`deed_gave_lily`, narration: Lily has no portrait). She plays on at 100.
     `a4_ending` is the string; scenes test only the boolean mirrors `a4_end_wear/_fold/_give`, `a4_ended`, `a4_kids_stay/_grew`, `a4_gave_lily` (story.gd can't compare strings). Each ending can be watched again from the floorboard's "Remember…" rows (`a4_seen_<e>`), which never pays twice.
- Numbers in scene text: `{price}`, `{keep}`, `{paid}`, `{coins}`, `{days}`, `{knits}`, `{animals}`, `{earned}`, `{friends}` are filled into a scene's ops from the save by `finale.prime(id)` before it plays (the templates are kept).
- **The road**: closing talk scenes, one a day (`@daily @once`, `@requires a4_started`), for Wren, Rowan, Lars, Gary, Giorgio, Sabrina, Steve, Rebecca and Barbara (after the letter); Rosa's is the town's send-off once she has the needles. After the ending each of the ten has an epilogue that differs by ending (`a4_epi_*`, `@requires a4_ended`).
- Goals: `data/goals_act4.json`, five "flag" goals (1,000 to 3,000c), no "ready". Objectives: `finale.objectives()` through `main.extra_objectives`: Barbara, the floorboard, a spot in the vale (`vale_spot()`, the open cell nearest its middle, read live), the Everlamb, the floorboard again, the porch.
- `Finale.on` is off in the autotest but for `--only=finale` (`scripts/checks/finale_check.gd`, about four minutes): the whole spine from a bare Act 4 state, both bell hints, the lamb's look, the knit played and on autopilot, every ending and "Not tonight" from one saved state (10% kept exactly, 25 / 100, Keep playing), "Remember", every `a4_*` scene to its end under three flag sets, every speaker's portrait, no unfilled token. Saves `99_finale_letter.png`, `99_finale_lamb.png`, `99_finale_knit.png`, `99_finale_porch.png`, `99_finale_card.png`.
- Not built: dying ("play on until she dies" is not an event; she plays on at 100), a cutscene camera for the Everlamb beyond following her, a real floorboard prop, the God Sweater as something she wears visibly (it's a flag), the Act 4 goals' end state (see below).

## Models still needed
- The Everlamb (a lamb model of its own; now the woolly sheep at half size, tinted pale gold, with the five-star glow).
- The loose floorboard (a single box board beside the chair).
- Gran's evergreen needles and the God Sweater, if they are ever shown.

## Worked round / suspect
- **empire_goals.gd ~540**: once every Act 4 goal is done, the list says "Ready for the next chapter / Begin it from your bed". There is no Act 5. Suggested one-line fix (lead): `if w.is_empty() and Game.act < 4:`.
- Keepers speak as "Witch", "Giant" and "Winter" (the speaker's name is the portrait id; "Thistle"/"Brannoch" would lose the portrait).
- Act 3 flags I read but don't own and guessed the names of (all optional, a neutral line plays when unset): `a3_rowan_walked`, `a3_lars_knows`, `a3_gary_straight`, `a3_feast`, `a3_sabrina_read`. The Act 3 agent should set these or tell the lead the real names.
- Furniture menus have no `extra_rows` hook, hence the floorboard click box beside the chair rather than rows on the chair.
- The porch position is the house's porch as acts.scene hard-codes it (9.8, 3.0); if the house moves, both move.
- `game_state.gd` `age()` and acts.gd `apply_model()` each got one line for "wear".
