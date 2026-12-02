# Tree stump: asset brief (Phase 0)

```text
ASSET      PR_TreeStump (delivered as assets/props/tree_stump.glb, node, mesh and material "tree_stump")
CATEGORY   prop, static, one piece (no moving parts, no rig, no animation)
VIEWS      ref/stump.png, 1536 x 1024: ONE perspective picture, three-quarter concept, not an orthographic
           sheet. Camera fitted, not read: azimuth 0 (that side is the front), elevation 18.6 degrees
           (the task said "about 25"; the top's ellipse is 737 x 245 px, asin(245/737) = 19.4, and the
           silhouette fit settles on 18.6), lens 85 mm (50, 70, 85, 110 and 150 tried). The stump fills
           76 percent of the image height (rows 125 to 900) and 77 percent of its width (178 to 1353).
           No ground line is drawn; the ground is where the root toes end, row 900 at the front.
           ref/stump_matte.png is the same picture cut out (saturation over 0.25, holes filled), so the soft
           ground shadow is not measured as stump.
SCALE      From the task, not the picture (nothing in it gives a size): cut top with its bark rim about
           0.62 m across, about 0.42 m tall, roots about 1.15 m across.
           USED: top 0.62 m (R_TOP 0.31), height 0.42 m, and the roots where the picture puts them once
           the top is 0.62: 1.00 m across by 0.93 m front to back. The picture's top-to-root ratio is
           737 : 1176 px = 1 : 1.60; the task's three numbers ask for 1 : 1.85. All three cannot hold with
           the picture's proportions, so the root span is 13 percent under the 1.15 m asked for.
PROPORTIONS (measured in ref, px; the silhouette gate checks them through the fitted camera)
           1. silhouette box 1176 wide x 776 tall, 1.515 : 1
           2. top ellipse 737 wide x 245 tall, 0.332 (the camera's elevation)
           3. top width to root span 737 : 1176 = 0.627
           4. the sides are straight (735 px wide) from the rim down to 0.61 of the height, then flare
           5. root-crest radius over top radius at heights 0.45 / 0.34 / 0.23 / 0.12 / 0.01 H:
              1.05 / 1.10 / 1.18 / 1.37 / 1.53
           6. between the front roots the bark meets the ground 0.37 m out (1.2 x the top's radius)
           7. root toes 0.50 to 0.53 m out, each about 0.17 m wide at the ground
           8. six root tips on the lower contour, at -69, -49, -30, +16, +50, +74 degrees from the front
           9. bark rim about 40 px wide on the front edge (0.035 to 0.045 m), a little proud of the cut
           10. rim cracks seen at -81, -51, -24, -6, +15, +39, +75 degrees (front) and four along the back
           11. growth rings: about 13 across the radius, their centre about 35 px right of the top's centre
           12. knot: oval, about 0.08 x 0.12 m, centre 44 degrees left of front, 0.215 m up
PARTS      One object. In construction order: trunk (straight upper part in bark columns), root
           buttresses (ten lobes that run up the trunk as ribs and end in fat toes), bark rim (a ring
           standing 2 cm proud, notched at each crack), cut face (flat, rings, radial cracks), two knots,
           a skirt that goes 3 cm under the ground. All rigid, nothing separate.
SILHOUETTE 1. a low drum wider than tall  2. the root toes scalloping the ground line
           3. the flat pale top against dark bark  4. the notched rim
MATERIALS  bark: warm orange-brown (#A34D18 mid, #BD632A on ridge tops, #662E0D in creases), matte,
           roughness 0.85, darker between the roots and in the grooves, dry-brush streaks down it.
           cut face: pale orange (#F49945) with darker ring bands (#DB7A2E) and dark cracks (#853D12).
           moss: faint olive (#857015), low in the creases between roots only.
           One material, base colour + tangent-space normal (OpenGL), roughness a constant.
ARTICULATION none
INFERRED   - the whole back: nothing behind the top's far rim is visible. Four roots there (two are
             placed by their flanks, which show at the left and right silhouette; two are free guesses),
             the back bark, and the cracks at -174, -147, -111, 102, 129, 159 degrees
           - the underside: there is none. The mesh is open at the bottom of a 3 cm skirt under the ground
           - the top's exact outline behind its centre line (taken as the front's, with one dent the
             back rim's silhouette asks for)
           - how deep the cracks and bark grooves are (one picture, no side light to measure from)
           - roughness (the picture is a lit painting; matte assumed)
           - the real size (from the task)
TARGET     Godot 4.7, GLB, not Draco. Small-prop budget stretched to the task's 3,000 to 6,000 triangles,
           one mesh, one material, 1024 px base colour and normal. Front +Z in Godot (-Y in Blender),
           origin at the centre of the trunk on the ground. Game camera: three-quarter overhead, about
           50 degrees elevation, 50 mm; the stump about 90 px tall on screen.
```
