extends Control
## The finished-knit reveal (Alex, 2026-12-03: "after you're done knitting, a little satisfying
## completion sound plays ... better sweaters get better sounds, and then it will show the sweater on
## a floating screen with the name of the sweater and details about its status ... and the player can
## click on it and turn it to look at it", and "the user can choose to either wear it or put it in
## their storage"). main._finish_knit() calls show_sweater() for a sweater Nora knitted herself (not a
## hired granny's, not a scarf or hat): the tier's chime (data/knit.json "reveal" "sound", on the SFX
## bus), and a panel over the game with the sweater itself in 3D in its own little world (a
## SubViewport), turning slowly; a drag turns it, the wheel looks closer. Its name, tier in the tier's
## colour, stars, yarn and what it sells for (sweater_sale.fair). "Wear it" puts it on (Game.wear);
## "Put it in storage", Close, Esc, Enter and Space leave it in her wardrobe; "List it on Nora's Knits"
## (once she owns a computer, Alex 2026-12-07) puts it on her shop at a price she sets (online_store.gd). The clock waits while it's
## open. Better tiers get a soft glow (from "glow_from") and sparkles (from "sparkle_from") in the
## tier's colour. Every line and number is a draft in data/knit.json "reveal".

const Data = preload("res://scripts/data.gd")
const Tiers = preload("res://scripts/tiers.gd")
const Sweaters = preload("res://scripts/sweaters.gd")
const WardrobeView = preload("res://scripts/wardrobe_view.gd")

const GOLD := Color(0.95, 0.80, 0.46)
const TEXT := Color(0.97, 0.93, 0.85)
const DIM := Color(0.78, 0.72, 0.62)
const VIEW := 400 # the sweater's square, in pixels
const CAM_FAR := 1.55
const CAM_NEAR := 0.85

signal closed(worn: bool)

var main: Node
var active := false
var design := ""
var tier := "common"
var stars := 1
var price := 0
var yaw := 0.0 # the sweater's turn, radians (the checks read it)
var pitch := 0.0
var cam_dist := CAM_FAR
var sound_played := "" # the last chime's name (the checks read it)
var _cfg: Dictionary = {}
var _clock_was := true
var _dragging := false
var _idle := 0.0 # seconds since the last drag: it turns by itself after a moment
var _age := 0.0

var _panel: PanelContainer
var _title: Label
var _name: Label
var _tier: Label
var _stars: Label
var _yarn: Label
var _price: Label
var _note: Label
var _wear_btn: Button
var _store_btn: Button
var _list_btn: Button
var _index := -1 # the sweater in her bag it shows, or -1 (a sweater put by for someone)
var _box: SubViewportContainer
var _vp: SubViewport
var _cam: Camera3D
var _pivot: Node3D
var _sweater: MeshInstance3D
var _glow: TextureRect
var _sparks: CPUParticles2D


func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Data.load_json("knit").get("reveal", {})
	return _cfg


func _line(key: String, fallback: String) -> String:
	return str(cfg().get(key, fallback))


func setup(m: Node) -> void:
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_panel = PanelContainer.new()
	add_child(_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 22)
	_panel.add_child(h)
	# the sweater, with its glow and sparkles behind and round it
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(VIEW, VIEW)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(stage)
	_glow = TextureRect.new()
	_glow.texture = _soft_dot(256)
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_glow)
	_box = SubViewportContainer.new()
	_box.stretch = true
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_STOP
	_box.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_box.gui_input.connect(_on_view_input)
	stage.add_child(_box)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.size = Vector2i(VIEW, VIEW)
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_box.add_child(_vp)
	_build_world()
	_sparks = CPUParticles2D.new()
	_sparks.position = Vector2(VIEW, VIEW) * 0.5
	_sparks.amount = 28
	_sparks.lifetime = 1.6
	_sparks.texture = _soft_dot(32)
	_sparks.emission_shape = CPUParticles2D.EMISSION_SHAPE_RING
	_sparks.emission_ring_radius = VIEW * 0.42
	_sparks.emission_ring_inner_radius = VIEW * 0.26
	_sparks.direction = Vector2(0, -1)
	_sparks.spread = 30.0
	_sparks.gravity = Vector2.ZERO
	_sparks.initial_velocity_min = 8.0
	_sparks.initial_velocity_max = 26.0
	_sparks.scale_amount_min = 0.25
	_sparks.scale_amount_max = 0.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 1))
	_sparks.color_ramp = fade
	_sparks.emitting = false
	stage.add_child(_sparks)
	# what it is
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(330, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 8)
	h.add_child(v)
	_title = _label(_line("title", "Freshly knitted!"), 16, DIM)
	v.add_child(_title)
	_name = _label("", 30, TEXT)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_name.custom_minimum_size = Vector2(330, 0) # an autowrapped label works its height out at this width
	v.add_child(_name)
	_tier = _label("", 24, GOLD)
	v.add_child(_tier)
	_stars = _label("", 30, GOLD)
	v.add_child(_stars)
	_yarn = _label("", 17, DIM)
	_yarn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_yarn.custom_minimum_size = Vector2(330, 0)
	v.add_child(_yarn)
	_price = _label("", 22, TEXT)
	v.add_child(_price)
	_note = _label("", 16, GOLD)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(330, 0)
	v.add_child(_note)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	v.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)
	_wear_btn = _button(_line("wear", "Wear it"), wear_it)
	row.add_child(_wear_btn)
	_store_btn = _button(_line("store", "Put it in storage"), store_it)
	row.add_child(_store_btn)
	_list_btn = _button(_line("list", "List it online"), list_it)
	row.add_child(_list_btn)
	v.add_child(_label(_line("hint", "Drag to turn it · wheel to look closer"), 13, DIM))


