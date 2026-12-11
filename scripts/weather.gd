extends Node
## The weather (Alex, 2026-11-30: "It should also rain randomly at times, some sort of weather system
## would be nice", and winter for Act 2 with "snow effects, like covering everything in snow and
## snowfall"). Numbers in data/weather.json.
##
## What the sky is doing is still Game.flags["weather"]: "clear", "rain", and now "snow". Until
## Act 1's guided part is done the story sets it (@weather); after that this script does, from the
## day's number: at(day, hour, season) gives the same weather for the same day and hour every time,
## so a save and a load agree. A day has a wet spell or two, or none; in winter they are snow.
## A story scene, the title and a hold (god mode's weather buttons, a check) leave the flag alone.
##
## Winter is Game.season_name() == "Winter": the calendar's, or the act's own (Act 2 is winter from
## start to finish, `act_seasons`). While it's winter snow lies: `cover` eases to 1 and is handed to
## every shader as the global `snow_cover` (shaders/snow.gdshaderinc: the ground, the lands, the
## grass, the leaves and roofs read it themselves), and every other outdoor mesh with a plain
## material gets shaders/snow_overlay.gdshader as its material_overlay (tag(), a few at a time).
## Indoors nothing is touched: a walk-in building gives only its roof, her furniture only what
## stands outside. Characters and animals are never snowed on.
##
## `snowfall` (0..1) eases with the "snow" flag: flakes fall round the camera, and main.gd greys the
## sky by it as it does for rain.

const Data = preload("res://scripts/data.gd")
const Town = preload("res://scripts/town.gd")
const OVERLAY := preload("res://shaders/snow_overlay.gdshader")
const FROST := preload("res://shaders/frost_overlay.gdshader")
const FROST_LEAF := preload("res://shaders/frost_leaf.gdshader")
## Leafy things that get frost (frost_overlay.gdshader) instead of a lid of snow, by kind or
## piece id (Alex, 2026-12-05: snow on the bushes looked like paper).
const FROST_KINDS := ["bush", "hedge", "shrub", "berry", "arborvitae", "red_shrub", "hydrangea", "rose", "mallow", "hollyhock", "sunflower", "boxwood", "topiary", "plant"]
## Custom shaders that don't move their points or draw snow themselves: fine under the overlay.
const STILL_SHADERS := ["res://shaders/woolcore.gdshader", "res://shaders/paving.gdshader", "res://shaders/cobble_painted.gdshader"]

static var on := true # off in the autotest but for --only=weather, so its days stay as they were

var main: Node
var cover := 0.0 # snow lying, 0..1
var snowfall := 0.0 # flakes in the air, 0..1
var hold := "" # "clear", "rain" or "snow": the weather is held (god mode, a check); "" lets it run
var hold_cover := -1.0 # a check holds the snow's cover (0..1), -1 lets the season decide
var data := {}
var _flakes: CPUParticles3D
var _mat: ShaderMaterial
var _frost: ShaderMaterial
var _tagged: Array = [] # weak refs to the meshes wearing the overlay
var _leaf_passes := {} # leaf material -> the frost pass laid as its next_pass (cut-out leaf cards)
var _t := 0.0
var _tag_t := 0.0
var _watered := -1.0


func _ready() -> void:
	name = "Weather"
	data = Data.load_json("weather")
	_mat = ShaderMaterial.new()
	_mat.shader = OVERLAY
	_frost = ShaderMaterial.new()
	_frost.shader = FROST
	_flakes = CPUParticles3D.new()
	_flakes.name = "Snowfall"
	_flakes.amount = int(data.get("flakes", 900))
	_flakes.lifetime = 7.0
	_flakes.preprocess = 4.0
	_flakes.local_coords = false
	_flakes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_flakes.emission_box_extents = Vector3(18, 0.5, 18)
	_flakes.direction = Vector3(0.18, -1, 0.08)
	_flakes.spread = 14.0
	_flakes.initial_velocity_min = 1.3
	_flakes.initial_velocity_max = 2.2
	_flakes.gravity = Vector3(0.25, -0.15, 0.1)
	_flakes.scale_amount_min = 0.6
	_flakes.scale_amount_max = 1.5
	var flake := QuadMesh.new()
	flake.size = Vector2(0.11, 0.11)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	var dot := GradientTexture2D.new()
	dot.gradient = g
	dot.width = 16
	dot.height = 16
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fm.billboard_keep_scale = true
	fm.albedo_texture = dot
	fm.albedo_color = Color(0.97, 0.98, 1.0, 0.85)
	flake.material = fm
	_flakes.mesh = flake
	_flakes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flakes.emitting = false
	add_child(_flakes)
	var sf: Array = data.get("snow_free", [0, 0, 0, 0])
	RenderingServer.global_shader_parameter_set("snow_free", Vector4(float(sf[0]), float(sf[1]), float(sf[2]), float(sf[3])))
	RenderingServer.global_shader_parameter_set("snow_cover", 0.0)


