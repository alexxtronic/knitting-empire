class_name WorldMap
extends Control
## The whole map, full screen, on M (Alex, 2026-12-01: "if you press M you see the entire map including
## what you've seen so far, points of interest etc, all major buildings labeled"). North is up.
##
## The picture: when it opens, a camera looks straight down on Regions.BOUNDS a tile at a time (the
## scenery fades with distance from the camera, Regions.VIEW, so one camera high over everything would
## lose the trees) into a small SubViewport, and the tiles are put together into one image. Over it: the
## fog over land she hasn't explored (fog_of_war.gd's own texture, drawn nearly opaque), the lands' names
## once she has set foot in them, a pin and a name for each major building (Town.built, read from the nodes,
## so the world editor's moves show), the hamlets she has found, the huts she has explored to, and her,
## the dog and her tracked objective. A click walks her there (main.minimap_walk) and closes the map; the
## wheel zooms round the mouse, a drag pans. M or Esc closes it. Every label is a draft.

const Data = preload("res://scripts/data.gd")
const FogOfWar = preload("res://scripts/fog_of_war.gd")
const Regions = preload("res://scripts/regions.gd")
const Town = preload("res://scripts/town.gd")
const World = preload("res://scripts/world.gd")

const TILE := 60.0 # metres a tile
const TILE_PX := 256 # its render
const HEIGHT := 70.0 # the camera over each tile (scenery within Regions.VIEW of it)
const MAX_ZOOM := 5.0 # times the fit-to-screen scale
const DRAG := 6.0 # px before a press is a drag, not a click
const BG := Color(0.09, 0.1, 0.09)
const GOLD := Color(0.95, 0.78, 0.3)
const FOG := Color(0.62, 0.66, 0.72, 0.93)
const HUTS := ["beach_hut", "stilt_hut", "ruin", "bothy"]

var main: Node # main.gd
var active := false
var pois: Array = [] # {"pos": Vector3, "name", "kind": "building"|"place"|"hamlet"|"hut"|"home"}
var lands: Array = [] # {"pos": Vector3, "name"} for the lands she has set foot in

var _sv: SubViewport
var _cam: Camera3D
var _img: Image
var _tex: ImageTexture
var _drawing := false
var _k := 1.0 # screen px a metre
var _k_fit := 1.0
var _off := Vector2.ZERO # screen point of world (0, 0)
var _press = null # Vector2 where the left button went down, or null
var _dragged := false
var _hover := ""
## Land mode: Gary's land for sale (land.gd). A click sets the square's middle, the slider or [ and ]
## (Shift for ten) its side, Enter or Buy buys it. Her land's outline shows in either mode.
var land_mode = null # land.gd while she's choosing land, else null
var land_spot = null # Vector3, the square's middle
var land_side := 10
var _land_ui: PanelContainer
var _land_slider: HSlider
var _land_label: Label
var _land_buy: Button
var _land_why := "" # land_why() as last worked out (it looks over the whole square: not every frame)


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	_sv = SubViewport.new()
	_sv.size = Vector2i(TILE_PX, TILE_PX)
	_sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sv.msaa_3d = Viewport.MSAA_DISABLED
	_sv.positional_shadow_atlas_size = 0
	add_child(_sv)
	_sv.world_3d = get_viewport().world_3d
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.size = TILE
	_cam.near = 1.0
	_cam.far = HEIGHT + 60.0
	_cam.cull_mask &= ~FogOfWar.LAYER # the fog quad and the objective's ribbon: the map draws its own
	var env := Environment.new() # the minimap's plain light: the map reads the same at any hour
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.36, 0.5, 0.3)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.97, 0.9)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_cam.environment = env
	_sv.add_child(_cam)
	_cam.current = true


## M: open it, or close it if it's open. False if it can't open now.
func toggle() -> bool:
	if active:
		close()
		return true
	return open()


func open() -> bool:
	if main == null or main.fp_blocked() or main.fps.active:
		return false
	main.hold_release()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT) # the whole screen, whatever it is now
	active = true
	visible = true
	_gather()
	_fit()
	if not _drawing:
		_draw_world()
	queue_redraw()
	return true


func close() -> void:
	active = false
	visible = false
	_press = null
	land_mode = null
	if _land_ui != null:
		_land_ui.visible = false


## Opens the map to buy land from Gary (land.gd).
func open_land(l) -> bool:
	if active:
		close()
	if main != null and main.fps.active and not main.fps.locked: # open() refuses from her eyes: Gary's "Buy land" did nothing (Alex, 2026-12-05)
		main.fps.leave()
	if not open():
		if main != null:
			main.hud.show_toast("The map can't open just now.")
		return false
	land_mode = l
	land_spot = null
	_land_controls()
	_land_ui.visible = true
	_land_slider.set_value_no_signal(land_side)
	_land_refresh()
	return true