func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _button(t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 40)
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(f)
	return b


## A soft round dot, white in the middle fading to nothing: the glow and the sparkles.
static func _soft_dot(px: int) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.45))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = px
	t.height = px
	return t


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.85, 0.82, 0.8)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var key := DirectionalLight3D.new()
	key.light_color = Color(1.0, 0.94, 0.85)
	key.light_energy = 1.3
	key.rotation_degrees = Vector3(-30, 35, 0)
	_vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.light_color = Color(0.75, 0.82, 1.0)
	rim.light_energy = 0.6
	rim.rotation_degrees = Vector3(-15, 200, 0)
	_vp.add_child(rim)
	_cam = Camera3D.new()
	_cam.fov = 40.0
	_cam.position = Vector3(0, 0, cam_dist)
	_vp.add_child(_cam)
	_pivot = Node3D.new()
	_vp.add_child(_pivot)
	_sweater = MeshInstance3D.new()
	_sweater.mesh = WardrobeView._sweater_mesh()
	_pivot.add_child(_sweater)
	if _sweater.mesh != null:
		var xf: Transform3D = WardrobeView._mesh_xf
		var box: AABB = xf * _sweater.mesh.get_aabb()
		var s := 0.72 / maxf(0.01, maxf(box.size.y, box.size.x)) # about 0.9 m across, whatever its size
		_sweater.transform = Transform3D(Basis.from_scale(Vector3.ONE * s), -box.get_center() * s) * xf


## Plays the tier's chime (data/knit.json "reveal" "sound"; the names are in assets/audio/).
func chime(t: String) -> void:
	var c := cfg()
	var nm := str((c.get("sound", {}) as Dictionary).get(Tiers.norm(t), "knit_done_common"))
	var db := float((c.get("sound_db", {}) as Dictionary).get(Tiers.norm(t), 0.0))
	sound_played = nm
	if main != null and main.audio != null:
		main.audio.play(nm, db)


## Shows the sweater in her bag at index i. `put_by` is who it was knitted for (a local's request):
## then it can't be worn, only closed.
func show_sweater(i: int, fibre: String, put_by := "", pay := 0) -> void:
	if i < 0 or i >= Game.sweaters.size():
		return
	design = str(Game.sweater_designs[i]) if i < Game.sweater_designs.size() else ""
	stars = clampi(int(Game.sweaters[i]), 1, 5)
	tier = Tiers.norm(str(Game.sweater_tiers[i])) if i < Game.sweater_tiers.size() else "common"
	_open(fibre, put_by, pay)
	_index = i if put_by == "" else -1
	_list_btn.visible = _index >= 0 and main != null and main.store != null and main.store.owns()


## Shows a sweater by its parts (the checks, and a sweater already put by for someone).
func show_parts(d: String, t: String, st: int, fibre: String, put_by := "", pay := 0) -> void:
	design = d
	tier = Tiers.norm(t)
	stars = clampi(st, 1, 5)
	_open(fibre, put_by, pay)
	_index = -1
	_list_btn.visible = false


