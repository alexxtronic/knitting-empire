# Luxury interior pack: kiln log

2026-12-01. Alex sent a Tripo export (zip in his Downloads, not the repo: `base.obj`, 500k faces, with diffuse,
normal, roughness, metallic and emissive maps): fifteen mid-century "luxury interior" pieces standing in a 5 x 3
grid, in cognac leather, green velvet, bouclé, walnut, oak, brass and glass. His words: "One pack of items are
'luxury interior' items that will all be priced 40% more than average ... Price as you see best."

`build.py` (copied from `tripo_decor/build.py`) cuts it by grid cell into one model per piece, turns the ones
Tripo set at an angle, squashes the two it made too deep, stands each on the ground at a real size, thins it to
10k triangles and bakes colour and normal (and, for the two lamps, emissive) at 1024 px.
`review.py` renders `review/views_front.png`, `views_side.png`, `views_top.png` (orthographic, from the
exported GLBs) and `review/closeups.png`. `review/lineup.png` is the build's own render.

## The pieces

| id | what it is | size (w x d x h, m) | real-world reference |
|---|---|---|---|
| `egg_chair_leather` | leather egg chair on a four-star swivel base | 1.04 x 0.86 x 1.07 | Jacobsen Egg: 0.86 x 0.95 x 1.07 |
| `footstool_leather` | its matching swivel footstool | 0.56 x 0.49 x 0.40 | Egg footstool: 0.56 x 0.40 x 0.37 |
| `lounge_chair_velvet` | bentwood cantilever lounger, green velvet | 0.69 x 0.84 x 0.80 | Aalto/Poäng type: 0.68 x 0.82 x 0.80 |
| `wishbone_chair` | oak wishbone chair, paper-cord seat | 0.62 x 0.61 x 0.76 | CH24: 0.55 x 0.51 x 0.76 |
| `sideboard_tambour` | walnut tambour-door sideboard, rounded ends | 1.40 x 0.46 x 0.80 | tambour credenzas: 1.4 to 1.8 x 0.45 x 0.75 to 0.80 |
| `pendant_tiered` | tiered cream-and-brass pendant (hangs) | 0.72 x 0.69 x 0.62 | PH 5 type: 0.50 to 0.70 wide |
| `mushroom_lamp_cream` | mushroom table lamp, glowing cream dome | 0.46 x 0.48 x 0.50 | Panthella type: 0.40 to 0.50 |
| `vase_glass` | pale sea-glass vase | 0.31 x 0.30 x 0.36 | a large floor/table vase, 0.30 to 0.40 |
| `relief_panel` | abstract relief art panel (wall) | 0.80 x 0.03 x 0.74 | the catalogue's paintings are 0.66 to 0.94 |
| `coffee_table_pedestal` | walnut pedestal side/coffee table | 0.74 x 0.75 x 0.44 | pedestal coffee tables: 0.40 to 0.45 high |
| `wall_clock_brass` | brass-rimmed wall clock (wall) | 0.40 x 0.06 x 0.42 | 0.30 to 0.40 across |
| `mirror_pebble` | walnut-framed pebble mirror (wall) | 0.62 x 0.04 x 0.95 | organic wall mirrors: 0.50 to 0.60 x 0.90 |
| `swan_chair_velvet` | green velvet swan chair on splayed legs | 0.86 x 0.79 x 0.80 | Jacobsen Swan: 0.74 x 0.68 x 0.77 |
| `nesting_tables` | three oak nesting tables | 0.70 x 0.73 x 0.52 | nesting sets: tallest 0.50 to 0.55 |

## What the build had to fix

- **Facing.** Tripo set several pieces at an angle. `YAW` turns each to face the front: the turn that gives the
  smallest footprint, checked by eye from above and the side. The lounger is −29°, the swan chair −18°, the mirror
  −20°, the wishbone chair +13°. The egg chair is round, so the smallest footprint was a quarter turn off (it
  faced sideways at +38°): it is −52°, checked in `views_front.png`. The nesting tables stay fanned out, as made.
- **Depth.** The sideboard came out 0.91 m deep, twice a real one: squashed to 0.46 (`DEPTH`). The mirror came
  out a 0.32 m slab: squashed to 3.5 cm, a frame on a wall.
