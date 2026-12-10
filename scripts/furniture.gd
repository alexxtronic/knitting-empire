extends Node3D
## A placed (or ghost) piece of furniture built from the catalog.

const Catalog = preload("res://scripts/catalog.gd")
const Data = preload("res://scripts/data.gd")

var item_id := ""
var rot := 0
var body: StaticBody3D
var lights: Array[OmniLight3D] = []
var flames: Array[MeshInstance3D] = []
var is_ghost := false
var color := "" # a colour she bought for it (furniture.json "colors" and "palettes"), "" for its own
## 0..1, how gloomy the weather is (main.gd sets it from the rain). Lamps come on in a daytime
## downpour as they would at dusk.
static var gloom := 0.0
var _t := 0.0


func setup(id: String, r: int) -> void:
	item_id = id
	Catalog.build(id, self)
	set_rot(r)
	for c in get_children():
		if c is OmniLight3D:
			lights.append(c)
		elif c is MeshInstance3D and c.has_meta("flame"):
			flames.append(c)
	body = StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	var s: Vector2 = info()["size"]
	var h: float = maxf(0.12, float(info().get("height", 1.0)))
	bs.size = Vector3(s.x, h, s.y)
	cs.shape = bs
	cs.position.y = float(info()["hang"]) - h * 0.5 if is_ceiling() else h * 0.5 # a chandelier's click box is up at its ceiling
	body.add_child(cs)
	body.set_meta("target", self)
	add_child(body)
	_t = randf() * 10.0
	if info().get("knit_home", false) == true: # one of her knitted pieces: a plain look until set_look() gives it its own
		KnitHome.dress(self, {}, id)


## One of her own knits for the house (knit_home.gd): its look (yarn colours, motif, tier, stars) rides on
## the piece as the meta "kh", which main.furniture_entry() keeps in her save.
func set_look(look: Dictionary) -> void:
	set_meta("kh", look.duplicate(true))
	KnitHome.dress(self, look)


func info() -> Dictionary:
	return Catalog.ITEMS[item_id]


func display_name() -> String:
	return info()["name"]


## The floor of her house it stands on: 0 for the ground, 1 and up for the levels above (house_builder.gd
## FLOOR_H apart). Worked out from its height, so a save, an undo and a sale keep it with no field of their own;
## a piece on a desk or table (up to about 1.3 m over its floor) is on that floor.
func lv() -> int:
	return level_at_y(position.y)


## The floor a height belongs to (a wall hanging's y of up to 2 m or a tabletop's still counts as the ground).
static func level_at_y(y: float) -> int:
	return maxi(0, int(floorf((y + 0.6) / preload("res://scripts/house_builder.gd").FLOOR_H)))


## How high it stands over its own floor (on a desk or table), 0 on the floor.
func rel_y() -> float:
	return position.y - lv() * preload("res://scripts/house_builder.gd").FLOOR_H


## A chandelier or pendant hung from the room's ceiling (furniture.json "ceiling": its "hang" is the ceiling's height).
## It is flat to the walking grid (she walks under it) but never in the way of a rug or another floor piece.
func is_ceiling() -> bool:
	return bool(info().get("ceiling", false))


func is_flat() -> bool:
	return bool(info().get("flat", false))


## A picture, clock, mirror or shelf that hangs on a wall (furniture.json "hang"; a hanging lamp has a "light" and isn't one).
func is_wall() -> bool:
	return info().has("hang") and not info().has("light")


## A small piece that can stand on a desk, table, counter or shelf (furniture.json "tabletop").
func is_tabletop() -> bool:
	return bool(info().get("tabletop", false))


## The height of the top of this piece if things can stand on it (furniture.json "surface", "surface_h"), else 0.
func surface_top() -> float:
	if not bool(info().get("surface", false)):
		return 0.0
	return float(info().get("surface_h", info().get("height", 1.0))) * scale.x


func set_rot(r: int) -> void:
	rot = posmod(r, 4)
	rotation.y = rot * PI * 0.5


## Its footprint size on the ground as it stands: turned by any angle (build mode's fine turns, god
## mode's) and at any size, the box round the turned footprint. A quarter turn at full size is exactly
## the old swapped size.
func size_rotated() -> Vector2:
	var s: Vector2 = info()["size"]
	var k: float = scale.x
	var c := absf(cos(rotation.y))
	var sn := absf(sin(rotation.y))
	if sn < 0.0005:
		c = 1.0
		sn = 0.0
	elif c < 0.0005:
		c = 0.0
		sn = 1.0
	if not is_zero_approx(k - 1.0) and k > 0.0:
		s *= k
	return Vector2(s.x * c + s.y * sn, s.x * sn + s.y * c)


## Turns it to any angle in degrees (the nearest quarter turn is kept in `rot` for the code that wants one).
func set_yaw_deg(deg: float) -> void:
	rot = posmod(int(roundf(deg / 90.0)), 4)
	rotation.y = deg_to_rad(deg)


func footprint_at(p: Vector3) -> Rect2:
	var s := size_rotated()
	return Rect2(p.x - s.x * 0.5, p.z - s.y * 0.5, s.x, s.y)


func footprint() -> Rect2:
	return footprint_at(position)


func front() -> Vector3:
	return Vector3(sin(rotation.y), 0, cos(rotation.y))


## The colours this piece comes in (furniture.json: its "colors" names the parts to recolour and a
## palette from "palettes"): [{"id", "name", "color"}]. Empty for a piece that comes in one colour.
func colors() -> Array:
	return colors_of(item_id)