# --- what the weather is ---------------------------------------------------------------------------

## The season an act fixes ("" when it leaves the calendar alone): Game.season_name() asks.
static func act_season(act: int) -> String:
	var m: Variant = Data.load_json("weather").get("act_seasons", {})
	return str((m as Dictionary).get(str(act), "")) if m is Dictionary else ""


static func winter() -> bool:
	return Game.season_name() == "Winter"


## The day's wet spells as [start hour, end hour] pairs, the same for the same day every time.
static func spells(day: int, season: String) -> Array:
	var d := Data.load_json("weather")
	var chance: Dictionary = d.get("chance", {})
	if Game.flags.get("winter_eased", false) == true: # the Spirit of Winter keeps his storms on the peaks (winter_spirit.gd)
		chance = chance.duplicate()
		chance.merge(d.get("eased_chance", {}), true)
	var hours: Array = d.get("hours", [2.0, 5.0])
	var rng := RandomNumberGenerator.new()
	rng.seed = 7919 * day + 104729
	var out := []
	if rng.randf() < float(chance.get(season, 0.3)):
		var a := rng.randf_range(float(d.get("from", 5.0)), float(d.get("to", 20.0)))
		out.append([a, minf(24.0, a + rng.randf_range(float(hours[0]), float(hours[1])))])
		if rng.randf() < float(d.get("second", 0.25)):
			var b := rng.randf_range(float(d.get("from", 5.0)), float(d.get("to", 20.0)))
			out.append([b, minf(24.0, b + rng.randf_range(float(hours[0]), float(hours[1]) * 0.6))])
	return out


## "clear", "rain" or "snow" at this day and hour.
static func at(day: int, hour: float, season: String) -> String:
	for s in spells(day, season):
		if hour >= float(s[0]) and hour < float(s[1]):
			return "snow" if season == "Winter" else "rain"
	return "clear"


## The next wet spell today after this hour ([start, end]), or [] (for a forecast line).
static func next_spell(day: int, hour: float, season: String) -> Array:
	var best := []
	for s in spells(day, season):
		if float(s[1]) > hour and (best.is_empty() or float(s[0]) < float(best[0])):
			best = s
	return best


## Act 2's first snow is a cutscene (first_snow.gd, the town revival): while that module is on and it
## hasn't played, no snow falls or lies on the town, whatever the season says.
func first_snow_waits() -> bool:
	if main == null or not bool(main.module_on.get("first_snow", false)) or Game.act > 2:
		return false # Act 1 too: a long Act 1 reaches the calendar's winter, and snow has never fallen here yet
	return Game.flag("first_snow_seen") != true and not Game.flags.has("winter_storm_seen")


## Whether the script is driving the flag now.
func running() -> bool:
	if not on or main == null or hold != "":
		return false
	if Game.flag("act1_done") != true: # the guided opening sets its own weather (act1.scene)
		return false
	return not main.story.is_playing() and not main.title_on


