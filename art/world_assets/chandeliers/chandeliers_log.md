# Chandeliers kiln log (2026-12-06)

Alex: "make 5 different chandeliers with our chatgpt + kiln workflow that you can hang from ceiling and they
give off a light". Reference: `ref/chandeliers_chatgpt.png` (one ChatGPT sheet, five in a row). Script-built in
Blender (`build.py`, cozy_decor style), flat-colour/procedural textures at 256-512 px (wood planks, wicker, fabric
weave), not Tripo. No light bake (hanging pieces, like the wall pieces). Review: `review.py` (Cycles lineup and
closeups) and `sheet.py` -> `review/sheet.png` (reference above, ours below).

Conventions: origin = top of the ceiling cap, everything at y <= 0, front +Z. Glowing surfaces are materials
named `*_glow` (`chandelier_brass_shade_glow`, `_bulb_glow`, `chandelier_lantern_glass_glow`,
`chandelier_crystal_flame_glow`, `chandelier_rattan_inner_glow`). The wagon wheel's six candles are the game's lit
candles (furniture.json "candles"); `build.py` prints `CHANDELIER <kind> {...}` with the light and candle spots
(Godot axes, below the origin; the game adds the 2.6 m ceiling height).

| piece | size (w x h) | triangles | notes |
|---|---|---|---|
| chandelier_wagon | 0.88 x 0.67 m | 9.7k | oak felloes (8), iron tyre, 6 strap+cup stations, 8 spokes, banded hub, three chains to a ring |
| chandelier_brass | 0.79 x 1.03 m | 12.2k | vase-turned column, 5 + 5 curved arms, glowing fabric shades over bulbs |
| chandelier_lantern | 0.64 x 1.06 m | 10.3k | iron ring with 4 arched struts and scrolls, 5 lanterns on chains at 3 depths |
| chandelier_crystal | 0.76 x 0.97 m | 10.4k | 4 + 5 scrolled arms, cream sleeves, flame bulbs, ~40 faceted drops |
| chandelier_rattan | 0.61 x 0.85 m | 12.9k | 22 diagonal reed straps + 5 hoops over a glowing core ball |

## Realism pass
- Chains: oval links, alternate links turned a quarter, each pair interlocked by pitch; the first link sits in
  the cap's collar and the last in the eye / ring / collar it hangs from (checked from the side in the review).
- Wagon: spokes run from the hub's flank to the rim's inside face, not through the rim; felloes are separate
  blocks with a hairline gap (a real wheel's joints); the iron straps wrap the outer face and top, riveted;
  candles stand in cups on the straps (cups are open dishes, the candle stands in the game). Changed: the
  chains attach to eye plates on the rim top between candle stations, not through the candles.
- Brass: arms start at a boss on the column, curve down then up into a socket; shade stays on a bulb, bulb in a
  socket cup, shade rim trimmed in brass. Cut: the first draft's arms ended in mid-air above the sockets.
- Lantern: every lantern has a hook, a ring, a roof lip, four posts, X bracing, a base plate and foot; it hangs
  from a chain that meets a hook on the ring. Chain lengths differ so they don't strike each other.
- Crystal: drops hang from small eyes under the arms and the pans; first draft's drops were blades too thin to
  read, now teardrop prisms. Arms sit on tier collars; the crystal baluster joins both tiers. Honest verdict:
  plainer than the painted reference (no drips on candles, no beads between drops).
- Rattan: straps pass over/under only in the texture, not in the geometry (the two sets just cross). Verdict:
  reads as a woven globe in the game's view; closer than that it is a lattice of flat straps.