static func colors_of(id: String) -> Array:
	var spec: Dictionary = Catalog.ITEMS.get(id, {}).get("colors", {})
	if spec.is_empty():
		return []
	return (Data.load_json("furniture").get("palettes", {}) as Dictionary).get(str(spec.get("palette", "")), [])


## Recolours the parts the data names ("" puts its own colours back). The model isn't changed: each
## part's material is copied with its texture turned grey and tinted, so a plaid or a knit keeps its
## pattern in the new colour.
func set_color(cid: String) -> void:
	var tint: Variant = null
	for o in colors():
		if str(o["id"]) == cid:
			tint = Color.html(str(o["color"]))
	color = cid if tint != null else ""
	var parts: Array = info().get("colors", {}).get("parts", [])
	for m in find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i)
			if base == null or not parts.has(base.resource_name):
				continue
			mi.set_surface_override_material(i, null if tint == null else recolored(base, tint))


static var _recolored := {}
static var _greys := {}


static func recolored(base: Material, tint: Color) -> Material:
	var k := "%d|%s" % [base.get_instance_id(), tint.to_html()]
	if _recolored.has(k):
		return _recolored[k]
	if not base is BaseMaterial3D:
		return base
	var m := base.duplicate() as BaseMaterial3D
	if m.albedo_texture != null:
		m.albedo_texture = _grey(m.albedo_texture)
	m.albedo_color = tint
	if m.emission_enabled: # a lamp's shade glows in its new colour, not its old one
		if m.emission_texture != null:
			m.emission_texture = _grey(m.emission_texture)
		m.emission = tint
	_recolored[k] = m
	return m


## A texture in greys, brightened so its average is a light grey (the tint then sets the colour).
static func _grey(t: Texture2D) -> Texture2D:
	var id := t.get_instance_id()
	if _greys.has(id):
		return _greys[id]
	var img := t.get_image()
	if img == null:
		return t
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	img.adjust_bcs(1.0, 1.0, 0.0)
	var small := img.duplicate() as Image
	small.resize(4, 4, Image.INTERPOLATE_BILINEAR)
	var avg := 0.0
	for x in 4:
		for y in 4:
			avg += small.get_pixel(x, y).r / 16.0
	img.adjust_bcs(clampf(0.8 / maxf(avg, 0.05), 0.6, 3.0), 1.0, 0.0)
	img.generate_mipmaps()
	var out := ImageTexture.create_from_image(img)
	_greys[id] = out
	return out


func set_ghost(on: bool) -> void:
	is_ghost = on
	for m in find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).transparency = 0.4 if on else 0.0
	if body:
		body.collision_layer = 0 if on else 2


func _process(delta: float) -> void:
	if lights.is_empty() and flames.is_empty():
		return
	_t += delta
	animate(lights, flames, _t, maxf(1.0 - Game.daylight(), gloom * 0.8))


## Brings the lights up as it gets dark (`dark` 0..1) and flickers the fires and candles at time t.
## A candle's light and flame with a "phase" meta flicker in its own time (Catalog.lit_candle).
## Also used for a shop's furnishings (interiors.gd), which aren't Furniture.
static func animate(lights: Array, flames: Array, t: float, dark: float) -> void:
	for l in lights:
		var e := lerpf(float(l.get_meta("day_energy")), float(l.get_meta("night_energy")), dark)
		if l.has_meta("fire"):
			e *= 0.85 + 0.15 * sin(t * 9.0) * sin(t * 5.3 + 1.0)
		elif l.has_meta("candle"):
			e *= candle_flicker(t + float(l.get_meta("phase", 0.0)))
		l.light_energy = e
	for i in flames.size():
		var f: MeshInstance3D = flames[i]
		if f.has_meta("self_lit"): # a shader flame (shaders/fire.gdshader, candle_flame.gdshader) moves itself
			continue
		if f.has_meta("candle"):
			# the flame stretches and shrinks with its light and leans a little in the draught
			var ft := t + float(f.get_meta("phase", 0.0))
			var candle := candle_flicker(ft)
			if not f.has_meta("base_scale"):
				f.set_meta("base_scale", f.scale)
			var b: Vector3 = f.get_meta("base_scale")
			f.scale = Vector3(b.x * (0.9 + 0.1 * candle), b.y * (0.55 + 0.5 * candle), b.z * (0.9 + 0.1 * candle))
			f.rotation = Vector3(0.08 * sin(ft * 2.1 + 0.7), 0, 0.1 * sin(ft * 1.7) * sin(ft * 4.3 + 2.0))
			continue
		var s := 1.0 + 0.12 * sin(t * (8.0 + i * 2.3) + i)
		f.scale = Vector3(1.0, 1.5 * s, 0.6) if i == 0 else Vector3(s, s, s)


## A candle's brightness (about 0.6 to 1.05): a soft quick waver, a faster shimmer, and now and
## then a gutter when a draught gets into the lantern. Each lamp starts at a random _t, so a
## street of lamps never flickers in step.
static func candle_flicker(t: float) -> float:
	var waver := 0.09 * sin(t * 6.3) * sin(t * 2.9 + 2.0)
	var shimmer := 0.05 * sin(t * 17.0 + 1.3) * sin(t * 11.7)
	var gutter := 0.3 * pow(maxf(0.0, sin(t * 0.61 + 1.1) * sin(t * 0.23)), 6.0)
	return 0.95 + waver + shimmer - gutter
