# Tripo house pieces (2026-11-30)

Alex sent a zip of one Tripo export (`base.obj`, 450k faces, with diffuse, normal, roughness and metallic
maps): the second cozy-furnishings sheet (`../cozy_decor/ref/lineup_2.jpg`) as fifteen textured pieces
standing in a 5 x 3 grid. He asked: "add these new items as purchases in the shop for decorating the
house". They are new catalogue pieces beside the script-built cozy set (which keeps its recolouring), at
Builder's Delight (`"shop": "indoors"`). Names and prices are drafts.

`build.py` cuts the export by where each loose part's middle lies (`GRID`, `ROW_Z`, `COL_X`), then thins each
piece to 10k triangles (rugs 5k) and bakes Tripo's colour and normal maps at 1024 px. Review:
`review/lineup.png`.

| id | name | size (m) | notes |
|---|---|---|---|
| rug_scallop_blue | Blue Cloud Rug | 1.60 x 1.48 x 0.03 | laid flat, squashed |
| rug_checker_fringe | Tasselled Checker Rug | 1.75 x 1.48 x 0.04 | laid flat, squashed |
| rug_rainbow | Rainbow Half-moon Rug | 1.50 x 0.85 x 0.03 | Tripo stood it on edge: laid flat |
| pampas_urn | Pampas in a Clay Urn | 1.5 high | plumes spread 1.2 m |
| cactus_pots | Potted Cacti | 0.6 high | |
| fig_planter | Fig Tree in a Planter | 1.65 high | |
| plant_ladder | Plant Ladder | 1.05 high | wooden |
| clock_sage | Sage Wall Clock | 0.42 high | wall piece, origin at the bottom of its back |
| shelf_scallop | Scalloped Plant Shelf | 0.75 wide | wall piece, wooden |
| print_rainbow | Framed Rainbow Print | 0.62 high | wall piece, wooden frame |
| mirror_easel | Easel Mirror | 1.5 high | stood up to a 12 degree lean |
| basket_throw | Baskets and Throw | 0.6 high | |
| candelabra_iron | Iron Candelabra | 1.15 high | candles are modelled, not lit |
| toadstool_table | Toadstool Stool | 0.6 high | |
| tulip_table_oak | Oak-top Tulip Table | 0.58 high | |

## Realism pass

- **Rugs:** Tripo made all three as puffy slabs 17 to 45 cm thick, two of them propped at a slant and one on
  its edge. A real rug lies flat and is a few centimetres thick, so each is turned with its face up and
  squashed to 3 to 4 cm (`RUG_THICK`). The tassels on the checker rug now lie on the floor.
- **Mirror:** Tripo laid it back about 50 degrees on its legs, so it would have taken 1.5 m of floor. A floor
  mirror on an easel stand leans about 10 to 15 degrees, so it now stands at 12 degrees (`LEAN`). It's 1.5 m
  tall, not 1.7: Tripo drew the frame wide, and at 1.7 m it was 1.3 m across.
- **Candelabra:** its candles are part of the model and are left unlit. Using the game's `"candles"` flames
  would have put a second candle on top of each one.
- **Fig and pampas:** their leaves and plumes spread wider than the pot, as a real fig's or pampas grass's
  would. Their footprint (`size`) is the pot plus a margin, so they can stand near a wall.
- The rest (the clock, shelf, print, baskets, toadstool and tulip table) were checked against the sheet
  and against the real objects, and nothing was changed.
