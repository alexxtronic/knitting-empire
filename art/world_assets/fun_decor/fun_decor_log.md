# Fun house pieces: kiln log

2026-12-01. Alex sent a Tripo export (zip in his Downloads, not the repo: `base.obj`, 500k faces, with diffuse,
normal, roughness and metallic maps) of fifteen "fun things for around the house" in a 5 x 3 grid. His words:
"typically priced except the stereo system a bit more expensive. Price as you see best."

`build.py` is a copy of `art/world_assets/tripo_decor/build.py` (same steps: cut by grid cell, stand on the ground
facing +Z, scale, thin to 10k triangles, bake colour and normal at 1024 px, export un-Draco'd GLB).
`review.py` renders each GLB from a three-quarter and a side view; `sheet.py` joins them into `review/sheet.png`.

## The grid

| row | pieces, left to right |
|---|---|
| top | stereo_set, aquarium, dome_lamp, desk_globe, espresso_machine |
| middle | bar_cart, boucle_chair, arch_bookcase, record_stand, arc_lamp_brass |
| bottom | chess_set, aroma_diffuser, (dog_bed, dropped), knit_basket, retro_speaker |

25 loose parts, cut at `ROW_Z` 0.73, 0.33 and `COL_X` -0.56, -0.18, 0.22, 0.61 in the export's own units.
The yarn basket is named `knit_basket` because `assets/props/yarn_basket.glb` is already the crops-and-yarn
basket. The first build overwrote that file by mistake, and it was put back from git.

## Sizes (metres, wide x deep x high)

stereo 1.45 x 0.50 x 1.05, aquarium 1.03 x 0.52 x 0.95, dome lamp 0.55 x 0.52 x 0.55, globe 0.47 x 0.42 x 0.60,
espresso machine 0.36 x 0.40 x 0.42, bar cart 0.91 x 0.55 x 1.00, boucle chair 1.06 x 1.08 x 0.78, arched
bookcase 1.36 x 0.42 x 1.75, record stand 0.85 x 0.79 x 0.66, arc lamp 1.49 x 0.83 x 1.95, chess set
0.48 x 0.54 x 0.13, diffuser 0.18 x 0.19 x 0.22, knitting basket 0.55 x 0.49 x 0.48, portable speaker
0.18 x 0.17 x 0.32.

## Realism pass

Each piece was rendered as the game will have it, then compared with the real object.

- **Stereo**: the speakers and the cabinet read well. The record player on top was a crumpled grey lid that
  looked like nothing real. Fix (`turntable()`): cut everything standing on the cabinet between the speakers
  and model a turntable there instead: a walnut plinth, a black platter, a record with a red label, and a
  tonearm with its pivot and headshell. Tripo made the whole set 1.0 m deep, when real tower speakers and a
  cabinet are about 0.35 to 0.45 m deep, so it's squashed to 0.5 m (`DEPTH`).
- **Chess set**: Tripo tilted the board about 20 degrees. A plane fit on the whole set didn't fix it, because
  the pieces pulled the fit off. `level()` now turns the board's underside to face straight down.
- **Arched bookcase**: it was 0.81 m deep, against 0.35 to 0.4 for a real one, so it's squashed to 0.42.
  It's wide for its height (1.36 m) but reads as a wide arched cabinet, so it's kept.
- **Bar cart**: the trailing plant made it 0.82 deep; it's squashed to 0.55 (a real cart is about 0.45).
- **Dog bed**: dropped (`DROP`). A sleeping golden retriever is fused into the cushion. No real dog bed comes
  with a dog, and a statue dog beside Nora's real one would look wrong. It wants a new export without the dog.
- **Kept as they came**: aquarium (water and plants read right; the water is still, as in a photo), dome lamp,
  globe on its meridian and stand, espresso machine (portafilter, cup and steam wand all there), boucle chair
  on its plinth, record stand on splayed legs, brass arc lamp on its marble base, diffuser, knitting basket
  (balls and needles), and the lantern-shaped portable speaker.

## In the game

`data/furniture.json`: all indoors, shop `indoors`. Prices are drafts:

- stereo 950c (the set piece: under the pinball machine's 1,500c, above the CRT TV's 350c)
- aquarium 420c
- arched bookcase 300c / 75 wood
- boucle chair 280c
- espresso machine 240c
- arc lamp 220c
- bar cart 180c
- record stand 140c / 35 wood
- portable speaker 120c
- dome lamp 90c
- globe 85c
- chess set 60c / 15 wood
- knitting basket 55c
- diffuser 35c

The lamps have a `light`: the dome lamp at [0, 0.24, 0.03], under the dome, and the arc lamp at
[-0.55, 1.36, 0.06], under its shade. Found from the shade's underside faces.

All fourteen stand on the floor, so all fourteen are in the light bake (`PROPS`, `Lighting.BAKED`).
`--only=fun` (`scripts/fun_check.gd`) checks them.
