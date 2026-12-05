extends RefCounted
const BuildingSkin = preload("res://scripts/building_skin.gd")
## Furniture catalog plus the tiny primitive-mesh helpers every model is built from.
## Placeholder art: swap any builder for an imported Tripo/Blender .glb later.
## Every model faces +Z and sits centered on its footprint at floor level.

const Data = preload("res://scripts/data.gd")
const Lighting = preload("res://scripts/lighting.gd")

## Lamps, lanterns and the hearth cast shadows unless the graphics setting is Low (main.gd).
static var lamp_shadows := true

const WOOD := Color(0.47, 0.30, 0.18)
const WOOD_DARK := Color(0.30, 0.19, 0.11)
const WOOD_LIGHT := Color(0.72, 0.54, 0.34)
const PLAID := Color(0.63, 0.17, 0.15)
const PLAID_DARK := Color(0.36, 0.09, 0.09)
const CREAM := Color(0.93, 0.87, 0.74)
const STONE := Color(0.57, 0.55, 0.51)
const STONE_DARK := Color(0.42, 0.40, 0.37)
const LEAF := Color(0.33, 0.52, 0.25)
const TERRACOTTA := Color(0.72, 0.40, 0.26)
const BRASS := Color(0.85, 0.66, 0.30)
const FIRE := Color(1.0, 0.48, 0.10)

## The Build-mode catalog comes from res://data/furniture.json; the meshes are built below.
static var ITEMS: Dictionary = Data.furniture()
static var INDOOR: Array = Data.furniture_ids("indoors")
static var OUTDOOR: Array = Data.furniture_ids("yard")
## The Build catalog's tabs (Builder's Delight's catalogue), by each piece's "cat" in furniture.json.
## The last two are filled at launch by build_plus.gd from the world editor's Place list (Alex,
## 2026-11-24: build mode can buy everything god mode can place that makes sense to buy): its scenery
## and the shops' own fittings; its fence parts join Farm.
const CATS := ["Living", "Kitchen", "Bed & Study", "Crafts", "Garden", "Farm", "Garden & Nature", "Shop & Town"]
## The town pieces' tab (a draft name): build_plus.gd puts the town's buildings, signs, stalls and post
## box here (TOWN), and lists them in INDOOR/OUTDOOR only once she has a large plot in Act 2 or later.
const TOWN_CAT := "Town"
static var TOWN: Array = []
## The Buildings tab (Alex, 2026-12-01: "Add 'buildings' option to the build screen where she can
## purchase a whole new starter house ... or one of the town buildings including a new farm"):
## buildings.gd fills it at launch with the starter house and farm kits, the barn, and every town
## building and company. Always shown; a card she can't use yet is greyed with the reason.
const BUILD_CAT := "Buildings"
static var BUILDINGS: Array = []


## The tab a piece is in: its "cat", or Living for an indoor piece and Garden for the yard.
static func cat_of(id: String) -> String:
	var info: Dictionary = ITEMS.get(id, {})
	var c := str(info.get("cat", ""))
	if c in CATS or c == TOWN_CAT or c == BUILD_CAT:
		return c
	return "Living" if str(info.get("shop", "")) == "indoors" else "Garden"


## The catalog's pieces in one tab, in file order.
static func in_cat(cat: String) -> Array:
	return (INDOOR + OUTDOOR).filter(func(id): return cat_of(id) == cat)


## The wood a super-rare piece takes on top of its coins ("wood_also"; 0: coins only). New pieces and
## buildings are bought with coins only (Alex, 2026-12-05); a few premium ones need wood as well.
static func wood_also(id: String) -> int:
	return int(ITEMS.get(id, {}).get("wood_also", 0))


## How many of this piece she was given (a job's drop) and can place for nothing.
static func given(id: String) -> int:
	return int((Game.flag("given", {}) as Dictionary).get(id, 0))


## Its price as the catalog shows it: "120c", "950c + 40 wood" (or "Yours: 2 given").
static func price_text(id: String) -> String:
	if given(id) > 0:
		return "Yours: %d given" % given(id)
	var w := wood_also(id)
	var c := int(ITEMS.get(id, {}).get("price", 0))
	return "%dc + %d wood" % [c, w] if w > 0 else "%dc" % c


## Whether she can pay for it: the coins, and the wood too for a piece that takes both.
static func affordable(id: String, coins: int, wood: int) -> bool:
	if given(id) > 0:
		return true
	return coins >= int(ITEMS.get(id, {}).get("price", 0)) and wood >= wood_also(id)


## Why she can't pay yet ("" when she can): which of the coins and the wood is short.
static func short_why(id: String, coins: int, wood: int) -> String:
	if affordable(id, coins, wood):
		return ""
	var c := int(ITEMS.get(id, {}).get("price", 0))
	var w := wood_also(id)
	if coins < c and w > 0 and wood < w:
		return "Need %dc more and %d wood more" % [c - coins, w - wood]
	if coins < c:
		return "Need %dc more" % (c - coins)
	return "Need %d wood more" % (w - wood)


## Ids that have a builder in build(). A furniture.json entry without one shows a magenta box.
const BUILDERS := ["rocking_chair", "armchair", "sofa", "bed", "kitchen", "coffee_table", "dining_table",
	"bookshelf", "wardrobe", "fireplace", "spinning_wheel", "lamp", "yarn_basket", "rug_red", "rug_round",
	"plant", "flower_pot", "sunflowers", "fence", "bench", "scarecrow", "lantern", "hay_bale", "computer",
	"partition_wall", "partition_door", "seed_tin"]

static var _mats := {}


# --- primitive helpers ---------------------------------------------------------

## Knit stitches (the "V" overlay) are switched off for now: every surface is plain felt. Set this
## to true to bring back the stitches on the colours in KNIT and the palette entries with a "knit" width.
const KNIT_STITCHES := false

## Woolcore (shaders/woolcore.gdshader): solid surfaces are felt, and the colours below are knitted,
## with this stitch width in metres. Glass, water and glowing things stay plain.
static var woolcore := true
const WOOL_SHADER := preload("res://shaders/woolcore.gdshader")
const KNIT := [
	[Color(0.43, 0.58, 0.28), 0.24], # grass (world.gd GRASS)
	[Color(0.92, 0.86, 0.74), 0.15], # house plaster (main.gd PLASTER)
	[PLAID, 0.07], [PLAID_DARK, 0.07], [CREAM, 0.08],
	[Color(0.45, 0.12, 0.11), 0.08], [Color(0.88, 0.80, 0.62), 0.08], [Color(0.62, 0.17, 0.14), 0.08], # red rug
	[Color(0.35, 0.42, 0.55), 0.08], [Color(0.62, 0.35, 0.25), 0.08], # round rug
]


static func mat(c: Color, rough: float = 0.85, glow: float = 0.0) -> Material:
	var key := "%s_%s_%s" % [c.to_html(true), rough, glow]
	if _mats.has(key):
		return _mats[key]
	if woolcore and glow <= 0.0 and rough >= 0.3 and c.a >= 0.99:
		var stitch := 0.0
		for k in KNIT:
			if (k[0] as Color).is_equal_approx(c):
				stitch = k[1]
		var sm := ShaderMaterial.new()
		sm.shader = WOOL_SHADER
		sm.set_shader_parameter("albedo", c)
		sm.set_shader_parameter("roughness", clampf(rough + 0.1, 0.0, 1.0))
		sm.set_shader_parameter("pattern", 1 if KNIT_STITCHES and stitch > 0.0 else 0)
		sm.set_shader_parameter("stitch", maxf(stitch, 0.05))
		sm.set_shader_parameter("contrast", 0.86 if stitch > 0.2 else 0.72) # big ground stitches stay gentle
		_mats[key] = sm
		return sm
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m