func _process(delta: float) -> void:
	if main == null:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 1.0
		if hold != "":
			if str(Game.flag("weather", "clear")) != hold:
				Game.set_flag("weather", hold)
		elif running():
			var want := at(Game.day, Game.hour, Game.season_name())
			if want == "snow" and first_snow_waits():
				want = "clear"
			if str(Game.flag("weather", "clear")) != want:
				Game.set_flag("weather", want)
		_water_beds()
	var now := str(Game.flag("weather", "clear"))
	snowfall = move_toward(snowfall, 1.0 if now == "snow" and not main.title_on else 0.0, delta * 0.5)
	var lie := hold_cover if hold_cover >= 0.0 else (1.0 if winter() and not main.title_on and not first_snow_waits() else 0.0)
	var secs := maxf(0.1, float(data.get("cover_secs", 5.0)))
	cover = move_toward(cover, lie, delta / secs)
	RenderingServer.global_shader_parameter_set("snow_cover", cover)
	# the flakes fall round where the camera looks
	_flakes.emitting = snowfall > 0.3 and not indoors_at(main.cam_target) # none falls through her roof
	if _flakes.emitting and main.cam:
		var c: Vector3 = main.cam_target
		_flakes.global_position = Vector3(c.x, 9.0, c.z)
	# the overlay on the world's own things
	if cover > 0.001:
		_tag_t -= delta
		if _tag_t <= 0.0:
			_tag_t = 2.5
			tag()
	elif not _tagged.is_empty():
		untag()


## Puts the snow straight to where the season has it (a load, a new game, a check).
func snap() -> void:
	cover = hold_cover if hold_cover >= 0.0 else (1.0 if winter() and not first_snow_waits() else 0.0)
	snowfall = 1.0 if str(Game.flag("weather", "clear")) == "snow" else 0.0
	RenderingServer.global_shader_parameter_set("snow_cover", cover)
	_tag_t = 0.0


## Rain waters her beds for her (once per spell is enough: every bed that's planted).
func _water_beds() -> void:
	if not bool(data.get("rain_waters", true)) or str(Game.flag("weather", "clear")) != "rain":
		return
	if main.has_method("rain_on_beds"):
		main.rain_on_beds()


# --- snow on things --------------------------------------------------------------------------------

## The outdoor things that get the overlay: [node, the whole subtree?]. A walk-in building gives
## only its roof (its floor and furnishings are indoors).
func _roots() -> Array:
	var out := []
	if main.get("nature") != null and main.nature is Node:
		out.append(main.nature)
	if main.get("decor_root") != null and main.decor_root is Node:
		out.append(main.decor_root)
	for r in main.roofs:
		if r is Dictionary and is_instance_valid(r.get("node")):
			out.append(r["node"])
	for b in Town.built:
		if not is_instance_valid(b):
			continue
		if b.has_meta("walk_in") or b.find_child("roof", true, false) != null:
			for part in b.find_children("roof*", "", true, false):
				out.append(part)
			if not b.has_meta("walk_in"):
				for part in b.get_children():
					if not str(part.name).begins_with("roof") and str(part.name) != "base" and str(part.name) != "interior" and not str(part.name).begins_with("loft"):
						out.append(part)
		else:
			out.append(b)
	var tg = main.get("towngrowth")
	for f in main.furniture:
		if not is_instance_valid(f):
			continue
		if tg != null and tg.is_company(f): # a company of hers: its roof only, like the town's walk-in shops
			for part in f.find_children("roof*", "", true, false):
				out.append(part)
			continue
		if not _indoors(f.global_position):
			out.append(f)
	if main.has_method("snow_roots"):
		out.append_array(main.snow_roots())
	return out


## Under a roof for the weather's sake: her house, a room she built, a company, and (Alex, 2026-12-05,
## rain fell in her house in first person) a walk-in shop, the café, the barn and Marcus's house. The
## flakes and the raindrops both ask it.
func indoors_at(p: Vector3) -> bool:
	if _indoors(p) or main.building_at(p):
		return true
	var sb = main.get("suburb")
	return sb != null and sb.walk_in != null and sb.walk_in.inside


func _indoors(p: Vector3) -> bool:
	if main.interior_rect().grow(0.2).has_point(Vector2(p.x, p.z)):
		return true
	var tg = main.get("towngrowth")
	if tg != null and tg.inside_at(p): # in a company of hers (town_growth.gd)
		return true
	var b = main.get("builder")
	return b != null and b.has_method("indoors") and b.indoors(Vector2(p.x, p.z))