func _land_controls() -> void:
	if _land_ui != null:
		return
	_land_ui = PanelContainer.new()
	_land_ui.anchor_left = 1.0
	_land_ui.anchor_right = 1.0
	_land_ui.anchor_top = 1.0
	_land_ui.anchor_bottom = 1.0
	_land_ui.offset_left = -420
	_land_ui.offset_right = -44
	_land_ui.offset_top = -190
	_land_ui.offset_bottom = -58
	var v := VBoxContainer.new()
	_land_ui.add_child(v)
	_land_label = Label.new()
	_land_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_land_label.custom_minimum_size = Vector2(360, 0)
	v.add_child(_land_label)
	_land_slider = HSlider.new()
	var lc: Dictionary = Data.economy().get("land_sales", {})
	_land_slider.min_value = float(lc.get("min_side", 1))
	_land_slider.max_value = float(lc.get("max_side", 200))
	_land_slider.step = 1.0
	_land_slider.focus_mode = Control.FOCUS_NONE
	_land_slider.value_changed.connect(func(x: float) -> void:
		land_side = int(x)
		_land_refresh())
	v.add_child(_land_slider)
	_land_buy = Button.new()
	_land_buy.text = "Buy this land"
	_land_buy.focus_mode = Control.FOCUS_NONE
	_land_buy.pressed.connect(land_buy)
	v.add_child(_land_buy)
	add_child(_land_ui)


func land_rect() -> Rect2:
	return land_mode.square(land_spot, land_side) if land_spot != null else Rect2()


## What the panel says and whether Buy works.
func land_why() -> String:
	if land_mode == null:
		return ""
	if land_spot == null:
		return "Click the map where you'd like land."
	return land_mode.problem(land_rect())


func _land_refresh() -> void:
	if _land_label == null or land_mode == null:
		return
	var area := land_side * land_side
	var txt := "%d x %d m  ·  %s m²  ·  %sc\nBought so far %s of %s m² this act." % [land_side, land_side, main._thousands(area), main._thousands(land_mode.price(area)), main._thousands(land_mode.area_bought()), main._thousands(land_mode.cap())]
	var why := land_why()
	_land_why = why
	if why != "":
		txt += "\n" + why
	_land_label.text = txt
	_land_buy.disabled = why != ""
	queue_redraw()


## Buys the square chosen. True if she bought it.
func land_buy() -> bool:
	if land_mode == null or land_spot == null:
		return false
	var l = land_mode
	var why: String = l.buy(land_rect())
	if why != "":
		main.hud.show_toast(why)
		_land_refresh()
		return false
	close()
	return true


## The picker's keys: [ and ] (or - and =) for the side, Shift for ten at a time, Enter to buy.
func land_key(kc: int, shift: bool) -> bool:
	if land_mode == null:
		return false
	var d := 10 if shift else 1
	match kc:
		KEY_BRACKETLEFT, KEY_MINUS, KEY_KP_SUBTRACT:
			_land_slider.value = clampi(land_side - d, int(_land_slider.min_value), int(_land_slider.max_value))
		KEY_BRACKETRIGHT, KEY_EQUAL, KEY_KP_ADD:
			_land_slider.value = clampi(land_side + d, int(_land_slider.min_value), int(_land_slider.max_value))
		KEY_ENTER, KEY_KP_ENTER:
			land_buy()
		_:
			return false
	return true


func _process(_delta: float) -> void:
	if active:
		if main.fp_blocked() and not _drawing:
			close() # a story scene, sleep or the like took over
			return
		queue_redraw()


# --- the picture ------------------------------------------------------------------------------

## Renders the map a tile at a time into one image. Each open draws it afresh (her pens, fences and
## furniture change), showing the last one meanwhile.
func _draw_world() -> void:
	_drawing = true
	var b := Regions.BOUNDS
	var nx := ceili(b.size.x / TILE)
	var nz := ceili(b.size.y / TILE)
	var img := Image.create(nx * TILE_PX, nz * TILE_PX, false, Image.FORMAT_RGBA8)
	for tz in nz:
		for tx in nx:
			var c := b.position + Vector2(tx + 0.5, tz + 0.5) * TILE
			_cam.position = Vector3(c.x, HEIGHT, c.y)
			_cam.rotation = Vector3(-PI * 0.5, 0, 0) # straight down, north (-z) up
			_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			if not is_instance_valid(self):
				return
			var t := _sv.get_texture().get_image()
			if t == null:
				continue
			t.convert(Image.FORMAT_RGBA8)
			img.blit_rect(t, Rect2i(Vector2i.ZERO, t.get_size()), Vector2i(tx, tz) * TILE_PX)
	_img = img
	if _tex == null:
		_tex = ImageTexture.create_from_image(img)
	else:
		_tex.set_image(img)
	_drawing = false
	queue_redraw()


