extends Node3D
## One soil plot on the farm: plant → water → grow → harvest.

const Catalog = preload("res://scripts/catalog.gd")

const Data = preload("res://scripts/data.gd")
## Crops come from res://data/crops.json.
static var CROPS: Dictionary = Data.crops()
const DRY := Color(0.52, 0.36, 0.22)
const WET := Color(0.30, 0.20, 0.13)
## The plot model (art/world_assets/dirt_plot): a raised soil block with three furrows and a grass
## rim. Its tilled soil uses the material "Soil_plot", which gets darker while the plot is watered.
const MODEL := "res://assets/props/dirt_plot.glb"
const CROP_LIFT := 0.07 # crops stand on the furrows, which are higher than the old flat soil
## The crop models (art/world_assets/crops): crop_<id>_<stage>.glb, one per growth stage, sized to
## the plot with their plants on the furrows. Without one a crop falls back to simple shapes.
const CROP_MODEL := "res://assets/props/crop_%s_%d.glb"

var crop := ""
var growth := 0.0 # in-game hours of growth
## One watering keeps a crop growing for this many game hours (Alex, 2026-12-05); a dry bed doesn't grow.
const WATER_HOURS := 24.0
## The drop over a bed that needs water; main.gd hides them (story scene, title, photo camera).
static var show_drops := true
static var _drop_tex: ImageTexture
var water_left := 0.0 # game hours of water left in the soil
var watered: bool:
	get:
		return water_left > 0.0
	set(v):
		water_left = WATER_HOURS if v else 0.0
var _was_wet := false
var _drop: Sprite3D
var tilled := false # dug with the hoe (main.gd), so saved with its place; the shovel can remove it
var soil: MeshInstance3D
var crop_root: Node3D
var _stage := -2
var _bob := 0.0
## The model's soil surfaces, [MeshInstance3D, surface index], and their wet material.
var _soil_slots: Array = []
var _soil_wet: Material


func _ready() -> void:
	var inst := Catalog.model(MODEL, self)
	if inst:
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			for i in m.mesh.get_surface_count():
				var sm := m.mesh.surface_get_material(i)
				if sm and sm.resource_name == "Soil_plot":
					_soil_slots.append([m, i])
					if sm is BaseMaterial3D and _soil_wet == null:
						var wet := sm.duplicate() as BaseMaterial3D
						wet.albedo_color = Color(0.55, 0.5, 0.48) # damp earth
						wet.roughness = 0.6
						_soil_wet = wet
	if _soil_slots.is_empty():
		soil = Catalog.box(self, Vector3(1.0, 0.1, 1.0), Vector3(0, 0.03, 0), DRY)
		for i in 3:
			Catalog.box(self, Vector3(0.9, 0.025, 0.08), Vector3(0, 0.085, -0.3 + i * 0.3), DRY.darkened(0.15))
	var lift := Node3D.new()
	lift.position.y = CROP_LIFT if soil == null else 0.0
	add_child(lift)
	crop_root = Node3D.new()
	lift.add_child(crop_root)
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.0, 0.5, 1.0)
	cs.shape = bs
	cs.position.y = 0.25
	body.add_child(cs)
	body.set_meta("target", self)
	add_child(body)
	_drop = Sprite3D.new()
	_drop.texture = _drop_texture()
	_drop.pixel_size = 0.0045
	_drop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_drop.shaded = false
	_drop.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_drop.position = Vector3(0, 1.05, 0)
	_drop.visible = false
	add_child(_drop)
	refresh()


func display_name() -> String:
	if crop == "":
		return "Soil Plot"
	return CROPS[crop]["name"]


func hours_needed() -> float:
	return CROPS[crop]["hours"] if crop != "" else 1.0


func progress() -> float:
	return clampf(growth / hours_needed(), 0.0, 1.0) if crop != "" else 0.0


func is_ready() -> bool:
	return crop != "" and growth >= hours_needed()


func stage() -> int:
	if crop == "":
		return -1
	var p := progress()
	if p >= 1.0:
		return 3
	if p >= 0.66:
		return 2
	if p >= 0.33:
		return 1
	return 0


func plant(c: String) -> void:
	crop = c
	growth = 0.0
	refresh()


func water() -> void:
	watered = true
	refresh()


func clear_crop() -> void:
	crop = ""
	growth = 0.0
	refresh()


func on_new_day() -> void:
	if crop != "" and watered and not is_ready():
		var night := minf(8.0, water_left) # crops keep growing overnight while the water lasts
		growth += night
		water_left -= night
	refresh()


## A blue water drop, drawn once (no art file needed).
static func _drop_texture() -> ImageTexture:
	if _drop_tex != null:
		return _drop_tex
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var fx := (x - 31.5) / 20.0
			var fy := (y - 38.0) / 20.0
			var inside := false
			if fy >= 0.0:
				inside = fx * fx + fy * fy <= 1.0 # round belly
			else:
				inside = absf(fx) <= 1.0 * (1.0 + fy / 1.9) and fy > -1.9 # point on top
			if inside:
				var shine := 1.0 if (fx + 0.45) * (fx + 0.45) + (fy - 0.15) * (fy - 0.15) < 0.06 else 0.0
				img.set_pixel(x, y, Color(0.25 + 0.5 * shine, 0.6 + 0.3 * shine, 0.95, 0.95))
			elif fy >= 0.0 and fx * fx + fy * fy <= 1.2:
				img.set_pixel(x, y, Color(0.08, 0.25, 0.5, 0.9)) # dark rim
	_drop_tex = ImageTexture.create_from_image(img)
	return _drop_tex


func needs_water() -> bool:
	return crop != "" and not is_ready() and not watered