## Lays the overlay on the outdoor meshes that suit it. A second draw of 1,400 small meshes cost
## about 15 ms a frame at Ultra (measured 2026-11-30), so single meshes only wear it within NEAR
## metres of where the camera looks and lose it past FAR; a batch of scenery (the rocks, hedges, fences
## and posts: a MultiMesh) counts from 30 m nearer, and flowers and tufts never wear it. The list of candidates is gathered now and
## then; who is near is looked at every couple of seconds.
const SMALL_KINDS := ["flowers", "tuft", "clover", "grass", "reed", "fern", "lily", "leaf", "toadstool", "cattail"]
const NEAR := 42.0
const FAR := 52.0

var _candidates: Array = [] # weak refs to every mesh that could wear it
var _gather_t := 0.0


func tag() -> void:
	if main.get("gfx") != null and int(main.gfx) <= 0:
		return # Low: the ground, the leaves and the roofs only
	_gather_t -= 1.0
	if _gather_t <= 0.0 or _candidates.is_empty():
		_gather_t = 6.0 # every sixth look (about fifteen seconds)
		_candidates.clear()
		var seen := {}
		for root in _roots():
			if not is_instance_valid(root):
				continue
			var nodes: Array = [root] if root is GeometryInstance3D else []
			nodes.append_array((root as Node).find_children("*", "GeometryInstance3D", true, false))
			for n in nodes:
				if _plain(n):
					_candidates.append(weakref(n))
					seen[n.get_instance_id()] = true
		# what was snowed on and is out of doors no longer (carried inside, a room built round it)
		for w in _tagged:
			var was = (w as WeakRef).get_ref()
			if was != null and is_instance_valid(was) and not seen.has(was.get_instance_id()):
				if (was as GeometryInstance3D).material_overlay in [_mat, _frost]:
					(was as GeometryInstance3D).material_overlay = null
				was.remove_meta("snowed")
	var at: Vector3 = main.cam_target
	var still := []
	for w in _candidates:
		var n = (w as WeakRef).get_ref()
		if n == null or not is_instance_valid(n):
			continue
		still.append(w)
		var g := n as GeometryInstance3D
		var c: Vector3 = g.global_position
		if g is MultiMeshInstance3D: # a batch of scenery: where its middle is
			c = g.global_transform * g.get_aabb().get_center()
		var d := Vector2(c.x - at.x, c.z - at.z).length() - (30.0 if g is MultiMeshInstance3D else 0.0)
		if n.has_meta("snowed"):
			if d > FAR and g.material_overlay in [_mat, _frost]:
				g.material_overlay = null
				n.remove_meta("snowed")
			elif d <= FAR and g.material_overlay == null and not n.has_meta("leafy"):
				g.material_overlay = _overlay_for(g) # something else borrowed the overlay and gave it back (the world editor's ghost)
		elif d < NEAR and g.material_overlay == null:
			var ov := _overlay_for(g)
			if ov == _frost and _frost_leaves(g):
				n.set_meta("leafy", true) # frosted through its own materials, never the overlay
			else:
				g.material_overlay = ov
			n.set_meta("snowed", true)
			_tagged.append(w)
	_candidates = still
	_tagged = _tagged.filter(func(w): return (w as WeakRef).get_ref() != null and (w as WeakRef).get_ref().has_meta("snowed"))


func untag() -> void:
	_drop_leaf_passes()
	for w in _tagged:
		var n = (w as WeakRef).get_ref()
		if n != null and is_instance_valid(n):
			if (n as GeometryInstance3D).material_overlay in [_mat, _frost]:
				(n as GeometryInstance3D).material_overlay = null
			n.remove_meta("snowed")
			n.remove_meta("leafy")
	_tagged.clear()
	_candidates.clear()


## A mesh the overlay suits: a mesh or a MultiMesh with a built-in material (custom shaders sway or
## glow or draw snow themselves), not skinned, not see-through, not a sprite or particles.
## Frost for a leafy thing, snow for the rest.
func _overlay_for(g: Node) -> ShaderMaterial:
	var names := [str(g.name).to_lower()]
	var p: Node = g
	for i in 4:
		if p == null:
			break
		if p.has_meta("item_id"):
			names.append(str(p.get_meta("item_id")).to_lower())
		names.append(str(p.name).to_lower())
		p = p.get_parent()
	for nm in names:
		for k in FROST_KINDS:
			if k in nm:
				return _frost
	return _mat