static func _add(p: Node3D, mesh: Mesh, pos: Vector3, c: Color, rot: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(c)
	mi.position = pos
	mi.rotation_degrees = rot
	p.add_child(mi)
	return mi


## Everything is built from boxes and cylinders, and a detail often ends exactly flush with what
## it sits on or in: water in the fountain basin, the doormat on the house slab, a cap beam on a
## wall, soil in a pot. Two surfaces in the same plane flicker in stripes as the camera moves
## (z-fighting: the GPU can't tell which is in front). So every shape grows by a hair on all sides,
## more the smaller it is: wherever two meet flush, the smaller one, the detail, is drawn on top.
## About 1.5 mm per factor of ten in volume, never more than 15% of the shape's size on that axis
## (a leaf or a sheep's eye keeps its proportions).
static func proud(volume: float) -> float:
	return clampf(0.003 - 0.0015 * log(maxf(volume, 1e-9)) / log(10.0), 0.0005, 0.012)


static func box(p: Node3D, size: Vector3, pos: Vector3, c: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := BoxMesh.new()
	var pad := proud(size.x * size.y * size.z)
	m.size = size + 2.0 * Vector3(minf(pad, size.x * 0.15), minf(pad, size.y * 0.15), minf(pad, size.z * 0.15))
	return _add(p, m, pos, c, rot)


static func cyl(p: Node3D, top_r: float, bot_r: float, h: float, pos: Vector3, c: Color, rot := Vector3.ZERO, segs := 16) -> MeshInstance3D:
	var m := CylinderMesh.new()
	var r := maxf(top_r, bot_r)
	var pad := proud(PI * r * r * h)
	var rpad := minf(pad, r * 0.3)
	m.top_radius = top_r + rpad if top_r > 0.0 else 0.0
	m.bottom_radius = bot_r + rpad if bot_r > 0.0 else 0.0
	m.height = h + 2.0 * minf(pad, h * 0.15)
	m.radial_segments = segs
	m.rings = 1
	return _add(p, m, pos, c, rot)


static func ball(p: Node3D, r: float, pos: Vector3, c: Color, scl := Vector3.ONE) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 16
	m.rings = 8
	var mi := _add(p, m, pos, c, Vector3.ZERO)
	mi.scale = scl
	return mi


static func ring(p: Node3D, inner: float, outer: float, pos: Vector3, c: Color, rot := Vector3.ZERO) -> MeshInstance3D:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = 24
	m.ring_segments = 8
	return _add(p, m, pos, c, rot)


static func glow(mi: MeshInstance3D, c: Color, strength: float) -> MeshInstance3D:
	mi.material_override = mat(c, 0.6, strength)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF # a flame or bulb never blocks its own light
	return mi


static func omni(p: Node3D, pos: Vector3, c: Color, rng: float, day_e: float, night_e: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = c
	l.omni_range = rng
	l.light_energy = day_e
	# real shadows from the fire and lamps (furniture, people), cheap two-sided maps that fade
	# out with distance so a whole street of lamps doesn't cost much
	l.shadow_enabled = lamp_shadows
	l.add_to_group("lamp_shadow", true) # light_budget.gd: only the nearest few keep their shadows (persistent: the world editor's copies too)
	l.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	l.shadow_blur = 1.5
	l.light_size = 0.12
	# far-off lamps (the whole town from the farm) drop their shadows first, then their light
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_shadow = 40.0
	l.distance_fade_length = 10.0
	l.set_meta("day_energy", day_e)
	l.set_meta("night_energy", night_e)
	p.add_child(l)
	return l


## Candles and the café's pendant lamps light a room without mirroring themselves in every pane
## and polished top (Alex, 2026-11-17: "too much glare and blurred light" on the café's glass,
## counters and jars): a faint highlight, from a point rather than a 12 cm ball, which glow had
## smeared into big soft discs.
const GLINT := 0.12
static func soft_glint(l: Light3D) -> void:
	l.light_specular = GLINT
	l.light_size = 0.0


# --- imported models (tools/import_asset.py) ----------------------------------------

## The Woolcore palette (data/palette.json): id -> [colour, knit stitch width or 0 for felt].
static var _palette := {}


static func palette() -> Dictionary:
	if _palette.is_empty():
		for e in Data.load_json("palette").get("colors", []):
			_palette[str(e["id"])] = [Color.html(str(e["hex"])), float(e.get("knit", 0.0))]
	return _palette


## The Woolcore material for a palette colour: knitted if the palette says so, otherwise felt.
## baked: a prop's Cycles light bake (its ambient occlusion on UV2), which then gets its own copy.
static func wool(pid: String, baked: Texture2D = null) -> Material:
	var p: Array = palette().get(pid, [Color.MAGENTA, 0.0])
	var key := "wool_" + pid
	if baked:
		var plain := wool(pid)
		key += "@" + baked.resource_path
		if not _mats.has(key):
			if plain is ShaderMaterial:
				var own := (plain as ShaderMaterial).duplicate() as ShaderMaterial
				own.set_shader_parameter("baked_ao", baked)
				_mats[key] = own
			else:
				var own3 := (plain as BaseMaterial3D).duplicate() as BaseMaterial3D
				own3.ao_enabled = true
				own3.ao_texture = baked
				own3.ao_on_uv2 = true
				_mats[key] = own3
		return _mats[key]
	if _mats.has(key):
		return _mats[key]
	var c: Color = p[0]
	var stitch: float = p[1]
	if not woolcore:
		return mat(c)
	var sm := ShaderMaterial.new()
	sm.shader = WOOL_SHADER
	sm.set_shader_parameter("albedo", c)
	sm.set_shader_parameter("roughness", 0.95)
	sm.set_shader_parameter("pattern", 1 if KNIT_STITCHES and stitch > 0.0 else 0)
	sm.set_shader_parameter("stitch", maxf(stitch, 0.05))
	sm.set_shader_parameter("contrast", 0.86 if stitch > 0.2 else 0.72)
	_mats[key] = sm
	return sm


## Adds an imported model under r and gives every wool_<palette id> surface its Woolcore material.
## Models are made to size by the import tool: centred on their footprint, base on the floor, facing +Z.
static func model(path: String, r: Node3D) -> Node3D:
	if not ResourceLoader.exists(path):
		push_warning("model %s is missing" % path)
		return null
	var packed := load(path) as PackedScene
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(i)
			var mname := sm.resource_name if sm else ""
			var baked := Lighting.bake_of(m.mesh, i)
			if baked != null and mname.begins_with("wool_") and Lighting.bake_swapped(m.mesh, i):
				baked = null # the wool shader reads the bake on UV2, and the import put this one's on UV
			if mname.begins_with("wool_"):
				m.set_surface_override_material(i, wool(mname.substr(5), baked))
			elif mname.begins_with("glass_") or mname == "cafe_glow": # a walk-in shop's window panes (the café's had been lamplight before it had a room behind them)
				m.set_surface_override_material(i, window_glass())
			elif mname == "Quilt_patchwork":
				m.set_surface_override_material(i, tartan()) # the bed's cover: the sofa throw's wool
	if path.get_file().begins_with("building_") or path.get_file() == "barn.glb":
		BuildingSkin.dress(inst) # the house's hand-made textures on the town's buildings and the barn
	r.add_child(inst)
	return inst


## The red tartan wool of the sofa's throw (art/world_assets/house_furniture/build.py, plaid()),
## used for the bed's cover too, made and turned down, and over Nora when she lies in it.
const TARTAN_TEX := "res://assets/props/sofa_sofa_plaid.png"
const TARTAN_NORMAL := "res://assets/props/sofa_sofa_plaid_n.png"
const TARTAN_REPEAT := Vector2(2.6, 3.4) # the bed's cover is about 1.45 by 1.9 m; a check is ~0.28 m
static var _tartan: StandardMaterial3D


static func tartan() -> StandardMaterial3D:
	if _tartan == null:
		_tartan = StandardMaterial3D.new()
		_tartan.albedo_texture = load(TARTAN_TEX)
		_tartan.normal_enabled = true
		_tartan.normal_texture = load(TARTAN_NORMAL)
		_tartan.normal_scale = 0.8
		_tartan.roughness = 1.0
		_tartan.uv1_scale = Vector3(TARTAN_REPEAT.x, TARTAN_REPEAT.y, 1.0)
		_tartan.rim_enabled = true
		_tartan.rim = 0.4
		_tartan.rim_tint = 0.7
	return _tartan


# --- model builders --------------------------------------------------------------

## Benches out in the world: about one in five is the short single seat (bench_short), the rest
## the long bench. The pick depends only on where the bench stands, so the map is the same every
## time (the 9 below is the seed: with it, one of today's six benches is short, in the plaza).
## Both models come from art/world_assets/bench_park/build.py.
const BENCH_SHORT_SHARE := 0.2
const BENCH_IDS := ["bench", "bench_short"]

static func world_bench(x: float, z: float) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(roundi(x * 10.0), roundi(z * 10.0), 9))
	return "bench_short" if rng.randf() < BENCH_SHORT_SHARE else "bench"


static func has_builder(id: String) -> bool:
	return id in BUILDERS or ITEMS.get(id, {}).has("kit") or ResourceLoader.exists(str(ITEMS.get(id, {}).get("model", "")))


const THIN_RUG := 0.05 # a flat piece under this thick is lifted clear of the floor boards
const RUG_LIFT := 0.025


static func build(id: String, r: Node3D) -> void:
	if ITEMS.get(id, {}).has("kit"): # a starter house or a farm, shown as it will stand (buildings.gd)
		_kit(r, ITEMS[id])
		return
	var path := str(ITEMS.get(id, {}).get("model", ""))
	var inst := model(path, r) if path != "" else null
	if inst != null:
		if ITEMS.get(id, {}).has("scale"): # a "(small)" option of the world editor's (build_plus.gd)
			inst.scale *= float(ITEMS[id]["scale"])
		if ITEMS.get(id, {}).get("measure", false) == true:
			_measure(id, inst)
		if ITEMS.get(id, {}).get("shell", false) == true: # a town building bought in Build & Buy: its outside only
			for n in inst.find_children("*_low", "", true, false):
				(n as Node3D).visible = false
		if not (ITEMS.get(id, {}).get("skin", {}) as Dictionary).is_empty(): # a company of hers: the town's model in other colours (town_growth.gd)
			BuildingSkin.reskin(inst, ITEMS[id]["skin"])
		if ITEMS.get(id, {}).has("hang"): # a painting: hung on the wall at this height, wherever it's placed
			inst.position.y += float(ITEMS[id]["hang"])
		elif ITEMS.get(id, {}).get("flat", false) == true and float(ITEMS[id].get("height", 1.0)) < THIN_RUG:
			inst.position.y += RUG_LIFT # a rug thinner than the house's plank floor (its top is at 0.02 m) lay under it and was invisible
		if id == "lantern": # the lamp post model is just the iron and glass; the candle is added here
			_lantern_candle(r, inst)
		elif id == "bakery_stall": # its lantern hangs off the right front post (art/world_assets/bakery_stall)
			var l := omni(r, Vector3(1.1, 1.52, 0.38), Color(1.0, 0.7, 0.38), 4.5, 0.1, 1.4)
			l.shadow_enabled = false # it sits inside the lantern's glass
			l.set_meta("no_shadow", true)
			l.set_meta("candle", true)
		elif id == "fireplace": # the model has the hearth, grate and logs; the flames and firelight are live
			_fireplace_fire(r, Vector3(0, 0.5, 0.0))
		elif id == "lamp": # the model's shade glows; this is the light it throws
			omni(r, Vector3(0, 1.3, 0), Color(1.0, 0.78, 0.5), 5.0, 0.3, 1.6)
		elif id == "floor_lamp_gold": # Marcus's floor lamps: the linen shade glows, the bulb sits under it
			omni(r, Vector3(0, 1.36, 0), Color(1.0, 0.8, 0.56), 5.0, 0.3, 1.6)
		elif id == "candle":
			_candle_flame(r, Vector3.ZERO, inst)
		elif id == "pendant_lamp": # the café's dome lamps (art/world_assets/cafe_props): the bulb hangs at 2.4 m
			var pl := omni(r, Vector3(0, PENDANT_BULB - 0.08, 0), Color(1.0, 0.74, 0.44), 4.8, 0.25, 1.3)
			pl.shadow_enabled = false
			pl.set_meta("no_shadow", true) # main.gd's graphics setting leaves it off
			soft_glint(pl)
		for at in ITEMS.get(id, {}).get("candles", []):
			lit_candle(r, Data.vec3(at))
		if ITEMS.get(id, {}).has("light"): # a lamp from the data (art/world_assets/cozy_decor): its bulb's light, no shadow
			var ll := omni(r, Data.vec3(ITEMS[id]["light"]), Color(1.0, 0.78, 0.52), 4.0, 0.25, 1.3)
			ll.shadow_enabled = false
			ll.set_meta("no_shadow", true)
		return
	match id:
		"rocking_chair": _rocking_chair(r)
		"armchair": _armchair(r)
		"sofa": _sofa(r)
		"bed": _bed(r)
		"kitchen": _kitchen(r)
		"coffee_table": _coffee_table(r)
		"dining_table": _dining_table(r)
		"bookshelf": _bookshelf(r)
		"wardrobe": _wardrobe(r)
		"fireplace": _fireplace(r)
		"spinning_wheel": _spinning_wheel(r)
		"lamp": _lamp(r)
		"yarn_basket": _yarn_basket(r)
		"rug_red": _rug_red(r)
		"rug_round": _rug_round(r)
		"plant": _plant(r)
		"flower_pot": _flower_pot(r)
		"seed_tin": _seed_tin(r)
		"sunflowers": _sunflowers(r)
		"fence": _fence(r)
		"bench": _bench(r)
		"scarecrow": _scarecrow(r)
		"lantern": _lantern(r)
		"hay_bale": _hay_bale(r)
		"computer": _computer(r)
		"partition_wall": _partition(r, false)
		"partition_door": _partition(r, true)
		_: box(r, Vector3(0.8, 0.8, 0.8), Vector3(0, 0.4, 0), Color.MAGENTA)


## What a kit looks like in her hands and on its card (buildings.gd): the starter house as plain walls
## with its door gap and a roof, the farm as the barn with its pen in front. Only a preview: placed,
## the house is real walls (house_builder.gd) and the pen real fence (homestead.gd).
static func _kit(r: Node3D, info: Dictionary) -> void:
	var sz: Vector2 = info["size"]
	var wood := Color(0.62, 0.45, 0.3)
	if str(info["kit"]) == "house":
		var plaster := Color(0.93, 0.89, 0.8)
		var h := 2.6
		box(r, Vector3(sz.x, h, 0.2), Vector3(0, h * 0.5, -sz.y * 0.5), plaster)
		box(r, Vector3(0.2, h, sz.y), Vector3(-sz.x * 0.5, h * 0.5, 0), plaster)
		box(r, Vector3(0.2, h, sz.y), Vector3(sz.x * 0.5, h * 0.5, 0), plaster)
		var side := (sz.x - 1.2) * 0.5 # the door is in the middle of the front
		box(r, Vector3(side, h, 0.2), Vector3(-sz.x * 0.5 + side * 0.5, h * 0.5, sz.y * 0.5), plaster)
		box(r, Vector3(side, h, 0.2), Vector3(sz.x * 0.5 - side * 0.5, h * 0.5, sz.y * 0.5), plaster)
		box(r, Vector3(1.2, 0.5, 0.2), Vector3(0, h - 0.25, sz.y * 0.5), plaster)
		box(r, Vector3(sz.x + 0.3, 0.1, sz.y + 0.3), Vector3(0, -0.04, 0), STONE)
		for s in [-1.0, 1.0]: # a gable roof, ridge along the long side
			box(r, Vector3(sz.x + 0.5, 0.14, sz.y * 0.62), Vector3(0, h + 0.55, s * sz.y * 0.26), Color(0.62, 0.3, 0.22), Vector3(s * 0.52, 0, 0))
		return
	var barn := str(info.get("barn_model", ""))
	var at: Vector2 = info.get("barn_at", Vector2.ZERO)
	var inst := model(barn, r) if barn != "" else null
	if inst != null:
		inst.position = Vector3(at.x, 0, at.y)
		for n in inst.find_children("*_low", "", true, false):
			(n as Node3D).visible = false
	var pen: Rect2 = info.get("pen", Rect2())
	for i in int(pen.size.x):
		for z in [pen.position.y, pen.end.y]:
			box(r, Vector3(0.9, 0.08, 0.06), Vector3(pen.position.x + i + 0.5, 0.7, z), wood)
			box(r, Vector3(0.9, 0.08, 0.06), Vector3(pen.position.x + i + 0.5, 0.35, z), wood)
	for i in int(pen.size.y):
		for x in [pen.position.x, pen.end.x]:
			box(r, Vector3(0.06, 0.08, 0.9), Vector3(x, 0.7, pen.position.y + i + 0.5), wood)
			box(r, Vector3(0.06, 0.08, 0.9), Vector3(x, 0.35, pen.position.y + i + 0.5), wood)
	for x in [pen.position.x, pen.end.x]:
		for z in [pen.position.y, pen.end.y]:
			box(r, Vector3(0.12, 1.0, 0.12), Vector3(x, 0.5, z), wood)


## A piece build_plus.gd registered from the world editor's Place list has no size in the data: the
## first time it's built its footprint and height come from the model itself. A tree stands on its
## trunk ("trunk"), not under its crown.
static func _measure(id: String, inst: Node3D) -> void:
	var box := AABB()
	var first := true
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var t := Transform3D.IDENTITY
		var n: Node = mi
		while n != null and n != inst.get_parent():
			t = (n as Node3D).transform * t
			n = n.get_parent()
		var b: AABB = t * (mi as MeshInstance3D).get_aabb()
		box = b if first else box.merge(b)
		first = false
	var info: Dictionary = ITEMS[id]
	info.erase("measure")
	if first:
		return
	info["height"] = maxf(0.12, box.end.y)
	if info.get("trunk", false) == true:
		info["size"] = Vector2(0.9, 0.9)
	else:
		info["size"] = Vector2(maxf(0.3, snappedf(box.size.x, 0.1)), maxf(0.3, snappedf(box.size.z, 0.1)))


## A stand-in for the computer (scripts/online_store.gd) until its Tripo model lands as
## assets/props/computer.glb: a desk, a monitor whose glass is the node "screen" (facing +Z, the front,
## like every model), a keyboard and a tower. The store reads the view from "screen", so the real model
## only needs a part of that name.
## A partition to divide a room (town_growth.gd: remodelling a company of hers, or any room): a
## plastered stud wall 2 m long with a skirting board each side, or a doorway 1.2 m wide in an oak
## frame. A STAND-IN built from plain shapes (docs/DIRECTION.md "Models still needed").
static func _partition(r: Node3D, doorway: bool) -> void:
	var plaster := Color(0.93, 0.9, 0.82)
	var oak := Color(0.5, 0.36, 0.22)
	if doorway:
		for sx in [-1.0, 1.0]:
			box(r, Vector3(0.1, 2.1, 0.16), Vector3(sx * 0.55, 1.05, 0), oak)
		box(r, Vector3(1.2, 0.1, 0.16), Vector3(0, 2.15, 0), oak)
		box(r, Vector3(1.2, 0.4, 0.12), Vector3(0, 2.4, 0), plaster)
		return
	box(r, Vector3(2.0, 2.6, 0.12), Vector3(0, 1.3, 0), plaster)
	for sz in [-1.0, 1.0]:
		box(r, Vector3(2.0, 0.12, 0.02), Vector3(0, 0.06, sz * 0.07), oak)
	box(r, Vector3(2.0, 0.04, 0.14), Vector3(0, 2.62, 0), oak)


static func _computer(r: Node3D) -> void:
	for x in [-0.55, 0.55]:
		for z in [-0.25, 0.25]:
			box(r, Vector3(0.05, 0.72, 0.05), Vector3(x, 0.36, z), WOOD_DARK)
	box(r, Vector3(1.24, 0.05, 0.62), Vector3(0, 0.745, 0), WOOD)
	var shell := Color(0.86, 0.84, 0.78)
	box(r, Vector3(0.24, 0.02, 0.18), Vector3(0, 0.78, -0.12), shell)
	box(r, Vector3(0.06, 0.16, 0.05), Vector3(0, 0.87, -0.14), shell)
	box(r, Vector3(0.62, 0.42, 0.06), Vector3(0, 1.15, -0.13), shell)
	var scr := box(r, Vector3(0.56, 0.35, 0.01), Vector3(0, 1.155, -0.098), Color(0.35, 0.55, 0.62))
	scr.name = "screen"
	glow(scr, Color(0.55, 0.78, 0.86), 0.9)
	box(r, Vector3(0.44, 0.025, 0.15), Vector3(-0.02, 0.785, 0.12), shell)
	box(r, Vector3(0.07, 0.025, 0.1), Vector3(0.3, 0.783, 0.13), shell)
	box(r, Vector3(0.2, 0.44, 0.45), Vector3(0.42, 0.22, -0.02), shell.darkened(0.08))


static func _rocking_chair(r: Node3D) -> void:
	for x in [-0.3, 0.3]:
		box(r, Vector3(0.06, 0.06, 0.95), Vector3(x, 0.05, 0), WOOD_DARK)
		for z in [-0.25, 0.25]:
			box(r, Vector3(0.06, 0.4, 0.06), Vector3(x, 0.26, z), WOOD)
		box(r, Vector3(0.06, 0.05, 0.62), Vector3(x, 0.7, 0.02), WOOD)
		box(r, Vector3(0.05, 0.22, 0.05), Vector3(x, 0.58, 0.26), WOOD)
	box(r, Vector3(0.66, 0.07, 0.62), Vector3(0, 0.47, 0), WOOD)
	box(r, Vector3(0.58, 0.07, 0.54), Vector3(0, 0.53, 0.02), PLAID)
	box(r, Vector3(0.68, 0.08, 0.06), Vector3(0, 1.18, -0.28), WOOD)
	for x in [-0.3, -0.1, 0.1, 0.3]:
		box(r, Vector3(0.05, 0.68, 0.04), Vector3(x, 0.83, -0.29), WOOD)
	box(r, Vector3(0.5, 0.56, 0.03), Vector3(0.02, 0.86, -0.25), PLAID, Vector3(-6, 0, 0))
	for y in [0.72, 0.98]:
		box(r, Vector3(0.51, 0.05, 0.035), Vector3(0.02, y, -0.245), PLAID_DARK, Vector3(-6, 0, 0))


static func _armchair(r: Node3D) -> void:
	var f := Color(0.50, 0.58, 0.42)
	for x in [-0.38, 0.38]:
		for z in [-0.35, 0.35]:
			box(r, Vector3(0.07, 0.1, 0.07), Vector3(x, 0.05, z), WOOD_DARK)
	box(r, Vector3(0.9, 0.36, 0.85), Vector3(0, 0.27, 0), f)
	box(r, Vector3(0.64, 0.12, 0.66), Vector3(0, 0.51, 0.08), f.lightened(0.1))
	box(r, Vector3(0.9, 0.62, 0.2), Vector3(0, 0.75, -0.33), f)
	for x in [-0.38, 0.38]:
		box(r, Vector3(0.14, 0.26, 0.85), Vector3(x, 0.56, 0), f.darkened(0.08))
	box(r, Vector3(0.34, 0.3, 0.08), Vector3(0.1, 0.72, -0.2), PLAID, Vector3(-10, 0, 8))


static func _sofa(r: Node3D) -> void:
	var f := Color(0.86, 0.79, 0.66)
	for x in [-0.88, 0.88]:
		for z in [-0.35, 0.35]:
			box(r, Vector3(0.07, 0.1, 0.07), Vector3(x, 0.05, z), WOOD_DARK)
	box(r, Vector3(1.9, 0.36, 0.85), Vector3(0, 0.27, 0), f)
	for x in [-0.44, 0.44]:
		box(r, Vector3(0.84, 0.12, 0.66), Vector3(x, 0.51, 0.08), f.lightened(0.05))
	box(r, Vector3(1.9, 0.6, 0.2), Vector3(0, 0.75, -0.33), f)
	for x in [-0.87, 0.87]:
		box(r, Vector3(0.16, 0.3, 0.85), Vector3(x, 0.58, 0), f.darkened(0.06))
	box(r, Vector3(0.55, 0.5, 0.03), Vector3(0.55, 0.8, -0.21), PLAID, Vector3(-8, 0, 0))
	box(r, Vector3(0.3, 0.3, 0.1), Vector3(-0.62, 0.7, -0.17), PLAID, Vector3(-15, 0, 10))
	box(r, Vector3(0.3, 0.3, 0.1), Vector3(-0.25, 0.7, -0.18), Color(0.5, 0.58, 0.42), Vector3(-15, 0, -6))


static func _bed(r: Node3D) -> void:
	box(r, Vector3(1.5, 0.28, 2.0), Vector3(0, 0.18, 0), WOOD)
	box(r, Vector3(1.4, 0.16, 1.9), Vector3(0, 0.4, 0), Color(0.95, 0.94, 0.9))
	box(r, Vector3(1.46, 0.08, 1.25), Vector3(0, 0.5, 0.33), PLAID)
	for z in [0.1, 0.5]:
		box(r, Vector3(1.47, 0.085, 0.07), Vector3(0, 0.501, z), PLAID_DARK)
	for x in [-0.4, 0.4]:
		box(r, Vector3(0.07, 0.085, 1.26), Vector3(x, 0.502, 0.33), PLAID_DARK)
	box(r, Vector3(1.46, 0.1, 0.3), Vector3(0, 0.55, 0.8), CREAM)
	for x in [-0.33, 0.33]:
		box(r, Vector3(0.55, 0.12, 0.35), Vector3(x, 0.54, -0.7), Color(0.97, 0.96, 0.93))
	box(r, Vector3(1.5, 1.0, 0.08), Vector3(0, 0.5, -0.98), WOOD_DARK)
	box(r, Vector3(1.5, 0.5, 0.06), Vector3(0, 0.3, 0.98), WOOD_DARK)


static func _kitchen(r: Node3D) -> void:
	var cab := Color(0.40, 0.50, 0.42)
	box(r, Vector3(2.0, 0.84, 0.9), Vector3(0, 0.42, -0.05), cab)
	box(r, Vector3(2.04, 0.06, 0.96), Vector3(0, 0.87, -0.05), WOOD_LIGHT)
	for x in [-0.5, 0.5]:
		box(r, Vector3(0.9, 0.62, 0.02), Vector3(x, 0.42, 0.41), cab.darkened(0.12))
		ball(r, 0.025, Vector3(x + 0.35, 0.6, 0.43), BRASS)
	box(r, Vector3(0.55, 0.03, 0.45), Vector3(-0.45, 0.905, -0.05), Color(0.72, 0.74, 0.76))
	cyl(r, 0.02, 0.02, 0.25, Vector3(-0.45, 1.0, -0.35), Color(0.7, 0.7, 0.72))
	box(r, Vector3(0.04, 0.03, 0.15), Vector3(-0.45, 1.11, -0.29), Color(0.7, 0.7, 0.72))
	for p in [Vector2(0.35, -0.2), Vector2(0.72, -0.2), Vector2(0.35, 0.15), Vector2(0.72, 0.15)]:
		cyl(r, 0.1, 0.1, 0.02, Vector3(p.x, 0.91, p.y), Color(0.12, 0.12, 0.12))
	ball(r, 0.1, Vector3(0.72, 1.0, 0.15), Color(0.75, 0.2, 0.15), Vector3(1, 0.85, 1))
	cyl(r, 0.15, 0.1, 0.08, Vector3(0.0, 0.94, 0.1), WOOD_LIGHT)
	for o in [Vector3(-0.05, 1.0, 0.08), Vector3(0.06, 1.0, 0.12), Vector3(0.0, 1.0, 0.0)]:
		ball(r, 0.05, o, Color(0.8, 0.15, 0.12))
	for x in [-0.9, -0.78]:
		cyl(r, 0.05, 0.05, 0.18, Vector3(x, 0.99, -0.35), Color(0.9, 0.85, 0.7))


static func _coffee_table(r: Node3D) -> void:
	cyl(r, 0.45, 0.45, 0.06, Vector3(0, 0.44, 0), WOOD, Vector3.ZERO, 28)
	cyl(r, 0.06, 0.06, 0.4, Vector3(0, 0.22, 0), WOOD_DARK)
	cyl(r, 0.25, 0.28, 0.04, Vector3(0, 0.02, 0), WOOD_DARK)
	box(r, Vector3(0.3, 0.05, 0.22), Vector3(0.1, 0.495, 0.05), Color(0.3, 0.35, 0.55))
	box(r, Vector3(0.26, 0.05, 0.2), Vector3(0.1, 0.545, 0.05), Color(0.62, 0.5, 0.3), Vector3(0, 15, 0))
	cyl(r, 0.045, 0.04, 0.09, Vector3(-0.2, 0.515, -0.1), CREAM)
	cyl(r, 0.05, 0.04, 0.15, Vector3(-0.15, 0.545, 0.18), Color(0.6, 0.65, 0.75))
	for o in [Vector3(-0.15, 0.66, 0.18), Vector3(-0.12, 0.7, 0.2), Vector3(-0.18, 0.69, 0.16)]:
		ball(r, 0.035, o, Color(0.6, 0.45, 0.8))


static func _dining_table(r: Node3D) -> void:
	box(r, Vector3(1.9, 0.07, 0.95), Vector3(0, 0.76, 0), WOOD_LIGHT)
	for x in [-0.85, 0.85]:
		for z in [-0.4, 0.4]:
			box(r, Vector3(0.08, 0.72, 0.08), Vector3(x, 0.36, z), WOOD)
	box(r, Vector3(1.6, 0.01, 0.3), Vector3(0, 0.8, 0), PLAID)
	cyl(r, 0.07, 0.06, 0.2, Vector3(0, 0.9, 0), CREAM)
	for o in [Vector3(0, 1.04, 0), Vector3(0.06, 1.02, 0.03), Vector3(-0.05, 1.03, -0.03)]:
		ball(r, 0.05, o, Color(0.95, 0.75, 0.2))
	for x in [-0.55, 0.55]:
		cyl(r, 0.025, 0.025, 0.15, Vector3(x, 0.88, 0), CREAM)
		glow(ball(r, 0.025, Vector3(x, 0.98, 0), Color(1.0, 0.8, 0.4)), Color(1.0, 0.8, 0.4), 3.0)


static func _bookshelf(r: Node3D) -> void:
	for x in [-0.72, 0.72]:
		box(r, Vector3(0.05, 1.9, 0.45), Vector3(x, 0.95, 0), WOOD_DARK)
	box(r, Vector3(1.5, 1.9, 0.03), Vector3(0, 0.95, -0.21), WOOD_DARK)
	for y in [0.03, 0.48, 0.93, 1.38, 1.87]:
		box(r, Vector3(1.44, 0.04, 0.42), Vector3(0, y, 0), WOOD_DARK)
	var cols: Array[Color] = [Color(0.6, 0.18, 0.15), Color(0.25, 0.35, 0.5), Color(0.3, 0.45, 0.3),
		Color(0.85, 0.7, 0.4), Color(0.45, 0.3, 0.45), Color(0.9, 0.86, 0.75)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for shelf in [0.05, 0.5, 0.95, 1.4]:
		var x := -0.68
		while x < 0.58:
			var w := rng.randf_range(0.05, 0.1)
			var h := rng.randf_range(0.26, 0.38)
			box(r, Vector3(w * 0.9, h, 0.3), Vector3(x + w * 0.5, shelf + h * 0.5, 0.0), cols[rng.randi() % cols.size()])
			x += w
			if rng.randf() < 0.12:
				x += 0.12
	cyl(r, 0.1, 0.08, 0.15, Vector3(0.4, 1.97, 0), TERRACOTTA)
	ball(r, 0.14, Vector3(0.4, 2.1, 0), LEAF)


static func _wardrobe(r: Node3D) -> void:
	box(r, Vector3(1.5, 1.95, 0.5), Vector3(0, 0.975, 0), WOOD)
	box(r, Vector3(1.58, 0.08, 0.56), Vector3(0, 1.99, 0), WOOD_DARK)
	box(r, Vector3(1.58, 0.08, 0.56), Vector3(0, 0.04, 0), WOOD_DARK)
	box(r, Vector3(0.02, 1.7, 0.02), Vector3(0, 1.0, 0.255), WOOD_DARK)
	for x in [-0.37, 0.37]:
		box(r, Vector3(0.6, 1.5, 0.02), Vector3(x, 1.05, 0.255), WOOD.lightened(0.08))
	for x in [-0.07, 0.07]:
		ball(r, 0.03, Vector3(x, 1.0, 0.27), BRASS)
	cyl(r, 0.2, 0.2, 0.2, Vector3(0.3, 2.13, 0), Color(0.6, 0.3, 0.3))


static func _fireplace(r: Node3D) -> void:
	box(r, Vector3(1.9, 1.25, 0.85), Vector3(0, 0.625, -0.05), STONE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in 14:
		var x := rng.randf_range(-0.85, 0.85)
		var y := rng.randf_range(0.1, 1.15)
		if absf(x) < 0.6 and y < 0.95:
			continue
		var c := STONE_DARK if rng.randf() < 0.5 else STONE.lightened(0.1)
		box(r, Vector3(rng.randf_range(0.22, 0.38), rng.randf_range(0.14, 0.22), 0.04), Vector3(x, y, 0.38), c)
	box(r, Vector3(2.1, 0.1, 1.0), Vector3(0, 0.05, 0.05), STONE_DARK)
	box(r, Vector3(1.0, 0.8, 0.3), Vector3(0, 0.5, 0.25), Color(0.07, 0.05, 0.04))
	box(r, Vector3(2.15, 0.12, 1.0), Vector3(0, 1.31, 0), WOOD_DARK)
	box(r, Vector3(1.25, 1.3, 0.6), Vector3(0, 2.0, -0.15), STONE)
	cyl(r, 0.07, 0.07, 0.7, Vector3(0, 0.18, 0.25), WOOD_DARK, Vector3(0, 0, 90))
	cyl(r, 0.06, 0.06, 0.6, Vector3(0.05, 0.28, 0.22), WOOD, Vector3(0, 25, 90))
	_fireplace_fire(r, Vector3(0, 0.38, 0.25))
	for x in [-0.8, -0.66, 0.78]:
		var h := 0.12 + absf(x) * 0.08
		cyl(r, 0.03, 0.03, h, Vector3(x, 1.37 + h * 0.5, 0.2), CREAM)
		glow(ball(r, 0.025, Vector3(x, 1.4 + h, 0.2), Color(1.0, 0.8, 0.4)), Color(1.0, 0.8, 0.4), 4.0)


## The fire itself, at `at` in the fireplace's own space (the old fire's middle; the logs lie about
## 0.28 m below it): three sheets of flame drawn by shaders/fire.gdshader, each burning in its own
## time and turning to the camera, the bed of coals glowing and crackling under them, sparks rising
## into the chimney, and the firelight thrown into the room. Used by the model and by the box fallback.
static func _fireplace_fire(r: Node3D, at: Vector3) -> void:
	var root := at + Vector3(0, -0.29, -0.1)
	var sheets := [ # size (width, height), offset from the root, how wide its root, how fast
		[Vector2(0.78, 0.92), Vector3(0.0, 0.0, -0.02), 1.0, 1.0],
		[Vector2(0.58, 0.7), Vector3(-0.17, 0.02, 0.05), 0.95, 1.2],
		[Vector2(0.56, 0.74), Vector3(0.18, 0.0, -0.05), 0.9, 0.85],
	]
	for sh in sheets:
		var m := fire_material(float(sh[2]), float(sh[3]))
		var q := flame_quad(r, sh[0], root + (sh[1] as Vector3), m)
		q.set_meta("flame", true)
		q.set_meta("self_lit", true) # its shader animates it; furniture.gd leaves it be
	var coals := flame_quad(r, Vector2(0.6, 0.3), root + Vector3(0, 0.005, 0), fire_material(1.0, 1.0, true))
	coals.mesh.set("center_offset", Vector3.ZERO)
	coals.rotation_degrees = Vector3(-90, 0, 0) # lying flat on the grate
	_sparks(r, root + Vector3(0, 0.12, 0))
	var l := omni(r, at + Vector3(0, 0.22, 0.65), Color(1.0, 0.55, 0.25), 7.0, 1.2, 2.6)
	l.set_meta("fire", true)
	fire_sound(r, root + Vector3(0, 0.2, 0.1))


const FIRE_SOUND := "res://assets/audio/fire.ogg" # "The Fireplace 3" by NoOneIsReal, Freesound 387128, CC0; looped
static var _fire_stream: AudioStream


## The crackle of a fire (Alex, 2026-11-17: "realistic fire sound ... for fireplace and bonfire and
## any time we have fire"): a looping 3D sound at `pos` under `r`, heard within about `reach`
## metres and loudest close by, each fire starting at its own place in the loop so two never
## crackle in step. On the Ambience bus, so the Settings' Sound slider sets it and the autotest's
## mute silences it. Use it for any new fire (the bonfire).
static func fire_sound(r: Node3D, pos: Vector3, reach := 14.0, db := -3.0) -> AudioStreamPlayer3D:
	if _fire_stream == null:
		_fire_stream = load(FIRE_SOUND) if ResourceLoader.exists(FIRE_SOUND) else null
		if _fire_stream is AudioStreamOggVorbis:
			(_fire_stream as AudioStreamOggVorbis).loop = true
	var p := AudioStreamPlayer3D.new()
	p.name = "FireSound"
	p.stream = _fire_stream
	p.position = pos
	p.bus = "Ambience"
	p.volume_db = db
	p.unit_size = 2.5
	p.max_distance = reach
	p.attenuation_filter_cutoff_hz = 6000.0 # duller from across the room
	p.set_meta("fire_sound", true)
	if _fire_stream != null:
		var start := randf() * maxf(_fire_stream.get_length() - 1.0, 0.0)
		p.ready.connect(func(): p.play(start))
	r.add_child(p)
	return p


const FIRE_SHADER := preload("res://shaders/fire.gdshader")
const CANDLE_FLAME_SHADER := preload("res://shaders/candle_flame.gdshader")
static var _fire_mats := {}


## A fire material (shaders/fire.gdshader): `width` of the flame's root, `speed` of its licks;
## `embers` for the bed of coals. Shared by every fire; each quad has its own `seed`.
static func fire_material(width := 1.0, speed := 1.0, embers := false) -> ShaderMaterial:
	var key := "%.2f/%.2f/%s" % [width, speed, embers]
	if not _fire_mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = FIRE_SHADER
		m.set_shader_parameter("width", width)
		m.set_shader_parameter("speed", speed)
		m.set_shader_parameter("embers", 1.0 if embers else 0.0)
		_fire_mats[key] = m
	return _fire_mats[key]


## An upright quad of flame of `size` whose root sits at `pos` in r's space, drawn with `m`; its
## shader turns it to the camera and animates it (`seed`, its own time).
static func flame_quad(r: Node3D, size: Vector2, pos: Vector3, m: Material) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	q.center_offset = Vector3(0, size.y * 0.5, 0)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = maxf(size.x, size.y) # it turns in the shader, out of its flat bounds
	mi.set_instance_shader_parameter("seed", randf() * 10.0)
	r.add_child(mi)
	return mi


## Sparks rising from the coals into the chimney: tiny bright specks that drift and wink out.
static func _sparks(r: Node3D, pos: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.name = "Sparks"
	p.amount = 14
	p.lifetime = 1.1
	p.preprocess = 1.0
	p.randomness = 0.6
	p.position = pos
	p.visibility_aabb = AABB(Vector3(-0.5, -0.2, -0.5), Vector3(1.0, 1.4, 1.0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.2, 0.03, 0.06)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 14.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 0.75
	pm.gravity = Vector3(0, 0.12, 0)
	pm.damping_min = 0.1
	pm.damping_max = 0.3
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.5
	pm.turbulence_noise_scale = 1.2
	pm.turbulence_influence_min = 0.03
	pm.turbulence_influence_max = 0.12
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(1.0, 0.9, 0.6, 1.0), Color(1.0, 0.5, 0.15, 0.9), Color(0.7, 0.15, 0.02, 0.0)])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	p.process_material = pm
	var dot := QuadMesh.new()
	dot.size = Vector2(0.014, 0.014)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.vertex_color_use_as_albedo = true
	dm.albedo_color = Color(3.0, 2.2, 1.4)
	dm.albedo_texture = _halo()
	dot.material = dm
	p.draw_pass_1 = dot
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	r.add_child(p)


## A candle's flame (shaders/candle_flame.gdshader) whose root sits just above the wick at `pos`.
static func candle_flame_quad(r: Node3D, pos: Vector3, scale := 1.0) -> MeshInstance3D:
	var mi := flame_quad(r, Vector2(0.05, 0.075) * scale, pos, _candle_flame_mat())
	mi.set_meta("flame", true)
	mi.set_meta("candle", true)
	mi.set_meta("self_lit", true) # its shader sways and flickers it; furniture.gd leaves it be
	return mi


static var _candle_mat: ShaderMaterial


static func _candle_flame_mat() -> ShaderMaterial:
	if _candle_mat == null:
		_candle_mat = ShaderMaterial.new()
		_candle_mat.shader = CANDLE_FLAME_SHADER
	return _candle_mat


static func _spinning_wheel(r: Node3D) -> void:
	box(r, Vector3(0.85, 0.07, 0.28), Vector3(0, 0.42, 0), WOOD)
	for p in [Vector3(-0.35, 0.2, -0.1), Vector3(-0.35, 0.2, 0.1), Vector3(0.35, 0.2, 0)]:
		cyl(r, 0.03, 0.03, 0.42, p, WOOD_DARK)
	for z in [-0.08, 0.08]:
		box(r, Vector3(0.05, 0.6, 0.05), Vector3(0.15, 0.72, z), WOOD)
	ring(r, 0.3, 0.35, Vector3(0.15, 0.95, 0), WOOD_DARK, Vector3(90, 0, 0))
	for i in 6:
		box(r, Vector3(0.02, 0.6, 0.02), Vector3(0.15, 0.95, 0), WOOD, Vector3(0, 0, i * 30))
	ball(r, 0.05, Vector3(0.15, 0.95, 0), WOOD_DARK)
	cyl(r, 0.015, 0.015, 0.5, Vector3(-0.3, 0.7, 0), WOOD, Vector3(0, 0, 15))
	ball(r, 0.1, Vector3(-0.36, 0.95, 0), CREAM, Vector3(1, 1.4, 1))
	box(r, Vector3(0.3, 0.03, 0.2), Vector3(0.1, 0.06, 0.15), WOOD)


static func _lamp(r: Node3D) -> void:
	cyl(r, 0.16, 0.18, 0.04, Vector3(0, 0.02, 0), WOOD_DARK)
	cyl(r, 0.02, 0.02, 1.35, Vector3(0, 0.7, 0), BRASS)
	glow(cyl(r, 0.14, 0.24, 0.3, Vector3(0, 1.45, 0), CREAM), Color(1.0, 0.86, 0.6), 0.6)
	omni(r, Vector3(0, 1.3, 0), Color(1.0, 0.78, 0.5), 5.0, 0.3, 1.6)


static func _yarn_basket(r: Node3D) -> void:
	cyl(r, 0.23, 0.18, 0.24, Vector3(0, 0.12, 0), Color(0.72, 0.56, 0.34))
	ring(r, 0.2, 0.25, Vector3(0, 0.24, 0), Color(0.6, 0.45, 0.27))
	ball(r, 0.09, Vector3(-0.07, 0.27, 0.05), PLAID)
	ball(r, 0.09, Vector3(0.08, 0.28, -0.03), CREAM)
	ball(r, 0.09, Vector3(0.0, 0.3, -0.09), Color(0.85, 0.65, 0.25))
	ball(r, 0.08, Vector3(0.06, 0.26, 0.1), Color(0.45, 0.55, 0.4))
	cyl(r, 0.008, 0.008, 0.35, Vector3(0.02, 0.38, 0), BRASS, Vector3(20, 0, 25))


static func _rug_red(r: Node3D) -> void:
	box(r, Vector3(3.0, 0.02, 2.0), Vector3(0, 0.03, 0), Color(0.45, 0.12, 0.11))
	box(r, Vector3(2.7, 0.022, 1.7), Vector3(0, 0.031, 0), Color(0.88, 0.80, 0.62))
	box(r, Vector3(2.5, 0.024, 1.5), Vector3(0, 0.032, 0), Color(0.62, 0.17, 0.14))
	box(r, Vector3(0.7, 0.026, 0.7), Vector3(0, 0.033, 0), Color(0.88, 0.80, 0.62), Vector3(0, 45, 0))
	box(r, Vector3(0.4, 0.028, 0.4), Vector3(0, 0.034, 0), PLAID_DARK, Vector3(0, 45, 0))
	for x in [-0.85, 0.85]:
		box(r, Vector3(0.3, 0.026, 0.3), Vector3(x, 0.033, 0), Color(0.88, 0.80, 0.62), Vector3(0, 45, 0))


static func _rug_round(r: Node3D) -> void:
	var cols := [Color(0.35, 0.42, 0.55), CREAM, Color(0.62, 0.35, 0.25), CREAM, Color(0.35, 0.42, 0.55)]
	var radii := [0.98, 0.85, 0.7, 0.5, 0.3]
	for i in 5:
		cyl(r, radii[i], radii[i], 0.02 + i * 0.002, Vector3(0, 0.03 + i * 0.001, 0), cols[i], Vector3.ZERO, 32)


static func _plant(r: Node3D) -> void:
	cyl(r, 0.17, 0.13, 0.3, Vector3(0, 0.15, 0), TERRACOTTA)
	cyl(r, 0.15, 0.15, 0.02, Vector3(0, 0.29, 0), Color(0.3, 0.2, 0.12))
	ball(r, 0.18, Vector3(0, 0.5, 0), LEAF, Vector3(1, 1.2, 1))
	ball(r, 0.13, Vector3(0.1, 0.62, 0.05), LEAF.lightened(0.1))
	ball(r, 0.12, Vector3(-0.08, 0.65, -0.06), LEAF.darkened(0.1))
	ball(r, 0.1, Vector3(0.0, 0.76, 0.02), LEAF.lightened(0.05))


static func _flower_pot(r: Node3D) -> void:
	cyl(r, 0.18, 0.14, 0.26, Vector3(0, 0.13, 0), TERRACOTTA)
	var cols := [Color(0.9, 0.3, 0.35), Color(0.98, 0.8, 0.2), Color(0.95, 0.55, 0.7), Color(0.9, 0.3, 0.35)]
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		var p := Vector3(cos(a) * 0.08, 0, sin(a) * 0.08)
		cyl(r, 0.01, 0.01, 0.25, p + Vector3(0, 0.37, 0), LEAF.darkened(0.2))
		ball(r, 0.06, p + Vector3(0, 0.5, 0), cols[i])
	ball(r, 0.1, Vector3(0, 0.3, 0), LEAF, Vector3(1.4, 0.6, 1.4))


## Gran's seed tin (homestead.gd): a green tin with a cream lid and a paper label. A STAND-IN built from
## plain shapes until it has a model (Alex, 2026-12-04: it must be movable, so it is a piece of furniture).
static func _seed_tin(r: Node3D) -> void:
	box(r, Vector3(0.2, 0.12, 0.14), Vector3(0, 0.06, 0), Color(0.42, 0.56, 0.36))
	box(r, Vector3(0.21, 0.025, 0.15), Vector3(0, 0.13, 0), Color(0.78, 0.66, 0.4))
	box(r, Vector3(0.12, 0.05, 0.004), Vector3(0, 0.07, 0.072), Color(0.96, 0.92, 0.8)) # its paper label


static func _sunflowers(r: Node3D) -> void:
	for i in 3:
		var x := -0.32 + i * 0.32
		var h := 1.2 + (i % 2) * 0.25
		cyl(r, 0.025, 0.03, h, Vector3(x, h * 0.5, 0), LEAF.darkened(0.2))
		box(r, Vector3(0.18, 0.02, 0.08), Vector3(x + 0.08, h * 0.5, 0), LEAF, Vector3(0, 0, -25))
		box(r, Vector3(0.18, 0.02, 0.08), Vector3(x - 0.08, h * 0.65, 0), LEAF, Vector3(0, 0, 25))
		cyl(r, 0.16, 0.16, 0.04, Vector3(x, h, 0.05), Color(0.98, 0.78, 0.15), Vector3(70, 0, 0), 20)
		cyl(r, 0.08, 0.08, 0.05, Vector3(x, h, 0.07), Color(0.35, 0.2, 0.08), Vector3(70, 0, 0))


static func _fence(r: Node3D) -> void:
	var c := Color(0.9, 0.88, 0.82)
	for x in [-0.45, 0.45]:
		box(r, Vector3(0.08, 0.85, 0.08), Vector3(x, 0.425, 0), c)
	for i in 5:
		box(r, Vector3(0.1, 0.75, 0.03), Vector3(-0.36 + i * 0.18, 0.375, 0.05), c)
	for y in [0.25, 0.6]:
		box(r, Vector3(1.0, 0.06, 0.03), Vector3(0, y, 0.0), c.darkened(0.1))


static func _bench(r: Node3D) -> void:
	for z in [-0.12, 0.0, 0.12]:
		box(r, Vector3(1.4, 0.04, 0.1), Vector3(0, 0.45, z), WOOD_LIGHT)
	for x in [-0.6, 0.6]:
		box(r, Vector3(0.06, 0.45, 0.36), Vector3(x, 0.225, 0), WOOD_DARK)
		box(r, Vector3(0.05, 0.5, 0.04), Vector3(x, 0.68, -0.18), WOOD_DARK)
	for y in [0.7, 0.85]:
		box(r, Vector3(1.4, 0.1, 0.03), Vector3(0, y, -0.19), WOOD_LIGHT)


static func _scarecrow(r: Node3D) -> void:
	cyl(r, 0.04, 0.05, 1.8, Vector3(0, 0.9, 0), WOOD_DARK)
	box(r, Vector3(1.0, 0.06, 0.06), Vector3(0, 1.35, 0), WOOD_DARK)
	box(r, Vector3(0.45, 0.5, 0.25), Vector3(0, 1.2, 0), PLAID)
	box(r, Vector3(0.9, 0.16, 0.18), Vector3(0, 1.35, 0), PLAID)
	for x in [-0.48, 0.48]:
		ball(r, 0.07, Vector3(x, 1.33, 0), Color(0.9, 0.78, 0.4))
	ball(r, 0.17, Vector3(0, 1.62, 0), Color(0.85, 0.72, 0.5))
	cyl(r, 0.28, 0.28, 0.03, Vector3(0, 1.75, 0), Color(0.55, 0.4, 0.2))
	cyl(r, 0.1, 0.14, 0.2, Vector3(0, 1.86, 0), Color(0.55, 0.4, 0.2))
	for x in [-0.06, 0.06]:
		ball(r, 0.025, Vector3(x, 1.65, 0.15), Color(0.1, 0.08, 0.06))


static func _lantern(r: Node3D) -> void:
	var dark := Color(0.15, 0.15, 0.15)
	cyl(r, 0.04, 0.05, 1.6, Vector3(0, 0.8, 0), dark)
	box(r, Vector3(0.3, 0.03, 0.03), Vector3(0.12, 1.55, 0), dark)
	box(r, Vector3(0.16, 0.22, 0.16), Vector3(0.25, 1.4, 0), Color.WHITE).material_override = lamp_glass()
	cyl(r, 0.02, 0.12, 0.06, Vector3(0.25, 1.54, 0), dark)
	cyl(r, 0.1, 0.02, 0.03, Vector3(0.25, 1.275, 0), dark) # the cup the candle stands in
	_lantern_candle(r, null)


## Every window's glass (shaders/window_glass.gdshader): see-through, with a slight ripple to the
## room behind it and the sky caught at a glancing angle.
static var _window_glass: ShaderMaterial


static func window_glass() -> ShaderMaterial:
	if _window_glass == null:
		_window_glass = ShaderMaterial.new()
		_window_glass.shader = load("res://shaders/window_glass.gdshader")
		_window_glass.resource_name = "window_glass"
	return _window_glass


## Clear glass for the lamp post's lantern: a faint warm tint and a sharp sheen, see-through so the
## candle inside shows. Transparent surfaces cast no shadow, so the candle's light gets out.
static var _lamp_glass: StandardMaterial3D
const CANDLE_LAYER := 2 # render layer for candle wax, which the candle's own light leaves out


static func lamp_glass() -> StandardMaterial3D:
	if _lamp_glass == null:
		var g := StandardMaterial3D.new()
		g.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		g.albedo_color = Color(1.0, 0.94, 0.82, 0.16)
		g.roughness = 0.04
		g.metallic_specular = 0.9
		g.rim_enabled = true # the panes' edges catch the light, so the glass still reads as glass
		g.rim = 0.35
		g.rim_tint = 0.2
		_lamp_glass = g
	return _lamp_glass


## The lamp post model (art/world_assets/street): swaps its glowing "lamp_glass" for clear glass and
## stands a lit candle in the lantern's cup, with a flickering light (furniture.gd animates both).
static func _lantern_candle(r: Node3D, inst: Node3D) -> void:
	var meshes: Array = inst.find_children("*", "MeshInstance3D", true, false) if inst else []
	for mi in meshes:
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var sm := m.mesh.surface_get_material(i)
			if sm and sm.resource_name == "lamp_glass":
				m.set_surface_override_material(i, lamp_glass())
	# the lantern hangs at x = 0.25: its cup tops out at about 1.285 m, the glass runs 1.28 to 1.48 m
	var c := Vector3(0.25, 0, 0)
	# the wax and wick sit on render layer 2, which the candle's own light skips: a light a few
	# centimetres away would blow the wax out to white. The wax glows faintly from within instead.
	var wax := cyl(r, 0.021, 0.023, 0.085, c + Vector3(0, 1.327, 0), Color(0.93, 0.87, 0.74), Vector3.ZERO, 10)
	wax.material_override = mat(Color(0.93, 0.87, 0.74), 0.7, 0.25)
	var wick := cyl(r, 0.0025, 0.0025, 0.012, c + Vector3(0, 1.375, 0), Color(0.1, 0.08, 0.06), Vector3.ZERO, 4)
	for m in [wax, wick]:
		(m as MeshInstance3D).layers = CANDLE_LAYER
	candle_flame_quad(r, c + Vector3(0, 1.377, 0), 0.9)
	var l := omni(r, c + Vector3(0, 1.41, 0), Color(1.0, 0.66, 0.34), 5.5, 0.15, 1.6)
	l.light_cull_mask = 0xFFFFF & ~CANDLE_LAYER
	soft_glint(l)
	l.set_meta("candle", true)


static func _hay_bale(r: Node3D) -> void:
	box(r, Vector3(0.95, 0.45, 0.5), Vector3(0, 0.225, 0), Color(0.88, 0.74, 0.38))
	for x in [-0.25, 0.25]:
		box(r, Vector3(0.04, 0.47, 0.52), Vector3(x, 0.225, 0), Color(0.6, 0.45, 0.2))


# --- candles (art/world_assets/cafe_props: a cream pillar in a brass chamberstick) ------------------

const CANDLE_MODEL := "res://assets/props/candle.glb"
const CANDLE_FLAME_Y := 0.218 # the wick's tip above the candle's foot (cafe_props/build.py FLAME_Z)
const PENDANT_BULB := 2.4 # the pendant lamp's bulb above the floor (cafe_props/build.py)
static var _halo_tex: Texture2D


## A lit candle standing at `at` in r's space: the model, its flame, its glow and a small warm light
## that flickers (furniture.gd and interiors.gd animate everything with the "candle" meta). Any piece
## with "candles" in data/furniture.json gets one at each of those spots.
static func lit_candle(r: Node3D, at: Vector3) -> void:
	var inst := model(CANDLE_MODEL, r)
	if inst == null:
		return
	inst.name = "candle"
	for n in inst.find_children("model", "", true, false): # "model" is the piece's own model (the checks)
		n.name = "candle_wax"
	inst.position = at
	_candle_flame(r, at, inst)


## The live part of a candle whose model `inst` stands at `at`: the wax on CANDLE_LAYER (its own light
## would blow it out to white) with a faint glow from within, a flame and its bright core, a soft halo
## round them, and the light. Everything goes straight under r, where furniture.gd looks for it.
static func _candle_flame(r: Node3D, at: Vector3, inst: Node3D) -> void:
	if inst != null:
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			m.layers = CANDLE_LAYER
			for i in m.mesh.get_surface_count():
				var sm := m.mesh.surface_get_material(i)
				if sm is BaseMaterial3D and sm.resource_name == "candle_wax":
					m.set_surface_override_material(i, _warm_wax(sm as BaseMaterial3D))
	# each candle flickers in its own time (not from its spot on the piece: the café's six tables and
	# three bookshelves carry theirs in the same spot, and would flicker in step)
	var phase := randf() * 10.0
	var tip := at + Vector3(0, CANDLE_FLAME_Y, 0)
	var flame := candle_flame_quad(r, tip + Vector3(0, 0.002, 0))
	flame.set_meta("phase", phase)
	var halo := Sprite3D.new()
	halo.texture = _halo()
	halo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	halo.shaded = false
	halo.transparent = true
	halo.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	halo.modulate = Color(1.0, 0.72, 0.38, 0.55)
	halo.pixel_size = 0.3 / 64.0 # 30 cm across
	halo.position = tip + Vector3(0, 0.03, 0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.set_meta("halo", true)
	halo.set_meta("phase", phase)
	r.add_child(halo)
	var l := omni(r, tip + Vector3(0, 0.05, 0), Color(1.0, 0.66, 0.34), 2.6, 0.12, 0.7)
	l.shadow_enabled = false # a few dozen of them in the café: their glow, not their shadows
	l.set_meta("no_shadow", true) # and the graphics setting leaves them off (main.gd)
	l.light_cull_mask = 0xFFFFF & ~CANDLE_LAYER
	soft_glint(l)
	l.set_meta("candle", true)
	l.set_meta("phase", phase)


static var _wax := {}


static func _warm_wax(base: BaseMaterial3D) -> BaseMaterial3D:
	if not _wax.has(base):
		var w := base.duplicate() as BaseMaterial3D
		w.emission_enabled = true
		w.emission = Color(1.0, 0.78, 0.5)
		w.emission_energy_multiplier = 0.22
		_wax[base] = w
	return _wax[base]


## A soft round glow, bright in the middle and gone by the edge, drawn over the flame (Sprite3D).
static func _halo() -> Texture2D:
	if _halo_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0.0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_halo_tex = t
	return _halo_tex