func _process(delta: float) -> void:
	if crop != "" and watered and not is_ready() and Game.time_running:
		var dh := delta / Game.hour_seconds()
		growth += dh
		water_left = maxf(0.0, water_left - dh)
	if stage() != _stage or watered != _was_wet:
		refresh()
	if _drop != null:
		_drop.visible = show_drops and needs_water()
		if _drop.visible:
			_drop.position.y = 1.05 + 0.04 * sin(Time.get_ticks_msec() / 400.0)
	if is_ready():
		_bob += delta
		crop_root.position.y = 0.02 * sin(_bob * 3.0)


## The model for a crop at a stage: [path, scale, may be turned round], or [] for the plain shapes.
## A crop with a model for each stage (turnip, pumpkin) uses its own. The eight crops from Alex's
## Tripo sheet (art/world_assets/crops/tripo_crops.py, 2026-12-02) have only the ripe plant: they
## sprout as the turnip's seedlings and young leaves, then stand at PART_GROWN of their size, then whole.
const PART_GROWN := 0.62
static func crop_model_for(id: String, at_stage: int) -> Array:
	if at_stage < 0 or id == "":
		return []
	if ResourceLoader.exists(CROP_MODEL % [id, at_stage]):
		return [CROP_MODEL % [id, at_stage], 1.0, ResourceLoader.exists(CROP_MODEL % [id, 0])]
	if not ResourceLoader.exists(CROP_MODEL % [id, 3]):
		return []
	if at_stage <= 1:
		return [CROP_MODEL % ["turnip", at_stage], 1.0, true] if ResourceLoader.exists(CROP_MODEL % ["turnip", at_stage]) else []
	return [CROP_MODEL % [id, 3], PART_GROWN, false]


func refresh() -> void:
	_stage = stage()
	_was_wet = watered
	if soil:
		soil.material_override = Catalog.mat(WET if watered else DRY)
	for slot in _soil_slots:
		(slot[0] as MeshInstance3D).set_surface_override_material(int(slot[1]), _soil_wet if watered else null)
	for c in crop_root.get_children():
		c.queue_free()
	crop_root.position.y = 0
	var found := crop_model_for(crop, _stage)
	if not found.is_empty():
		var inst := Catalog.model(str(found[0]), crop_root)
		if inst:
			inst.name = "CropModel"
			inst.scale = Vector3.ONE * float(found[1])
			# half the plots turn their crop round, so a field of them doesn't repeat exactly (not a
			# Tripo crop: those are made to be seen from the front and their backs are plain)
			if bool(found[2]) and int(absf(position.x * 3.1 + position.z * 1.7)) % 2 == 1:
				inst.rotation.y = PI
			if _stage == 3:
				Catalog.glow(Catalog.ball(crop_root, 0.05, Vector3(0, 0.85, 0), Color(1.0, 0.9, 0.4)), Color(1.0, 0.9, 0.4), 3.0)
			return
	var leaf := Catalog.LEAF
	match _stage:
		0:
			for o in [Vector3(-0.08, 0.12, 0), Vector3(0.08, 0.12, 0.02)]:
				Catalog.ball(crop_root, 0.05, o, leaf.lightened(0.15))
		1:
			for i in 4:
				var a := i * TAU / 4.0
				Catalog.ball(crop_root, 0.09, Vector3(cos(a) * 0.08, 0.17, sin(a) * 0.08), leaf, Vector3(1, 0.6, 1))
		2, 3:
			var ripe := _stage == 3
			if crop == "turnip":
				var bulb := Color(0.92, 0.88, 0.95) if ripe else Color(0.85, 0.85, 0.8)
				Catalog.ball(crop_root, 0.16 if ripe else 0.1, Vector3(0, 0.15, 0), bulb, Vector3(1, 0.9, 1))
				Catalog.ball(crop_root, 0.1 if ripe else 0.06, Vector3(0, 0.22, 0), Color(0.6, 0.25, 0.55), Vector3(1, 0.6, 1))
				for i in 5:
					var a := i * TAU / 5.0
					Catalog.box(crop_root, Vector3(0.06, 0.32, 0.02), Vector3(cos(a) * 0.06, 0.42, sin(a) * 0.06), leaf, Vector3(cos(a) * 25, -rad_to_deg(a), sin(a) * 25))
			else:
				var pc := Color(0.95, 0.52, 0.12) if ripe else Color(0.6, 0.7, 0.3)
				var s := 0.32 if ripe else 0.18
				Catalog.ball(crop_root, s, Vector3(0, s * 0.7, 0), pc, Vector3(1, 0.75, 1))
				Catalog.cyl(crop_root, 0.025, 0.035, 0.12, Vector3(0, s * 1.4 + 0.04, 0), Color(0.35, 0.3, 0.12))
				Catalog.ball(crop_root, 0.12, Vector3(0.3, 0.12, 0.2), leaf, Vector3(1.4, 0.4, 1.0))
				Catalog.ball(crop_root, 0.12, Vector3(-0.25, 0.1, -0.25), leaf, Vector3(1.2, 0.4, 1.3))
			if ripe:
				Catalog.glow(Catalog.ball(crop_root, 0.05, Vector3(0, 0.85, 0), Color(1.0, 0.9, 0.4)), Color(1.0, 0.9, 0.4), 3.0)


func to_dict() -> Dictionary:
	var d := {"crop": crop, "growth": growth, "watered": watered, "water_left": water_left}
	if tilled:
		d["tilled"] = [position.x, position.z]
	return d


func from_dict(d: Dictionary) -> void:
	crop = str(d.get("crop", ""))
	growth = float(d.get("growth", 0.0))
	if d.has("water_left"):
		water_left = float(d["water_left"])
	else:
		watered = bool(d.get("watered", false)) # a save from before: a day's water
	refresh()
