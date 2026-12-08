# pacing: Acts 2 to 4 played together and re-gated (agent `pacing`, 2026-12-08)

## For AGENTS.md

## Pacing of the later acts (2026-12-08)

- Alex wants "a constant sense of progress" over 30 to 40 hours: Acts 2 and 3 about 25 to 30 game days each, Act 4 shorter. Each act's story is gated by days since its skip (`a2_dayN` from `data/saga2.json` "day_gates"; `a3_dN` every 2 days from `data/saga3.json`; Act 4 by its goodbyes). The rules the gates now keep: no act's spine can be finished in under about 12 days (Acts 2 and 3) or about 5 (Act 4), even played flat out; no more than two days running in an act's first twenty with nothing new from the story; each act's goal list alternates a story goal and a grind goal, so the three on screen mix them.
- **Act 2** (`act2.scene`): Rebecca's notes wait for day 3 (`a2_rebecca_2`), Gran's letter for day 5 (`a2_barbara_2`), Rebecca's last scene for day 8, Wren's invitation to the fountain for day 10 (`a2_wren_3`); the side talks were spread to fill the tail (Wren 2 day 9, Giorgio 3 day 13, Sabrina 3 day 14, Steve 3 day 16, Barbara 3 day 18). Gates: 2, 3, 4, 5, 6, 8, 9, 10, 12, 13, 14, 16, 18.
- **Act 3** (`act3.scene`, `data/saga3.json`): the quiet hand-over waits for day 2, the election for 3 days (`election_wait`), the deputy (and so the desk) for day 4; petitions every 2 days from then, the children's after three answered (`children_after` 3), so five are answered by day 12; Wren asks to rest 6 days after the chain (`wren_rest_wait`); the reconciliation starts day 6 (Barbara's letters), Giorgio's cake waits for day 8 and the fountain meeting for day 10 (`saga3._near_fountain()` checks `a3_d10` too, since `story.play()` ignores `@requires`); Gran's letter at 75 is day 12; Steve's site and Rowan's chalk marks day 16, Giorgio's memory day 18. Objectives say "(in a day or two)" while a beat's gate is shut (`saga3._soon()`).
- **Act 4** (`finale.gd`, `data/finale.json` `goodbyes`, `goodbyes_days`): the porch choice waits until five of the villagers' closing talks (`Finale.GOODBYES`: the nine `a4_*_close` and Rosa's send-off) have been heard, or six days after the God Sweater was knitted (`a4_god_day`), whichever is first, so it can't deadlock. Meanwhile the porch rows are greyed "Say your goodbyes first (n of 5)" and the Objectives line is "Say your goodbyes around town before you decide (n of 5)", pointing at the next villager not yet heard.
- **The hand-off into Act 4**: act4.scene tested `a3_partner_ages` and `a3_wren_rests`, text flags ("yes"/"no") that `bool()` reads as true either way; it now tests the mirrors `a3_partner_ages_yes` and `a3_wren_rests_yes`. It tested `a3_rowan_walked` and `a3_feast`, which nothing set: now `a3_rowan_tried` (the walked line reworded to the sign and the chalk) and `deed_mayors_feast`. `--only=journey` checks every `a3_` flag Act 4 tests is set by Act 3 and none is a text flag.
- Plurals: the endings' numbers are `{days_s}`, `{knits_s}`, `{animals_s}` ("1 day", "2 days": `Finale._n()`), and the campaign line reads "in a day" / "in N days".
- `--only=journey` now plays Act 3 by real talks and rows a day at a time (every villager once a day, the desk through Wren's row and the panel's buttons, the keepers' rows, the fountain at dusk), prints a `JOURNEY pacing act3 dN: ...` line per day, and checks the spine's day, the starlight needles raising `empire.needle_floor()`, the goals and the hand-off.

## Before and after (days since the skip; spine = the act's main thread)

| Act | spine done, before | spine done, after (journey, flat out) | longest empty stretch in days 1-20, before | after |
|---|---|---|---|---|
| 2 | day 4 to 5 | day 11 (fountain day 10, Rosa day 11, then her knit test) | 5 (days 16-20) | 2 (19-20) |
| 3 | day 4 (desk from day 0, children by day 2) | day 14 | not measured (never played) | 0 when talked to daily (journey) |
| 4 | day 1 to 2 | porch from day 6 (5 goodbyes, one a day) | n/a | n/a |

Act 3 as played by `--only=journey` (every villager talked to once a day): d1 Wren asks, Gary runs, endorsements; d2 Rebecca retires; d3 Lars's age; d4 election; d5 Gary resigns, clerk; d6 deputy, desk 1, rift, Thistle, Spirit; d7 feast; d8 Lars's party, the cake, desk 2; d9 Steve's cellar; d10 desk 3, the children, the fountain (starlight: needle floor 6 -> 7); d11 Wren rests, Sabrina's new book; d12 Gran's letter, the children's payoff, partner (Rebecca), desk 4; d13 Gary keeps; d14 Rowan's sign, desk 5.

## What playing Act 3 for real found
- act4.scene tested `a3_partner_ages` / `a3_wren_rests` as bools: "no" read as yes, so a partner who refused to age got the "aged with her" lines. Fixed (the `_yes` mirrors).
- act4.scene tested `a3_rowan_walked` and `a3_feast`, which nothing sets: fixed to `a3_rowan_tried` and `deed_mayors_feast`.
- Act 3's spine could end on day 2 to 4; now 14.
- The election objective said "in 1 days"; the endings' cards "1 days". Fixed.

## Not verified
- The election won (the journey's town elected Gary, who resigned) and the quiet hand-over in the journey (saga3_check covers both).
- Act 3's goals: the grind ones (caught, requests, face_sales, hamlets) were marked done and `towns_two` / `shops_one` set directly; the hamlets were marked found directly.
- Pacing for a player who doesn't talk to everyone daily (longer, not shorter, so the minimums hold).
- Screenshots `99_journey_act3_*.png` not looked at.

## Results (2026-12-08)
journey 98/0, saga2 41/0, saga3 50/0, finale 57/0, goals 27/0, acts 20/0, objectives 22/0.

## Models still needed
- None.
