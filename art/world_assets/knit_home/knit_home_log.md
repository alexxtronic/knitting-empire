# Knitted things for the house: build log

Alex, 2026-12-09: knitted rugs (a rectangle like Gran's, and a round one), a cushion in a knitted case,
a blanket, and a wall tapestry with tassels. Script-built (`build.py`), no reference sheet: the shapes
follow real hand-knitted pieces and Gran's `rug_red`.

Rebuild: `Blender --background --factory-startup --python-exit-code 1 --python art/world_assets/knit_home/build.py [-- id ...]`
(copies each GLB to `assets/props/`), then import. Review renders: `review.py` -> `review/<id>.png`, `review/sheet.png`.

| id | triangles | size (m) | materials |
|---|---|---|---|
| knit_rug | 4,128 | 2.55 x 1.51 x 0.035 | knit, trim (fringe) |
| knit_rug_round | 2,350 | 1.73 across | knit, trim (edge cord) |
| knit_cushion | 3,140 | 0.48 x 0.48 x 0.15 | knit, trim (piping), wood (three buttons) |
| knit_blanket | 3,978 | 0.61 x 0.56 x 0.08, folded in thirds | knit, trim (fringe) |
| knit_tapestry | 3,036 | 0.99 x 1.40, 0.08 deep | knit, trim (9 tassels, cord), wood (dowel, finials, peg) |

One mesh `model` each. The `<id>_knit` surface carries stitch UVs: one texel of the game's colour map is
one stitch (`GRIDS` in build.py must match `grid` in data/knit_home.json); `shaders/knit_home.gdshader`
draws the design and the knit tiles over it at run time, so nothing is baked and one model serves every
look. The round rug's stitches are worked out in the shader from planar UVs (rounds). `_trim` is tinted
with the piece's second colour in the game. Not light-baked (thin cloth on the floor; the runtime
material would drop the bake anyway).

## Realism pass (2026-12-10)

Checked in Cycles (`review/sheet.png`) and in the game (`--only=knithome`, 99_knithome_*.png).

- **Rug**: a real knitted rug is thin with slightly rolled edges and a knotted fringe on the two short
  ends only: kept so (fringe on the ends, none on the sides). Thickness 3.5 cm is thick for knitting but
  reads as a chunky floor rug from the game's camera; thinner z-fought with the planks.
- **Round rug**: worked in rounds from the middle like a real one, so the stitches run in rings and the
  motifs are wedges and rings, never a square picture pasted on a disc. Edge is a plain cord, no fringe
  (a round knitted rug has none).
- **Cushion**: an inner pad swelling the case, corners pinched, piping at the seam, three wooden
  buttons on the closing flap as a real knitted case has. Buttons sit on the flap's line, not floating.
- **Blanket**: shown folded in thirds, as a throw is kept, with the fringe hanging from both free ends
  of the fold. First build put its underside 2 mm under the floor: raised. A draped throw over a sofa
  arm would need a per-host cloth sim, which is not built.
- **Tapestry**: hangs from a sleeve over a dowel with turned finials, a cord up to one wall peg, nine
  tassels tied along the bottom edge. The sleeve wraps the dowel (first build's sleeve lines were
  duplicated and cut through it: fixed). The peg stands 8 cm off the wall plane so the cloth clears a
  boarded wall.
- Verdict: each has only parts a real one has, joined as a real one is. Known shortfalls: the cloth has no sag or wrinkles of its own (flat slabs with rounded edges), and
  the tassels are simple gathered cones. Plainer than a photo, in line with the game's other props.