- **Height.** The sideboard was 0.92 m high at 1.6 m wide: sized by its height to 0.80 instead (1.40 wide). The
  pedestal table was 0.54 m high at 0.9 m wide: sized to 0.44 high, the height of a real coffee table.
- **Glow.** Tripo's emissive map lit the lamp shades, but also the vase, the clock's face and the mirror, which
  would glow at night. Only the two lamps (`GLOW`) get their emissive baked.

## Realism pass (AGENTS.md Rules)

Each piece was rendered as the game sees it (`views_*.png`) and close up (`closeups.png`), and compared with the
real designs in the table above.

- **Dropped: `cushions_velvet`**, a green velvet cushion and a bouclé one, standing upright on the floor leaning
  on each other. Real cushions lie on a sofa or chair, and the catalogue can't set a piece on a sofa. On the
  floor by themselves they read as a mistake. The build cuts them out of the export and doesn't make them (`DROP`).
- **Renamed: the vase.** Tripo's "glass" vase is opaque, pale blue and glossy. It reads as sea glass or
  glazed ceramic, not clear glass, so it is the "Sea-glass Vase" (id `vase_glass` kept).
- **Kept with a note: the sideboard's rounded ends.** Real tambour sideboards are mostly square-ended, but
  oval and pill-shaped credenzas are made, and its doors, handle and splayed legs are right.
- **Kept: the egg chair is a little wide** (1.04 m against the real 0.86): Tripo flared the wings. It still
  reads as an egg chair from every side.
- **Kept: the wishbone chair** has a small stub where the cord seat meets the right rail, visible only close up.
- **Kept: the mirror's painted reflection** (a window's light), as the easel mirror in `tripo_decor` has.
- Everything else stands on its own legs or base, at a real size, joined as a real one is.

## Prices: 40% over a comparable catalogue piece

All drafts. Wooden pieces take a quarter of the price in wood.

| piece | comparable piece | its price | x 1.4 | price | wood |
|---|---|---|---|---|---|
| Leather Egg Chair | `wingback_chair` Velvet Armchair | 300 | 420 | 420 | |
| Leather Footstool | `knit_pouf` Chunky Knit Pouf | 70 | 98 | 100 | |
| Bentwood Velvet Lounger | `wingback_chair` Velvet Armchair | 300 | 420 | 420 | |
| Wishbone Chair | `chair_spindle` Spindle Chair | 70 | 98 | 100 | 25 |
| Walnut Tambour Sideboard | `dresser` Chest of Drawers | 220 | 308 | 310 | 78 |
| Tiered Pendant Lamp | `lamp` Floor Lamp | 120 | 168 | 170 | |
| Mushroom Table Lamp | `mushroom_lamp` Toadstool Lamp | 120 | 168 | 170 | |
| Sea-glass Vase | `cactus_trio` Cactus Trio | 45 | 63 | 65 | |
| Abstract Relief Panel | the five paintings, on average | 284 | 398 | 400 | |
| Walnut Pedestal Table | `coffee_table_oak` Oak Side Table | 140 | 196 | 195 | 49 |
| Brass Wall Clock | `clock_sage` Sage Wall Clock | 60 | 84 | 85 | |
| Walnut Pebble Mirror | `arch_mirror` Arched Floor Mirror | 150 | 210 | 210 | |
| Velvet Swan Chair | `scallop_chair` Shell Chair | 240 | 336 | 335 | |
| Nesting Tables | `coffee_table_oak` Oak Side Table | 140 | 196 | 195 | 49 |

## In the game

- `data/furniture.json`: shop `indoors`, mostly Living (the wishbone chair and clock in Kitchen, the mirror in Bed & Study).
- The three wall pieces have `hang` (panel 1.2, clock 1.5, mirror 1.0) and `flat`, and aren't light-baked.
- The pendant hangs at 1.95 m (its cord's top at 2.57, under the 2.6 m walls), `flat` so it blocks no one, with its
  `light` inside the shade at 2.12. It is light-baked off the ground (`(0.6, False)`). The table lamp's light is at
  0.38 m, in its dome.
- The other ten are light-baked as floor pieces (`PROPS` in `light_bake/build.py`, `Lighting.BAKED`).
- `--only=luxury` (`scripts/luxury_check.gd`): each piece is its model at the catalogue's height with a catalogue
  picture, and Build mode finds each a spot in her cleared house. Saves `93_luxury_catalog.png`, `93_luxury_<n>.png`.
