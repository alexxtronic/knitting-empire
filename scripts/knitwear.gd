extends Node
## Knitted hats and gloves for Nora (Alex, 2026-11-30: "Knits give powers to the player if he's
## wearing it"). Numbers and names in data/knitwear.json.
##
## Once Act 1's guided part is done the rocking chair has "Knit a hat…" and "Knit
## gloves…" (knit_rows()): plain wool, the knitting game for the quality, her needles' floor on top
## (main._finish_knit hands it to knitted()). They are hers: never in her bag, to a request, to Rosa
## or to the story's knit_done event.
##
## What she has is Game.flags["knitwear"] (kind -> [{"q", "colour", "trim"}], best first), what she
## wears Game.flags["knit_worn"] (kind -> {"q", "colour", "trim"}). A new one that's better than what
## she has on goes on at once. The wardrobe's menu puts the best on and takes it off
## (wardrobe_rows()).
##
## Powers (by the quality of what she wears; nothing worn, nothing changed):
##   hat     every energy cost is multiplied down, so her energy lasts longer (Game.energy_cost_mult)
##   gloves  hand work takes less time: shearing, combing, watering, planting, mulching, harvesting
##           (Game.work_time_mult, player.start_activity)
##   both    a little warmth out of doors (Game.knit_warmth, main.warmth_target())
##
## update(), every frame from main.gd, dresses her from the flags on whatever body she has now (the
## act skip gives her a new one), so loads, new games and checks need nothing more. The hat sits on
## her Head bone, a mitten on each hand bone: shapes built here from the sweater's knit tiles,
## STAND-INS until kiln models land. In first person the hat only casts its shadow.

const Data = preload("res://scripts/data.gd")
const KnitGame = preload("res://scripts/knit_game.gd")
const Stars = preload("res://scripts/stars.gd")
const Patterns = preload("res://scripts/patterns.gd")
const SHADER := preload("res://shaders/knitwear.gdshader")
const TEX := "res://assets/sweaters/textures/"
const HANDS := ["LeftHand", "RightHand"]

## Hats and gloves are out of the game for now (Alex, 2026-11-30: "The hats and gloves look really
## terrible. I think we can just take it out for now"). With this false there are no rows to knit or
## wear them, nothing shows on her and every power is neutral, whatever her save holds (the flags
## stay in the save, so turning it on brings her pieces back). They want real models first
## (docs/DIRECTION.md "Models still needed"). --only=knitwear turns it on for itself.
static var on := false

var main: Node
var data := {}
var _body: Node # the body the pieces are on now
var _nodes := {} # kind -> [Node3D]
var _look := {} # kind -> what's built ({"q", "colour", "trim"} as a string)


func _ready() -> void:
	name = "Knitwear"
	data = Data.load_json("knitwear")


func kinds() -> Array:
	return (data.get("kinds", {}) as Dictionary).keys()


func kind(k: String) -> Dictionary:
	var v: Variant = (data.get("kinds", {}) as Dictionary).get(k, {})
	return v if v is Dictionary else {}


func wool(k: String) -> int:
	return int(kind(k).get("wool", 2))


func owned(k: String) -> Array:
	var all: Variant = Game.flag("knitwear", {})
	var v: Variant = (all as Dictionary).get(k, []) if all is Dictionary else []
	return v if v is Array else []


## What she wears of this kind ({"q", "colour", "trim"}), or {}.
func worn(k: String) -> Dictionary:
	var all: Variant = Game.flag("knit_worn", {})
	var v: Variant = (all as Dictionary).get(k, {}) if all is Dictionary else {}
	return v if v is Dictionary and int((v as Dictionary).get("q", 0)) > 0 else {}


func best(k: String) -> Dictionary:
	var out := {}
	for it in owned(k):
		if it is Dictionary and int(it.get("q", 0)) > int(out.get("q", 0)):
			out = it
	return out


func name_of(k: String, it: Dictionary) -> String:
	return "%s %s" % [Stars.text(int(it.get("q", 1))), str(kind(k).get("name", k))]


# --- knitting ------------------------------------------------------------------------------------

## The chair's rows. Not before Act 1's guided part is done (Gran leaves just enough wool for the
## first sweater).
func knit_rows() -> Array:
	if not on or Game.flag("act1_done") != true:
		return []
	var rows := []
	for k in kinds():
		var d := kind(k)
		rows.append(main._act("knit_wear:" + str(k), "%s…  (%d lamb wool · %s)" % [str(d.get("label", k)), wool(k), str(d.get("what", ""))], Game.has_item("wool", wool(k))))
	return rows


func can_knit(k: String) -> bool:
	return on and not kind(k).is_empty() and Game.has_item("wool", wool(k))