## A material_overlay covers every triangle of a mesh, the transparent corners of its cut-out leaf
## cards too: on a bush that was big flat sheets of white round it (Alex, 2026-12-05). So a mesh with
## cut-out surfaces is frosted through its materials instead: each cut-out leaf material gets
## frost_leaf.gdshader as its next_pass, with its own picture and cut-out, so the frost keeps the leaf's
## shape, and its opaque surfaces get the plain frost. True when it did.
func _frost_leaves(g: GeometryInstance3D) -> bool:
	var mesh: Mesh = null
	if g is MeshInstance3D:
		mesh = (g as MeshInstance3D).mesh
	elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
		mesh = (g as MultiMeshInstance3D).multimesh.mesh
	if mesh == null:
		return false
	var cut := false
	for i in mesh.get_surface_count():
		var bm := mesh.surface_get_material(i) as BaseMaterial3D
		if bm != null and bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			cut = true
	if not cut:
		return false
	for i in mesh.get_surface_count():
		var bm := mesh.surface_get_material(i) as BaseMaterial3D
		if bm == null or _leaf_passes.has(bm) or bm.next_pass != null:
			continue
		if bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
			continue # the plain core inside a bush: leaves hide it, a frost shell on it showed as a ghost body
		elif bm.albedo_texture != null:
			var sm := ShaderMaterial.new()
			sm.shader = FROST_LEAF
			sm.set_shader_parameter("albedo_tex", bm.albedo_texture)
			sm.set_shader_parameter("cutoff", bm.alpha_scissor_threshold)
			bm.next_pass = sm
		else:
			continue
		_leaf_passes[bm] = bm.next_pass
	return true


func _drop_leaf_passes() -> void:
	for bm in _leaf_passes:
		if is_instance_valid(bm) and (bm as BaseMaterial3D).next_pass == _leaf_passes[bm]:
			(bm as BaseMaterial3D).next_pass = null
	_leaf_passes.clear()


func _plain(n: Node) -> bool:
	var mesh: Mesh = null
	if n is MeshInstance3D:
		if (n as MeshInstance3D).skin != null or n.get_parent() is Skeleton3D or n.get_parent() is BoneAttachment3D:
			return false
		mesh = (n as MeshInstance3D).mesh
	elif n is MultiMeshInstance3D:
		var kind := str(n.name).get_slice("-", 1) if "-" in str(n.name).left(12) else str(n.name)
		for small in SMALL_KINDS: # flowers and tufts: thousands of little leaves, and the snow wouldn't show
			if kind.begins_with(small):
				return false
		var mm := (n as MultiMeshInstance3D).multimesh
		mesh = mm.mesh if mm else null
	if mesh == null or mesh.get_surface_count() == 0:
		return false
	var mat: Material = (n as GeometryInstance3D).material_override
	if mat == null and n is MeshInstance3D:
		mat = (n as MeshInstance3D).get_active_material(0)
	if mat == null:
		mat = mesh.surface_get_material(0)
	if mat is ShaderMaterial: # the felt and paving shaders stand still, so the overlay sits true on them
		var sh := (mat as ShaderMaterial).shader
		return sh != null and sh.resource_path in STILL_SHADERS
	if not (mat is BaseMaterial3D):
		return false
	var bm := mat as BaseMaterial3D
	return bm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED and bm.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED


## How many meshes wear the overlay now (for the check).
func snowed() -> int:
	var n := 0
	for w in _tagged:
		if (w as WeakRef).get_ref() != null:
			n += 1
	return n


## What wears the overlay, counted by the thing it belongs to (for the check's log).
func breakdown() -> Dictionary:
	var out := {}
	for w in _tagged:
		var n = (w as WeakRef).get_ref()
		if n == null:
			continue
		var top: Node = n
		while top.get_parent() != null and top.get_parent() != main and top.get_parent().get_parent() != main:
			top = top.get_parent()
		var key := "%s/%s" % [str(top.get_parent().name) if top.get_parent() else "", str(top.name).rstrip("0123456789@")]
		out[key] = int(out.get(key, 0)) + 1
	return out
