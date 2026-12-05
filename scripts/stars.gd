extends RefCounted
## Every animal's own star quality (Alex, 2026-12-01: "each individual animal to have its own
## quality score ... when quality score is high even if you fail the mini game it will no matter
## what be that quality"). One to five stars, rolled 50 / 20 / 15 / 10 / 5% (data/wildlife.json
## "stars"). The stars go with the animal into the pen and the save, with its wool or fibre into
## her bag, a kid's arms and a granny's basket, and into the sweater: a sweater is at least as good
## as the best-starred ball of yarn that went into it, whatever the knitting game says. A five-star
## animal has a light golden glow.
##
## This file is the shared arithmetic, all static:
##  - roll(seed_text): the stars for one animal, the same for the same text every time.
##  - the ledger: which of a stack's units carry two stars or more. A ledger is {item id: [n2, n3,
##    n4, n5]} beside a plain count; whatever it doesn't list is one star. Game.flags["yarn_stars"]
##    is her bag's (game_state.gd add_starred, take_best_star), a granny's record has its own
##    ("stars"), and so do a kid's arms (workers.gd).
##  - badge(): the stars over an animal's head, and the glow.
##
## `on` is off in the autotest but for --only=stars (scripts/stars_check.gd): then every animal is
## one star and nothing here changes a knit.

const Data = preload("res://scripts/data.gd")
const WorldLabel = preload("res://scripts/world_label.gd")
const MAX := 5
const GOLD := Color(1.0, 0.82, 0.3)
const LABEL_RANGE := 34.0 # metres from the camera the stars over a head still show
const GLOW_RANGE := 70.0
const METER_RANGE := 25.0 # metres from the camera the coat meter still shows (the frame rate)
const METER_W := 0.62
const METER_H := 0.075

static var on := true
static var labels := true # false in a story scene, on the title and in the photo camera (show_labels)
static var _cfg: Dictionary = {}
static var _halo_tex: Texture2D


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Data.load_json("wildlife").get("stars", {})
	return _cfg


## The chance of each star count, one star first (any numbers: they're used as shares of their sum).
static func weights() -> Array:
	var w: Array = cfg().get("weights", [50, 20, 15, 10, 5])
	return w if w.size() == MAX else [50, 20, 15, 10, 5]


## The stars of the animal this text names: the same text always gives the same stars.
static func roll(seed_text: String) -> int:
	if not on:
		return 1
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_text.hash()
	rng.randi() # seeds a digit apart start alike: the first draw is thrown away
	var w := weights()
	var total := 0.0
	for x in w:
		total += float(x)
	var at := rng.randf() * total
	for i in MAX:
		at -= float(w[i])
		if at < 0.0:
			return i + 1
	return 1


static func text(n: int) -> String:
	return "★".repeat(clampi(n, 1, MAX))


# --- the ledger ---------------------------------------------------------------------------------

static func _row(led: Dictionary, id: String) -> Array:
	var r: Variant = led.get(id, null)
	if not (r is Array) or (r as Array).size() != MAX - 1:
		return [0, 0, 0, 0]
	return r


## How many of the stack's units carry two stars or more.
static func tracked(led: Dictionary, id: String) -> int:
	var n := 0
	for x in _row(led, id):
		n += int(x)
	return n


## Keeps the ledger inside the stack: with only `total` units left, the lowest-starred records go
## first. So anything that takes yarn without asking for stars (a scarf, a gift, an errand) uses
## the plainest she has.
static func clamp_to(led: Dictionary, id: String, total: int) -> void:
	if not led.has(id):
		return
	var r := _row(led, id)
	var over := tracked(led, id) - maxi(total, 0)
	for i in MAX - 1:
		if over <= 0:
			break
		var cut := mini(over, int(r[i]))
		r[i] = int(r[i]) - cut
		over -= cut
	if tracked({id: r}, id) <= 0:
		led.erase(id)
	else:
		led[id] = r


## `n` more units of `stars` in the stack (the caller adds them to the count).
static func add(led: Dictionary, id: String, n: int, stars: int) -> void:
	if not on or n <= 0 or stars < 2:
		return
	var r := _row(led, id).duplicate()
	r[clampi(stars, 2, MAX) - 2] = int(r[clampi(stars, 2, MAX) - 2]) + n
	led[id] = r


## The best unit's stars in a stack of `total` (1 when none is starred, or the stack is empty).
static func best(led: Dictionary, id: String, total: int) -> int:
	if not on or total <= 0:
		return 1
	clamp_to(led, id, total)
	var r := _row(led, id)
	for i in range(MAX - 2, -1, -1):
		if int(r[i]) > 0:
			return i + 2
	return 1


## Takes the best unit's record out of the ledger and returns its stars (the caller takes the unit
## itself from the count, after).
static func take_best(led: Dictionary, id: String, total: int) -> int:
	var s := best(led, id, total)
	if s >= 2:
		var r := _row(led, id).duplicate()
		r[s - 2] = int(r[s - 2]) - 1
		led[id] = r
		clamp_to(led, id, total) # drops an emptied row
	return s


## Moves the records of the `n` best units from one ledger to another, best first (the caller
## moves the units). `total` is the stack's count before the move.
static func move_best(from: Dictionary, to: Dictionary, id: String, total: int, n: int) -> void:
	for i in mini(n, total):
		var s := take_best(from, id, total - i)
		if s < 2:
			break
		add(to, id, 1, s)