func is_drawing() -> bool:
	return _drawing


# --- what's on it ------------------------------------------------------------------------------

func _gather() -> void:
	pois.clear()
	lands.clear()
	if main.house_root != null:
		pois.append({"pos": main.house_root.global_position, "name": "Nora's house", "kind": "home"})
	if World.barn != null and is_instance_valid(World.barn):
		pois.append({"pos": World.barn.global_position, "name": "The barn", "kind": "building"})
	var mid := Town.TOWN.get_center()
	pois.append({"pos": Vector3(mid.x, 0, mid.y - Town.TOWN.size.y * 0.5 - 9.0), "name": "Maple Grove", "kind": "place"})
	var suburb := Vector3.ZERO
	var houses := 0
	var huts := {}
	for e in Town.built:
		var n = e[0]
		if n == null or not is_instance_valid(n) or not (n is Node3D):
			continue
		var p: Vector3 = (n as Node3D).global_position
		var kind := str(e[1])
		var title := str(e[2])
		if kind.begins_with("building_") or kind == "market_stall":
			if not (n as Node3D).is_visible_in_tree():
				continue # deleted in the world editor (El.deleted hides it)
			pois.append({"pos": p, "name": title, "kind": "building"})
		elif kind == "suburb_house":
			suburb += p
			houses += 1
		elif kind == "hamlet":
			var id := _hamlet_id(n)
			if id != "" and main.hamlets != null and main.hamlets.is_found(id):
				pois.append({"pos": p, "name": title, "kind": "hamlet"})
		elif kind in HUTS:
			if _seen(p):
				# the beach's huts stand together: one name for them
				var key := kind
				if huts.has(key):
					huts[key]["n"] += 1
					huts[key]["pos"] += p
				else:
					huts[key] = {"n": 1, "pos": p, "name": title}
	if houses > 0 and _seen(suburb / houses):
		var sp := suburb / houses
		pois.append({"pos": sp, "name": "Bretton Oaks", "kind": "place"})
	for key in huts:
		var h: Dictionary = huts[key]
		var name := str(h["name"])
		if int(h["n"]) > 1:
			name += "s"
		pois.append({"pos": h["pos"] / float(h["n"]), "name": name, "kind": "hut"})
	if main.regions != null:
		for id in main.regions.defs:
			var d: Dictionary = main.regions.defs[id]
			var w = d.get("walk", [])
			if not (w is Array) or w.size() < 4:
				continue
			var r := Rect2(float(w[0]), float(w[1]), float(w[2]), float(w[3]))
			if _land_seen(r):
				# its name near the top of the land, clear of the places named in its middle
				var c := Vector2(r.get_center().x, r.position.y + minf(10.0, r.size.y * 0.3))
				lands.append({"pos": Vector3(c.x, 0, c.y), "name": str(d.get("name", id))})


func _hamlet_id(n: Node) -> String:
	if main.hamlets == null:
		return ""
	for h in main.hamlets.hamlets:
		if h["node"] == n:
			return str(h["cfg"].get("id", ""))
	return ""


func _fog_on() -> bool:
	return main.fog != null and main.fog.shown()


## No fog left over this spot (or no fog at all).
func _seen(p: Vector3) -> bool:
	return not _fog_on() or main.fog.fog_at(p) < 0.5


## Has she set foot anywhere in this land? Looks at a grid of points over it.
func _land_seen(r: Rect2) -> bool:
	if not _fog_on():
		return true
	var step := 6.0
	var y := r.position.y + step * 0.5
	while y < r.end.y:
		var x := r.position.x + step * 0.5
		while x < r.end.x:
			if main.fog.explored_at(Vector3(x, 0, y)):
				return true
			x += step
		y += step
	return false


# --- view ----------------------------------------------------------------------------------------

func _view() -> Rect2:
	return Rect2(Vector2.ZERO, size).grow_individual(-40, -70, -40, -50)


func _fit() -> void:
	var v := _view()
	var b := Regions.BOUNDS
	_k_fit = minf(v.size.x / b.size.x, v.size.y / b.size.y)
	_k = _k_fit
	_off = v.get_center() - b.get_center() * _k


