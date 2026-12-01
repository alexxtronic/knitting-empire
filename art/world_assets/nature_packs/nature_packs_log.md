# Nature packs: trees, palms, cactuses and the treasure chest (kiln log)

Alex, 2026-12-01: "three new asset packs here: 1. has assets for the desert and beach, put palm trees along
the beach and dessert, cactuses in the desert area ... 2. has trees and a closed chest, replace all chests
with this new asset ... 3. more trees and open chest, use open chest for when she opens a chest, i'll
scatter trees myself. Put all trees in god mode so I can scatter them".

## Sources

Three Tripo exports (zips in Alex's Downloads, not the repo), each a `base.obj` of 500,000 triangles with
2048 px diffuse, normal, roughness and metallic maps, several models standing in a grid:

| Pack (the build's name) | Zip | Pieces |
|---|---|---|
| `desert` (Alex's pack 1) | `b1ba77cd-...zip` | two coconut palms, a saguaro, a prickly pear, a barrel cactus, an organ-pipe clump |
| `closed` (Alex's pack 2) | `66c52422-...zip` | a weeping willow, a red maple, the chest shut |
| `open` (Alex's pack 3) | `f4b4aa27-...zip` | the chest with its lid up, an oak, a fir, a slim young tree |

The zips were handed over in another order than Alex's numbering; they are told apart by what is in them.

## Build

`build.py` (copied from `fun_decor/build.py`): cut the grid by cell, stand each piece facing +Z, scale it,
thin it, bake Tripo's colour and normal onto the thin copy, export one mesh with one material.

```bash
Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/nature_packs/build.py -- \
    desert <folder> closed <folder> open <folder> [--render] [--only id,id]
```

| id | size (m) | triangles | texture |
|---|---|---|---|
| `tree_palm` | 6.2 high | 6,000 | 2048 |
| `tree_palm_small` | 3.8 high | 6,000 | 2048 |
| `cactus_saguaro` | 3.0 high | 4,000 | 1024 |
| `cactus_prickly` | 1.5 high | 4,000 | 1024 |
| `cactus_barrel` | 0.75 high | 4,000 | 1024 |
| `cactus_organ` | 2.6 high | 4,000 | 1024 |
| `tree_willow` | 6.4 high, 7.3 across | 7,800 | 2048 |
| `tree_maple_red` | 6.4 high, 7.5 across | 115,400 | Tripo's own, 2048 |
| `tree_oak` | 7.2 high, 8.2 across | 78,100 | Tripo's own, 2048 |
| `tree_fir` | 7.4 high | 38,600 | Tripo's own, 2048 |
| `tree_sapling` | 5.5 high | 7,900 | 2048 |
| `chest_closed` | 0.87 wide, 0.63 high | 5,000 | 1024 |
| `chest_open` | 0.89 wide, 0.89 high | 5,000 | 1024 |

The game's own trees are about 6.7 to 7.9 m, so these stand among them. They are heavier than the game's
script-built trees (2,000 to 2,700 triangles): fine for the eighty-odd palms the lands scatter. The red
maple, the oak and the fir are far heavier again: see below.

Decisions:

- **Every tree's id starts `tree_`**, the palms' too: the world editor lists that prefix under Trees,
  blocks the walking grid by the trunk only, Build & Buy prices it as a tree and the axe fells it.
- **A plant's origin is under the foot of its trunk**, not the middle of its box. The game blocks the grid
  round a tree's origin, and the red maple's trunk is 0.55 m from its box's middle, the palms' lean further.
- **Both chests are scaled by the width of the box, not the height**, so the open chest is the shut one
  with its lid up, and both face +Z (the lock to the front), origin under the middle of the box.
- `cactus_saguaro` and `cactus_barrel` are the names the dunes' scatter list was already waiting for.

## The red maple, the oak and the fir, again (the same day)

The first red maple, oak and fir came off the shared sheets, a third or a quarter of a 500,000-triangle
export each, thinned to 8,000 triangles with a re-baked texture. Alex then sent "higher quality models" of
those three, one model to an export (`maple_hq` `83395faa-...zip`, `oak_hq` `002f45de-...zip`, `fir_hq`
`3abf872f-...zip`), and they replace the first three under the same ids.

Each is one closed surface of 500,000 triangles with thousands of holes through it between the leaves
(by its vertex, edge and face counts the maple has about 5,000, the oak 2,000, the fir 400). Thinning
can't close a hole, so cut to 24,000 the maple stuck at 49,000 with its trunk collapsed to a few big
triangles; and baking the colour onto a thinned copy came out with black triangles (leaves folded over
by the thinning, whose bake rays leave the tree) and a blurred atlas (the unwrap of that many scraps
covered 8% of it). Alex asked why they were being reduced at all. So these three are thinned far less
(maple 120,000 asked, 115,400 got; oak 80,000; fir 40,000) and keep Tripo's own UVs and 2048 px colour
and normal maps, which the thinning carries along: `keep_texture()`. They look like his exports.

What that costs, measured with `-- --treeswap=maple_green:oak,maple_autumn:maple_red,spruce:fir` (every
tree in the game drawn with these) in `--only=perf` at Medium, 1280 x 800, M4 MacBook Air, a busy machine:

| Spot | the game's trees | all swapped for these three | all swapped for the 8k sapling |
|---|---|---|---|
| farm by day | 14.6 ms (68 fps), 1.6M triangles | 296 ms (3 fps), 88M | 43 ms, 2.1M (the first spot of a run: noisy, 14.6 to 30.3 ms unswapped) |
| woods by day | 16.6 ms (60 fps), 0.8M | 204 ms (5 fps), 53M | 22.0 ms (46 fps), 1.0M |
| swamp at dawn | 16.7 ms (60 fps), 0.5M | 176 ms (6 fps), 39M | 16.7 ms (60 fps), 0.6M |

So: placed by hand as landmark trees, yes; as a replacement for every tree, no, not at this detail. A
wholesale replacement wants versions of about 8,000 triangles (Godot's own LODs carry those: the
triangle count hardly rose). The sapling column is one run on a busy machine, and the unswapped rows sit
at 60 fps as if capped, so read "about a quarter off in the woods" as indicative, not measured. Godot's
LODs gave the detailed three no relief (the triangle counts), and how many of them one view can hold
before it shows is not measured. In the game they draw as in Blender (the swap run's
`63_perf_woods_day.png`: the maple's leaves and the oak's bark as in the review renders).

`review/closed.png` and `review/open.png` still show the first maple, oak and fir; `maple_hq.png`,
`oak_hq.png` and `fir_hq.png` show the ones that ship. The shut chest is in `75_explore_chest_closed.png`.

## Realism pass (AGENTS.md, 2026-11-29)

Rendered as the game has them beside a 1.7 m post (`review/desert.png`, `closed.png`, `open.png`) and
looked at in the game (`--only=explore`: `75_explore_cactus.png`, `75_explore_dunes_palms.png`,
`75_explore_beach_palms.png`, `75_explore_chest_closed.png`, `75_explore_chest_open.png`).

- **The disc of ground under each plant.** Tripo stood every plant on a little island of ground. A real
  tree has no plinth: on the game's grass the willow's tan mat and above all the red maple's bright red
  one read as a toy's base. Each plant is sunk until its mat is in the ground (`SINK`: 1.2% of its height
  for the palms and cactuses, 1.8 to 2.2% for the oak, fir and sapling, 3 to 3.4% for the willow and the
  red maple) and what ends up under the ground is cut away. What is left is what a real one has: roots flaring
  into the ground, a few stones and tufts at the foot. The stray red droplet beside the maple went with it.
- **Palms.** Ringed trunk swelling at the foot, a crown of fronds from one point, coconuts under the
  crown: as a coconut palm. The lean is right for a beach palm. Stylised (fat trunk, few fronds) like the
  rest of the game's models. Kept.
- **Saguaro, organ pipe, barrel, prickly pear.** Ribbed columns with arms that leave the trunk and turn up;
  a ribbed barrel with a flower on top; flat pads growing from pads with flowers on their rims. Each as the
  real plant grows. Sizes are real ones (a young saguaro of 3 m, a 0.75 m barrel, a 1.5 m prickly pear).
- **Willow.** Curtains of hanging fronds from a short thick trunk: reads as a weeping willow. Its leaves are
  yellow-green slabs rather than threads, which is the style. Kept.
- **Red maple.** A pale trunk under a crown of separate red and orange maple leaves, plants and stones at
  its foot. The trunk is a little faceted (the triangles went to the leaves). Kept as his.
- **Oak, fir, sapling.** Proportions hold: a wide oak on a buttressed trunk with furrowed bark and leaf
  by leaf crowns, a fir in tiers of drooping boughs on a short bole, a slim tree with a twisting trunk.
- **Chests.** Planks banded with riveted straps, a hasp and keyhole plate at the front, ring handles at the
  ends, a domed lid; the open one's lid stands on its back edge where hinges would be, and the box is
  empty inside, with plank walls. Real chests are built this way. The straps are wood-coloured rather
  than iron, as Alex's export has them. At 0.87 m wide it is a sea chest's size. The shut and the open
  chest are two separate Tripo models, so the grain differs a little between them; side by side in the
  game the swap reads as the same chest opened.

Verdict: all thirteen ship. Nothing was dropped.

## Not done

- No light bake (`art/world_assets/light_bake`): like the game's other trees, rocks and scattered
  scenery these are drawn as MultiMeshes and carry none.
- No wind in the leaves: the game's own trees use `tree_leaves.gdshader` by material name; these are one
  baked material each and stand still.