## The knitting game is done: take the wool and keep the piece. Returns its quality, or 0.
func knitted(k: String, rarity: int) -> int:
	if not can_knit(k):
		main.hud.show_toast("You need %d lamb wool for %s." % [wool(k), str(kind(k).get("name", k))])
		return 0
	Game.take_item("wool", wool(k))
	var q := clampi(rarity, 1, 5)
	var d := kind(k)
	var it := {"q": q, "colour": str(d.get("colour", "#c0261d")), "trim": str(d.get("trim", "#f1e3c2"))}
	var mine := Patterns.pattern(Patterns.chosen()) # knitting her own pattern: its yarns
	if not mine.is_empty():
		var cols: Array = mine.get("colours", [])
		if cols.size() >= 2:
			it["colour"] = str(cols[0])
			it["trim"] = str(cols[1])
	var all: Dictionary = (Game.flag("knitwear", {}) as Dictionary).duplicate(true) if Game.flag("knitwear", {}) is Dictionary else {}
	var list: Array = (all.get(k, []) as Array).duplicate(true) if all.get(k, []) is Array else []
	list.append(it)
	list.sort_custom(func(a, b): return int(a.get("q", 0)) > int(b.get("q", 0)))
	while list.size() > int(data.get("keep", 8)):
		list.pop_back()
	all[k] = list
	Game.set_flag("knitwear", all)
	Game.knit_xp += 1
	Game.add_need("happiness", 10.0)
	var had := worn(k)
	if q > int(had.get("q", 0)):
		wear(k, it)
		main.hud.show_toast("%s! You put %s on: %s." % [_a(k, it), "it" if k == "hat" else "them", power_text(k, q)])
	else:
		main.hud.show_toast("%s, kept in the wardrobe. The %s you have on %s better." % [_a(k, it), str(d.get("name", k)), "is" if k == "hat" else "are"])
	return q


## "A ★★★ hat", "★★ gloves".
func _a(k: String, it: Dictionary) -> String:
	var what := name_of(k, it)
	if k != "hat":
		return what
	return ("An " if what.left(1) in ["A", "E", "I", "O", "U"] else "A ") + what


func wear(k: String, it: Dictionary) -> void:
	var all: Dictionary = (Game.flag("knit_worn", {}) as Dictionary).duplicate(true) if Game.flag("knit_worn", {}) is Dictionary else {}
	if it.is_empty():
		all.erase(k)
	else:
		all[k] = it.duplicate()
	Game.set_flag("knit_worn", all)


## The wardrobe's rows: put the best on, or take off what she wears.
func wardrobe_rows() -> Array:
	var rows := []
	if not on:
		return rows
	for k in kinds():
		var d := kind(k)
		var w := worn(k)
		if not w.is_empty():
			rows.append(main._act("off_knit:" + str(k), "Take off your %s" % str(d.get("name", k))))
		elif not best(k).is_empty():
			rows.append(main._act("wear_knit:" + str(k), "Put on your %s  (%s: %s)" % [str(d.get("name", k)), Game.stars(int(best(k).get("q", 1))), str(d.get("what", ""))]))
	return rows


## A row's action; true if it was one of ours.
func action(id: String) -> bool:
	if not on:
		return false
	if id.begins_with("wear_knit:"):
		var k := id.trim_prefix("wear_knit:")
		wear(k, best(k))
		main.hud.click("ui_open")
		return true
	if id.begins_with("off_knit:"):
		wear(id.trim_prefix("off_knit:"), {})
		main.hud.click("ui_open")
		return true
	return false


# --- powers --------------------------------------------------------------------------------------

func _by_quality(k: String, key: String, none: float) -> float:
	var w := worn(k)
	if w.is_empty():
		return none
	var list: Array = kind(k).get(key, [])
	var i := clampi(int(w.get("q", 1)), 1, 5) - 1
	return float(list[i]) if i < list.size() else none


## What the worn piece of `power` multiplies by (1 with nothing on).
func mult(power: String) -> float:
	var m := 1.0
	for k in kinds():
		if str(kind(k).get("power", "")) == power:
			m *= _by_quality(k, "by_quality", 1.0)
	return m


func warmth() -> float:
	var w := 0.0
	for k in kinds():
		w += _by_quality(k, "warmth", 0.0)
	return w


## "her energy lasts 25% longer" for a toast or a row.
func power_text(k: String, q: int) -> String:
	var list: Array = kind(k).get("by_quality", [])
	var m := float(list[clampi(q, 1, 5) - 1]) if list.size() >= 5 else 1.0
	if str(kind(k).get("power", "")) == "energy":
		return "everything tires you %d%% less" % int(round((1.0 - m) * 100.0))
	return "hand work is %d%% quicker" % int(round((1.0 - m) * 100.0))


