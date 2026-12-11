# Revival: tourists (builder notes, 2026-12-11)

Built: `scripts/tourists.gd`, `data/tourists.json`, `data/scenes/tourists.scene`, `scripts/checks/tourists_check.gd`;
changed `scripts/townsfolk.gd`, `data/townsfolk.json`, `scripts/house_sale.gd`.

## How it works
- `tourists.gd` (key `tourists`, `Tourists.on`): hooks `extra_rows` (none), `extra_actions` (first "talk" with a
  tourist plays `tourist_<id>`), `extra_objectives` (a side line per cold tourist) and `Acts.extra_shift`.
- Opens when `act1_done` and: `first_snow_done` if the first_snow module is on, else Act 2 or later. First arrival
  `first_delay` (1) day after it opens, then one every `every` (2) days, 9:00 to 17:00, in the order theo, hank, dev,
  marcus. Arrival sets `tourist_<id>`, `tourists_n`, a toast, and `tf_want_<vid>` = today. Each poll the want is renewed
  for every arrived tourist with no sweater of hers (`npc_sweater_info` or `npc_sweaters`).
- State: `Game.flags["tourists_st"]` {judged, open_day, last_day}. Old saves are judged 1.5 s into the module's life
  (so the first_snow / revival modules judge first): Act 3+, or Act 2 with `first_snow_done` => all four here; Marcus's
  favour started or house owned => `tourist_marcus`.
- townsfolk.gd: `"from_flag"` on a person (kept as node meta `from_flag`); `arrived(p)` is true unless the tourists
  module is on and the flag is unset; `should_be_out()` and the max_out order only count arrived people. New line
  keys: `unless_flag`, `vid` (that person says only their own lines when they have any), `dressed` (true/false: has a
  sweater of hers). `static has_her_sweater(vid)`.
- data/townsfolk.json: run-down lines (`town_rundown` and not `revival_three`), grateful lines (`revival_three`), and
  cold/cosy lines for each tourist.
- house_sale.gd: with the tourists module on, Marcus's rows wait for `tourist_marcus` (`_tourist_gate()`), and his ask and
  sale lines are about a holiday home empty since the snow. Module off: unchanged (labels never changed).

## Lead to do
- Nothing needed in main.gd. Act 3's Pip story calling Pip's parent "June" and Act 2's Hank shed lines are the words/vote
  builders'. saga2's `Lily`/`Pip` rows are unaffected (tf_lily and tf_pip are always in town).
- Dev is a child (tag kid): a tourist kid arrives alone; the scene says "Mum said to ask". Draft.
- The townsfolk scene speakers (Theo, Hank, Dev, Marcus) have no portraits: the box shows no face.

## Not verified
- Walking in visually from the bus stop (checked by state and one screenshot only); the objectives line target is the
  townsperson node (hidden at night). --only=journey with the module off is unchanged by design but not run.
