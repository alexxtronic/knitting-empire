# Stairs (2026-12-06)

Alex: "the stairs look bad right now, use our chatgpt + kiln workflow to generate wood plank boards in our style then use them to compose the new stairs and railings; note the floating railing at the top."

## Pipeline
1. ChatGPT painting of honey-oak planks (`ref/planks_chatgpt.png`, 1254 px) and of the finished staircase (`ref/stairs_chatgpt.png`).
2. `build.py` (numpy + pillow): rolls the plank painting half a tile, paints out the nail heads with the wood beside them, cross-fades the wrap edges, writes `assets/textures/stairs/stair_planks.png` (1024 px) and `stair_planks_n.png` (a normal map from its luminance). One tile is six boards: 1.2 m along the grain, 0.9 m across (15 cm boards).
3. `scripts/stair_parts.gd` composes a flight in code (boxes and extruded profiles with UVs in metres, so every board's grain runs along its length) instead of one GLB per piece: a flight is five meshes (Treads, Stringers, Balusters, Rails, Newels), about 1,170 triangles, one shared material. A GLB per piece would have meant 100+ nodes or MultiMeshes with per-piece scaling for a sloped rail; the code route keeps the rail's slope and the steps' count free.

## Parts (copied from the reference)
- Tread and riser: one extruded L per step, 3.5 cm tread with a rounded (three-facet) nosing overhanging the riser by 2.5 cm, 2 cm riser; the tread's back runs under the next riser.
- Stringers: a 4 cm board each side, top edge on the line of the nosings, 30 cm deep below it, standing on the floor and ending flush with the upper floor.
- Newels: 9 cm square posts with a collar and a small top block; one at the foot (in front of the first nosing) and one at the top (on the last tread, at the stairwell edge).
- Balusters: 3.5 cm square, one per step, standing on the tread, running up into the underside of the rail.
- Handrail: 7 x 6 cm, from the foot newel to the top newel along the slope, grain along its length.
- Guard (on the floor above, `build_guard`): a horizontal rail with balusters either side of the stairwell and across its far end when there is floor behind it, on newel posts standing on the slab next to the hole.

## Realism pass
- Joined: treads rest on the stringers (overlap 5 mm); balusters stand on the treads and enter the rail; the rail ends enter both newels; the foot newel stands on the floor; the top newel stands on the top tread, flush with the upper floor. The floating block the old flight had at the top is gone. `--only=floors` checks that every part's box touches another's, that nothing stands over FLOOR_H + 1.1 m, and that each rail meets both newels.
- Proportions: rail 0.84 m over the nosing line (about 0.87 m to its top), 16 steps of 17.5 cm rise and 18.75 cm run (a steep flight, because the footprint is fixed by the walking logic), balusters 9 to 13 cm apart (under the 10 cm child rule only just).
- Cut: the reference's nails and its stringer bolts (no hardware in the model); the stringer is one flat board, not a notched one.
- Not done: a soffit under the flight (it is open underneath), a turned landing, curved rail ends.