# --- every frame -----------------------------------------------------------------------------------

func update() -> void:
	if not on: # out of the game for now: nothing on her and no power, whatever the save holds
		Game.energy_cost_mult = 1.0
		Game.work_time_mult = 1.0
		Game.knit_warmth = 0.0
		if not _nodes.is_empty() or not _look.is_empty():
			_clear()
		return
	Game.energy_cost_mult = mult("energy")
	Game.work_time_mult = mult("work")
	Game.work_activities = data.get("work", [])
	Game.knit_warmth = warmth()
	var body = main.player.body if main and main.player else null
	if body == null or body.skeleton == null:
		return
	if body != _body: # a new body (the act skip): everything is built again on it
		_clear()
		_boxes.clear()
		_body = body
	for k in kinds():
		var w := worn(k)
		var look := "" if w.is_empty() else "%d|%s|%s" % [int(w.get("q", 1)), str(w.get("colour", "")), str(w.get("trim", ""))]
		if look != str(_look.get(k, "")):
			_drop(k)
			if look != "":
				_build(k, w)
			_look[k] = look
	# she knits bare-handed: the mittens are off her hands while the needles are in them
	var knitting: bool = (main.knit != null and main.knit.active) or (main.player.busy and main.player.activity_text() == "Knitting")
	for n in _nodes.get("gloves", []):
		if is_instance_valid(n):
			(n as Node3D).visible = not knitting
	# from her own eyes the hat is only its shadow
	var fp: bool = main.fps != null and main.fps.active
	for n in _nodes.get("hat", []):
		if is_instance_valid(n):
			for mi in (n as Node).find_children("*", "MeshInstance3D", true, false):
				(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if fp else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _clear() -> void:
	for k in _nodes.keys():
		_drop(k)
	_look.clear()


func _drop(k: String) -> void:
	for n in _nodes.get(k, []):
		if is_instance_valid(n):
			n.queue_free()
	_nodes.erase(k)


func _wool(colour: Color, rib: bool, tiles: Vector2) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("wool", Vector3(colour.r, colour.g, colour.b))
	m.set_shader_parameter("tile", load(TEX + ("knit_rib.png" if rib else "knit_stockinette.png")))
	m.set_shader_parameter("tile_n", load(TEX + ("knit_rib_n.png" if rib else "knit_stockinette_n.png")))
	m.set_shader_parameter("tiles", tiles)
	return m


func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi


## The box round the part of her that follows one bone (her head with her hair, a hand), in that
## bone's own space: from the points of her body's meshes that are bound mostly to it. Measured once
## for each body. This is what fits the shapes to her, whatever way the bones' axes point.
var _boxes := {} # bone name -> AABB (bone space)

func _bone_box(bone: String) -> AABB:
	if _boxes.has(bone):
		return _boxes[bone]
	var box := AABB()
	var first := true
	# her body is the skinned mesh with the most points (not her eyes, her needles or her sweater)
	var biggest: MeshInstance3D = null
	var most := 0
	for mi in _body.find_children("*", "MeshInstance3D", true, false):
		var cand := mi as MeshInstance3D
		if cand.skin == null or cand.mesh == null or cand.name == "KnitSweater" or cand.get_parent() is BoneAttachment3D:
			continue
		var n := 0
		for si in cand.mesh.get_surface_count():
			n += cand.mesh.surface_get_array_len(si)
		if n > most:
			most = n
			biggest = cand
	for m3 in ([biggest] if biggest else []):
		var j := -1
		for b in m3.skin.get_bind_count():
			if str(m3.skin.get_bind_name(b)) == bone or (str(m3.skin.get_bind_name(b)) == "" and _body.skeleton.get_bone_name(m3.skin.get_bind_bone(b)) == bone):
				j = b
				break
		if j < 0:
			continue
		var bind: Transform3D = m3.skin.get_bind_pose(j)
		for si in m3.mesh.get_surface_count():
			var arr: Array = m3.mesh.surface_get_arrays(si)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var bones = arr[Mesh.ARRAY_BONES]
			var weights = arr[Mesh.ARRAY_WEIGHTS]
			if bones == null or weights == null or verts.is_empty():
				continue
			var per := int(bones.size() / verts.size())
			for vi in verts.size():
				var wsum := 0.0
				for c in per:
					if int(bones[vi * per + c]) == j:
						wsum += float(weights[vi * per + c])
				if wsum > 0.6:
					var pt: Vector3 = bind * verts[vi]
					if first:
						box = AABB(pt, Vector3.ZERO)
						first = false
					else:
						box = box.expand(pt)
	_boxes[bone] = box
	return box


func _build(k: String, w: Dictionary) -> void:
	var sk: Skeleton3D = _body.skeleton
	var colour := Color(str(w.get("colour", "#c0261d")))
	var trim := Color(str(w.get("trim", "#f1e3c2")))
	var fit: Dictionary = kind(k).get("fit", {})
	var made := []
	if k == "hat":
		var bi := sk.find_bone("Head")
		if bi < 0:
			return
		var att := BoneAttachment3D.new()
		att.name = "KnitHat"
		att.bone_name = "Head"
		sk.add_child(att)
		# her head and hair as a box standing upright (the skeleton's rest pose), so the hat is
		# level whatever way the Head bone's axes lie
		var rest: Transform3D = sk.get_bone_global_rest(bi)
		var head := rest * _bone_box("Head")
		if head.size.y <= 0.0:
			att.queue_free()
			return
		var rim := head.position.y + head.size.y * float(fit.get("rim", 0.6)) # how far up her head the band sits
		var top := head.end.y + head.size.y * float(fit.get("slack", 0.04))
		var rx := head.size.x * 0.5 * float(fit.get("ease", 1.07))
		var rz := head.size.z * 0.5 * float(fit.get("ease", 1.07))
		var hat := Node3D.new()
		hat.name = "Hat"
		att.add_child(hat)
		hat.transform = rest.affine_inverse() * Transform3D(Basis.IDENTITY, Vector3(head.get_center().x, rim, head.get_center().z))
		# a slouchy beanie over her hair: a dome, a turned-up rib band, a pom-pom
		var dome := SphereMesh.new()
		dome.radius = 1.0
		dome.height = 1.0
		dome.is_hemisphere = true
		dome.radial_segments = 28
		dome.rings = 10
		_mesh(hat, dome, _wool(colour, false, Vector2(22, 9)), Vector3.ZERO, Vector3(rx, top - rim, rz))
		var band := CylinderMesh.new()
		band.top_radius = 1.035
		band.bottom_radius = 1.02
		band.height = 1.0
		band.radial_segments = 28
		var band_h := head.size.y * 0.16
		_mesh(hat, band, _wool(trim, true, Vector2(18, 2)), Vector3(0, band_h * 0.2, 0), Vector3(rx, band_h, rz))
		var pom := SphereMesh.new()
		pom.radius = 1.0
		pom.height = 2.0
		pom.radial_segments = 14
		pom.rings = 8
		var pr := head.size.x * 0.17
		_mesh(hat, pom, _wool(trim, false, Vector2(8, 4)), Vector3(0, top - rim + pr * 0.55, 0), Vector3.ONE * pr)
		made.append(att)
	else:
		for bone in HANDS:
			var bi := sk.find_bone(bone)
			if bi < 0:
				continue
			var box := _bone_box(bone)
			if box.size.length() <= 0.0:
				continue
			var att := BoneAttachment3D.new()
			att.name = "KnitGlove" + bone
			att.bone_name = bone
			sk.add_child(att)
			# a mitten round the hand's own box (the bone's space), a rib cuff at the wrist end
			var ease := float(fit.get("ease", 1.22))
			var pouch := SphereMesh.new()
			pouch.radius = 1.0
			pouch.height = 2.0
			pouch.radial_segments = 18
			pouch.rings = 10
			var mit := _mesh(att, pouch, _wool(colour, false, Vector2(10, 6)), box.get_center(), box.size * 0.5 * ease * 1.12)
			mit.name = "Mitten"
			# the wrist is the end of the box nearest the bone's own origin, along its longest side
			var axis := box.size.max_axis_index()
			var dir := Vector3.ZERO
			dir[axis] = 1.0 if absf(box.end[axis]) < absf(box.position[axis]) else -1.0
			var wrist := box.get_center() + dir * box.size[axis] * 0.5
			var cuff := CylinderMesh.new()
			cuff.top_radius = 1.0
			cuff.bottom_radius = 1.0
			cuff.height = 1.0
			cuff.radial_segments = 16
			var others := [box.size[(axis + 1) % 3], box.size[(axis + 2) % 3]]
			var cr := float(others.max()) * 0.5 * 0.9
			var cm := _mesh(att, cuff, _wool(trim, true, Vector2(10, 2)), wrist - dir * box.size[axis] * 0.08)
			# the cylinder's own axis is Y: turn it along the hand
			var ybasis := Basis.IDENTITY
			if axis == 0:
				ybasis = Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1))
			elif axis == 2:
				ybasis = Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
			cm.transform = Transform3D(ybasis * Basis.from_scale(Vector3(cr, box.size[axis] * 0.32, cr)), cm.position)
			made.append(att)
	_nodes[k] = made
