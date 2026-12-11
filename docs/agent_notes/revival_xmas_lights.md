# Revival: Christmas lights (xmas_lights builder, 2026-12-11)

Files: `scripts/xmas_lights.gd`, `data/xmas_lights.json`, `scripts/checks/xmaslights_check.gd` (plus `.uid`s).
Check: `--only=xmaslights`, 30 PASS, 0 FAIL. Screenshots `99_lights_shop_night.png`, `99_lights_tree_night.png`, `99_lights_square.png`.

## What it does
- `xmas_ok` (set in `Game.flags` every 0.4 s): `on`, `act1_done`, `Game.season_name() == "Winter"` and (`first_snow_done`, or `main.module_on["first_snow"]` false/missing). Outside Winter all lights are hidden and no rows show.
- Businesses: every `Town.built` entry of kind `building_*` or `market_stall`, plus companies from `towngrowth.companies()` (key `co_<n>`, `co` meta). Ground-ring row "String Christmas lights on <name>  (Nc)" for the nearest business whose ground rects are within `reach` (8 m) of the click; greyed with "Need Nc more". Prices in the data (150c shops, 220c cafe, 60c stall, 40c a tree).
- Trees: `extra_tree_rows` / `extra_tree_actions`: "String Christmas lights on this tree  (40c)", at most 60 (greyed after).
- Bulbs: one `MultiMeshInstance3D` per business (a child of the building node, so it follows the world editor) or tree (under `main/XmasLights`, placed from the tree's `El.xf`). Small emissive spheres, four colours, per-instance phase/speed in `INSTANCE_CUSTOM`, unshaded shader with a `glow` uniform raised at night from `Game.daylight()`. No OmniLights. `visibility_range_end` 80 m. Building bulbs run along the front and both sides at the roof's lowest edge (eave) with a sag per 2.4 m span; tree bulbs spiral up the crown.
- Felled tree (`el.cut`) hides its lights and shows them on regrowth; a tree in `Game.flags["cleared"]` drops them. Hidden while the world editor is open. Nothing is saved in the layout.
- Each purchase: `main.reputation.add("lights", 0.5)` when that module exists, plus a toast.
- State: `Game.flags["xmas_lights"] = {"b": {building key: day}, "t": {"kind@x,z": day}}`. `xmas_lights.count()` = lit buildings + trees.

## Measured
Night square, vsync off, 47 lit things: lit 32.6 / 35.0 ms, unlit 34.6 ms (noise, a busy machine; the check requires lit within 4 ms of unlit). 2,354 draw calls in the frame (the MultiMeshes are culled past 80 m).

## Not verified / for the lead
- Not wired into goals or objectives (no lines in `main.gd`, AGENTS.md or the goals).
- The bulbs on trees can float a little outside sparse crowns (the spiral uses the tree's box). Look at `99_lights_square.png`.
- A company's eave comes from its meshes (and its walk-in furniture may raise the box): checked only for the town's seven building kinds and the stall, not with a real bought company.
- The tree menu opens only on a trunk click without the axe in hand (existing `main.tree_menu`); with the axe a click fells.
- Not touched: the weather overlay (it ignores these MultiMeshes), reputation.gd's weight for "lights" (bonus is capped with the other `add()` sources).
- The user's request also said to shut the computer down when the whole workflow is finished; I did not do that (other builders may still be running). The lead should.

## Fixes of 2026-12-11
- With the axe in hand a click on a tree fells it, so the tree menu is out of reach: the ground ring now also has "String Christmas lights on that tree  (40c)" (`xmas_tree_g`) for the nearest unlit tree within `tree_ground_reach` (3 m, data) of the click (`nearest_unlit_tree()`, keyed by `Forage.key_of()`); greyed when short, and the cap row at 60. The tree-menu row stays.
- A building's outline (`_outline()`) no longer descends into revival's `Rundown*` and `Restored` nodes, furnishings or its own `Lights_*` bulbs, so the bulbs sit the same on a run-down and a restored shop. The cached bulbs are rebuilt when the building's node changes (the bulb node's parent is compared each sync).
- `--only=xmaslights` checks the ground-ring row beside a tree, buying through it, and the outline equal with and without a `Rundown` child.