func _open(fibre: String, put_by: String, pay: int) -> void:
	var col := Tiers.color_of(tier)
	var d: Dictionary = Sweaters.design(design)
	_name.text = str(d.get("name", "A new sweater"))
	_tier.text = Tiers.name_of(tier)
	_tier.add_theme_color_override("font_color", col.lightened(0.15))
	_stars.text = "★".repeat(stars) + "☆".repeat(5 - stars)
	var yarn := _line("plain_yarn", "lamb wool") if fibre == "" or fibre == "wool" else (str(main.wildlife.item_name(fibre)).to_lower() if main != null and main.wildlife != null else fibre)
	_yarn.text = _line("yarn", "Knitted from %s") % yarn
	price = int(main.sale.fair(stars, tier)) if main != null and main.sale != null else 0
	_price.text = _line("sells_for", "Sells for about %dc") % price
	_note.text = (_line("put_by", "Put by for %s: take it to them for %dc.") % [put_by, pay]) if put_by != "" else ""
	_note.visible = put_by != ""
	_wear_btn.visible = put_by == "" and design != "" and design != Game.worn_design
	_store_btn.text = _line("close", "Close") if not _wear_btn.visible else _line("store", "Put it in storage")
	_sweater.material_override = Sweaters.material(design) if design != "" else null
	var r := Tiers.rank(tier)
	_glow.visible = r >= Tiers.rank(str(cfg().get("glow_from", "rare")))
	_glow.modulate = Color(col.r, col.g, col.b, 0.35 + 0.08 * r)
	_sparks.color = col.lightened(0.35)
	_sparks.amount = 14 + 6 * r
	_sparks.emitting = r >= Tiers.rank(str(cfg().get("sparkle_from", "ultra_rare")))
	yaw = 0.0
	pitch = 0.0
	cam_dist = CAM_FAR
	_idle = 0.0
	_age = 0.0
	_dragging = false
	_apply_view()
	if not active:
		_clock_was = Game.time_running
	Game.time_running = false
	active = true
	visible = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	chime(tier)
	_center()
	_center.call_deferred() # again once the labels have their new sizes


func _center() -> void:
	_panel.reset_size()
	_panel.position = ((size if size.x > 0.0 else get_viewport_rect().size) - _panel.size) * 0.5


func _apply_view() -> void:
	_pivot.rotation = Vector3(pitch, yaw, 0.0)
	_cam.position = Vector3(0, 0, cam_dist)


## Puts it on and closes.
func wear_it() -> void:
	var ok := design != "" and Game.wear(design)
	if ok and main != null and main.hud != null:
		main.hud.show_toast("She puts on her new %s." % _name.text)
	_close(ok)


## Closes and opens the shop's price picker for it (online_store.gd): listed at her price, or left in
## her wardrobe if she cancels.
func list_it() -> void:
	var i := _index
	_close(false)
	if i >= 0 and main != null and main.store != null:
		main.store.ask_list(i)


## Leaves it in her wardrobe and closes.
func store_it() -> void:
	_close(false)


func _close(worn: bool) -> void:
	if not active:
		return
	active = false
	visible = false
	_sparks.emitting = false
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	Game.time_running = _clock_was
	closed.emit(worn)


## A drag turns it, the wheel looks closer.
func _on_view_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		var b := e as InputEventMouseButton
		if b.button_index == MOUSE_BUTTON_LEFT:
			_dragging = b.pressed
			_idle = 0.0
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom(-0.08)
		elif b.pressed and b.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom(0.08)
	elif e is InputEventMouseMotion and _dragging:
		turn((e as InputEventMouseMotion).relative)


func turn(rel: Vector2) -> void:
	yaw += rel.x * 0.012
	pitch = clampf(pitch + rel.y * 0.006, -0.45, 0.45)
	_idle = 0.0
	_apply_view()


func zoom(d: float) -> void:
	cam_dist = clampf(cam_dist + d, CAM_NEAR, CAM_FAR)
	_apply_view()


func _process(delta: float) -> void:
	if not active:
		return
	_age += delta
	_idle += delta
	if not _dragging and _idle > 1.2: # it turns slowly by itself, and settles back level
		yaw += float(cfg().get("turn_speed", 0.35)) * delta
		pitch = lerpf(pitch, 0.0, 1.0 - exp(-delta * 1.5))
	_pivot.position.y = sin(_age * 1.6) * 0.015 # floating
	_apply_view()
	if _glow.visible:
		var col := Tiers.color_of(tier)
		_glow.modulate.a = (0.35 + 0.08 * Tiers.rank(tier)) * (0.85 + 0.15 * sin(_age * 2.2))
		_glow.modulate = Color(col.r, col.g, col.b, _glow.modulate.a)


func _input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventKey:
		var k := e as InputEventKey
		if k.pressed and not k.echo and k.keycode in [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			store_it()
		get_viewport().set_input_as_handled()