func to_screen(p: Vector3) -> Vector2:
	return _off + Vector2(p.x, p.z) * _k


func to_world(s: Vector2) -> Vector3:
	var w := (s - _off) / _k
	return Vector3(w.x, 0, w.y)


func zoom_at(s: Vector2, f: float) -> void:
	var w := to_world(s)
	_k = clampf(_k * f, _k_fit, _k_fit * MAX_ZOOM)
	_off = s - Vector2(w.x, w.z) * _k
	_clamp()


func _clamp() -> void:
	var v := _view()
	var b := Regions.BOUNDS
	var a := _off + b.position * _k
	var e := _off + b.end * _k
	# keep the map over the view: centred if it's smaller, never pulled past an edge if larger
	if e.x - a.x <= v.size.x:
		_off.x += v.get_center().x - (a.x + e.x) * 0.5
	else:
		_off.x += maxf(0.0, v.end.x - e.x) - maxf(0.0, a.x - v.position.x)
	if e.y - a.y <= v.size.y:
		_off.y += v.get_center().y - (a.y + e.y) * 0.5
	else:
		_off.y += maxf(0.0, v.end.y - e.y) - maxf(0.0, a.y - v.position.y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and active:
		_fit()


func _gui_input(e: InputEvent) -> void:
	if not active:
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_press = mb.position
					_dragged = false
				else:
					if _press != null and not _dragged:
						click(mb.position)
					_press = null
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					zoom_at(mb.position, 1.15)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					zoom_at(mb.position, 1.0 / 1.15)
			MOUSE_BUTTON_RIGHT:
				if mb.pressed:
					close()
		accept_event()
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		if _press != null and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT):
			if not _dragged and (mm.position - (_press as Vector2)).length() > DRAG:
				_dragged = true
			if _dragged:
				_off += mm.relative
				_clamp()
		_hover = _poi_at(mm.position)
		accept_event()
	elif e is InputEventMagnifyGesture:
		zoom_at((e as InputEventMagnifyGesture).position, (e as InputEventMagnifyGesture).factor)
		accept_event()
	elif e is InputEventPanGesture:
		_off -= (e as InputEventPanGesture).delta * 12.0
		_clamp()
		accept_event()


## A click on the map: she walks there and the map closes. True if she set off.
func click(s: Vector2) -> bool:
	if not _view().has_point(s):
		return false
	var g := to_world(s)
	if not Regions.BOUNDS.has_point(Vector2(g.x, g.z)):
		return false
	if land_mode != null: # choosing land: the click sets the square's middle
		land_spot = Vector3(roundf(g.x), 0, roundf(g.z))
		_land_refresh()
		return true
	if main.minimap_walk(g):
		if main.minimap != null:
			main.minimap.target = g
		close()
		return true
	main.hud.show_toast("She can't get there from here.")
	return false


func _poi_at(s: Vector2) -> String:
	for p in pois:
		if to_screen(p["pos"]).distance_to(s) < 10.0:
			return str(p["name"])
	return ""


# --- drawing ------------------------------------------------------------------------------------