## Every record of one ledger added to another (a kid's armful into a basket).
static func merge(from: Dictionary, to: Dictionary) -> void:
	for id in from:
		var r := _row(from, str(id))
		for i in MAX - 1:
			add(to, str(id), int(r[i]), i + 2)


## "★★★★★ ×2 · ★★★ ×1" for a stack's starred units ("" when none is).
static func summary(led: Dictionary, id: String, total: int) -> String:
	if not on:
		return ""
	clamp_to(led, id, total)
	var r := _row(led, id)
	var parts: Array = []
	for i in range(MAX - 2, -1, -1):
		if int(r[i]) > 0:
			parts.append("%s ×%d" % [text(i + 2), int(r[i])])
	return " · ".join(parts)


# --- what shows on the animal -------------------------------------------------------------------

## Shows or hides every animal's stars at once (main.gd: hidden in a story scene, on the title and
## in the photo camera, like the name tags' gold star). The glow stays: it's part of the animal.
static func show_labels(tree: SceneTree, show: bool) -> void:
	if show == labels:
		return
	labels = show
	for n in tree.get_nodes_in_group("star_label"):
		(n as Node3D).visible = show


## The stars over an animal's head (a gold line of them, `height` metres up) and, for a five-star
## one, a light golden glow round its body `size` metres across: one additive, unshaded billboard,
## no light. Both are children of the animal, so whatever hides it hides them. Built again on each
## call; nothing at all while the stars are switched off.
static func badge(animal: Node3D, stars: int, height: float, size: float) -> void:
	var old := animal.get_node_or_null("StarBadge")
	if old:
		animal.remove_child(old)
		old.queue_free()
	if not on:
		return
	var root := Node3D.new()
	root.name = "StarBadge"
	animal.add_child(root)
	var word := Label3D.new()
	word.name = "Stars"
	word.text = text(stars)
	word.font_size = 40
	word.pixel_size = 0.0036
	word.outline_size = 10
	word.modulate = GOLD if stars >= 2 else Color(0.9, 0.88, 0.8)
	word.outline_modulate = Color(0.16, 0.1, 0.04, 0.9)
	word.visible = labels
	word.add_to_group("star_label")
	word.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	word.position.y = height
	word.visibility_range_end = LABEL_RANGE
	WorldLabel.tame(word)
	word.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(word)
	if stars < MAX:
		return
	var glow := MeshInstance3D.new()
	glow.name = "StarGlow"
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _halo()
	m.proximity_fade_enabled = true # it fades into the ground and the animal instead of being cut by them
	m.proximity_fade_distance = 0.6
	m.albedo_color = Color(GOLD.r, GOLD.g, GOLD.b, float(cfg().get("glow", 0.38)))
	q.material = m
	glow.mesh = q
	glow.position.y = size * 0.3
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.visibility_range_end = GLOW_RANGE
	root.add_child(glow)
	var tw := glow.create_tween().set_loops() # it breathes; stopped with the animal when it's culled
	tw.tween_property(glow, "scale", Vector3.ONE * 1.12, 1.4).set_trans(Tween.TRANS_SINE)
	tw.tween_property(glow, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_SINE)


## The coat's regrowth meter under an animal's stars (Alex, 2026-12-05): a small flat bar over a dark
## back, filling as the coat grows back and turning gold when it is full (shearable). `frac` is 0..1,
## `height` the metres up. One billboard each for the back and the fill, depth-tested, no shadow,
## shown only within METER_RANGE and hidden with the star labels (story scenes, title, photo camera).
## Called again to update; `remove_coat_meter` takes it away.
static func coat_meter(animal: Node3D, height: float, frac: float) -> void:
	frac = clampf(frac, 0.0, 1.0)
	var root := animal.get_node_or_null("CoatMeter") as Node3D
	if root == null:
		root = Node3D.new()
		root.name = "CoatMeter"
		root.visible = labels
		root.add_to_group("star_label")
		root.position.y = height
		animal.add_child(root)
		for part in ["Back", "Fill"]:
			var mi := MeshInstance3D.new()
			mi.name = part
			var q := QuadMesh.new()
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			m.billboard_keep_scale = true
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.render_priority = 1 if part == "Fill" else 0
			q.material = m
			mi.mesh = q
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = METER_RANGE
			mi.visibility_range_end_margin = 3.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			root.add_child(mi)
			if part == "Back":
				q.size = Vector2(METER_W + 0.04, METER_H + 0.04)
				m.albedo_color = Color(0.1, 0.07, 0.04, 0.75)
	root.position.y = height
	var fill := root.get_node("Fill") as MeshInstance3D
	var fq := fill.mesh as QuadMesh
	var w := maxf(0.001, METER_W * frac)
	fq.size = Vector2(w, METER_H)
	fq.center_offset = Vector3(-METER_W * 0.5 + w * 0.5, 0, 0)
	var fm := fq.material as StandardMaterial3D
	fm.albedo_color = Color(1.0, 0.82, 0.2, 1.0) if frac >= 1.0 else Color(0.78, 0.86, 0.95, 0.95)
	root.set_meta("frac", frac)


static func remove_coat_meter(animal: Node3D) -> void:
	var old := animal.get_node_or_null("CoatMeter")
	if old:
		animal.remove_child(old)
		old.queue_free()


## A soft round blob, bright in the middle and gone by the edge.
static func _halo() -> Texture2D:
	if _halo_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0.0)])
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_halo_tex = t
	return _halo_tex