func _draw() -> void:
	if not active:
		return
	draw_rect(Rect2(Vector2.ZERO, size), BG)
	var font := get_theme_default_font()
	var b := Regions.BOUNDS
	var r := Rect2(to_screen(Vector3(b.position.x, 0, b.position.y)), b.size * _k)
	draw_rect(r, Color(0.22, 0.3, 0.2))
	if _tex != null:
		draw_texture_rect(_tex, r, false)
	if _fog_on() and main.fog.tex != null:
		var f = main.fog
		var src := Rect2((b.position - f.origin) / f.cell, b.size / f.cell) # its grid reaches past the map: only the map's part
		draw_texture_rect_region(f.tex, r, src, FOG)
	# the lands' names
	for l in lands:
		_label(font, to_screen(l["pos"]), str(l["name"]).to_upper(), 20, Color(1, 0.97, 0.88, 0.85), Color(0.1, 0.08, 0.05, 0.7))
	# places and buildings
	for p in pois:
		var s := to_screen(p["pos"])
		match str(p["kind"]):
			"place":
				_label(font, s, str(p["name"]), 22, Color(1, 0.93, 0.7), Color(0.15, 0.08, 0.02, 0.9))
			"home":
				_pin(s, Color(0.95, 0.5, 0.35))
				_label(font, s + Vector2(0, -16), str(p["name"]), 15, Color.WHITE, Color(0.1, 0.06, 0.03, 0.9))
			"hamlet":
				_pin(s, Color(0.75, 0.55, 0.95))
				_label(font, s + Vector2(0, -16), str(p["name"]), 16, Color(0.95, 0.9, 1.0), Color(0.12, 0.05, 0.18, 0.9))
			"hut":
				_pin(s, Color(0.75, 0.65, 0.5))
				_label(font, s + Vector2(0, -14), str(p["name"]), 13, Color(1, 0.96, 0.88), Color(0.1, 0.07, 0.04, 0.9))
			_:
				_pin(s, GOLD)
				if _k >= _k_fit * 1.6 or str(p["name"]) == _hover:
					_label(font, s + Vector2(0, -14), str(p["name"]), 13, Color.WHITE, Color(0.1, 0.06, 0.03, 0.9))
	# the dog, then her (or the dog while she plays him)
	if main.dog != null and is_instance_valid(main.dog) and not main.dog.controlled:
		var ds := to_screen(main.dog.global_position)
		draw_circle(ds, 5.0, Color(0.25, 0.14, 0.06))
		draw_circle(ds, 3.8, Color(0.85, 0.55, 0.25))
	var h: Node3D = main.dog if (main.dog != null and main.dog.controlled) else main.player
	if h != null:
		_arrow(to_screen(h.global_position), h.global_transform.basis.z)
	if main.land != null: # her land's outline (land.gd)
		main.land.outlines(self, to_screen, 2.0)
	if land_mode != null and land_spot != null:
		var lr := land_rect()
		var ok := _land_why == ""
		var sr := Rect2(to_screen(Vector3(lr.position.x, 0, lr.position.y)), lr.size * _k)
		if sr.size.x < 6.0: # a tiny square still shows
			sr = sr.grow(3.0 - sr.size.x * 0.5)
		var col := Color(0.4, 0.95, 0.45) if ok else Color(0.95, 0.35, 0.3)
		draw_rect(sr, Color(col, 0.28))
		draw_rect(sr, Color(0.08, 0.06, 0.03, 0.8), false, 4.0)
		draw_rect(sr, col, false, 2.0)
	if main.minimap != null and main.minimap.target != null:
		var tp := to_screen(main.minimap.target)
		draw_arc(tp, 7.0, 0, TAU, 24, Color(0.1, 0.1, 0.1, 0.6), 3.0)
		draw_arc(tp, 7.0, 0, TAU, 24, Color(0.6, 0.95, 0.5), 1.8)
	draw_rect(r, Color(GOLD, 0.9), false, 2.0)
	# the margins round the view, so a zoomed map stays inside it
	var v := _view()
	var edge := Color(0.09, 0.1, 0.09)
	draw_rect(Rect2(0, 0, size.x, v.position.y), edge)
	draw_rect(Rect2(0, v.end.y, size.x, size.y - v.end.y), edge)
	draw_rect(Rect2(0, v.position.y, v.position.x, v.size.y), edge)
	draw_rect(Rect2(v.end.x, v.position.y, size.x - v.end.x, v.size.y), edge)
	draw_rect(v, Color(GOLD, 0.5), false, 1.0)
	# the heading and the keys
	var top := "Land for sale (Gary)" if land_mode != null else "Map"
	if _drawing:
		top += "   (drawing…)"
	draw_string(font, Vector2(40, 48), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 28, GOLD)
	var help := "Click to walk there  ·  wheel to zoom  ·  drag to look round  ·  M or Esc to close"
	if land_mode != null:
		help = "Click to choose the spot  ·  slider or [ ] for its size (Shift: 10 m)  ·  Enter to buy  ·  Esc to close"
	elif _hover != "":
		help = _hover
	draw_string(font, Vector2(40, size.y - 18), help, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1, 0.8))


func _label(font: Font, s: Vector2, text: String, fs: int, col: Color, edge: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := s + Vector2(-w * 0.5, fs * 0.35)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, edge)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _pin(s: Vector2, col: Color) -> void:
	draw_circle(s, 6.0, Color(0.12, 0.08, 0.04, 0.9))
	draw_circle(s, 4.5, col)


func _arrow(hp: Vector2, f: Vector3) -> void:
	var dir := Vector2(f.x, f.z)
	dir = dir.normalized() if dir.length() > 0.01 else Vector2(0, -1)
	var side := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([hp + dir * 13.0, hp - dir * 8.0 + side * 9.0, hp - dir * 3.0, hp - dir * 8.0 - side * 9.0])
	draw_colored_polygon(pts, GOLD)
	pts.append(pts[0])
	draw_polyline(pts, Color(0.2, 0.12, 0.05), 2.0, true)
