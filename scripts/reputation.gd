extends Node
## The town's reputation (2026-12-08, Alex: "a new town reputation meter will be in the top right,
## influenced by things like how many sweaters have been sold, how clean the town is (add a clean up
## litter mechanic with a grabber) and getting people jobs in the businesses").
## A chip left of the coins; a click opens the breakdown. Score 0..100 from capped sources in
## data/reputation.json; six levels, each with a small perk. Litter lies on open ground in Maple Grove
## and round her companies, seeded by the day; she picks it up by hand or with Steve's grabber.
## State: Game.flags["reputation"]. Every number and line is a draft.

## Off in the autotest but for its own check (scripts/checks/reputation_check.gd, --only=reputation).
static var on := true

const Data = preload("res://scripts/data.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Hamlets = preload("res://scripts/hamlets.gd")
const ItemReveal = preload("res://scripts/item_reveal.gd")
const Town = preload("res://scripts/town.gd")
const Furniture = preload("res://scripts/furniture.gd")

var main: Node
var cfg: Dictionary = {}
var chip: PanelContainer
var chip_name: Label
var chip_bar: ProgressBar
var panel: PanelContainer
var panel_text: Label
var pieces: Array = [] # Litter nodes lying now
var _t := 0.0
var _built_day := -999
var _last_seen_lv := -1
var _star_tex: Texture2D


# --- the API (docs/STORY_BIBLE.md) ---------------------------------------------------------------

func add(source: String, points: float) -> void:
	var s := st()
	var b: Dictionary = s["bonus"]
	b[source] = float(b.get(source, 0.0)) + points
	s["bonus"] = b


func score() -> float:
	var total := 0.0
	for k in breakdown():
		total += float(k["pts"])
	return clampf(total, 0.0, 100.0)


func level() -> int:
	var sc := score()
	var lv := 0
	var lvls: Array = cfg.get("levels", [])
	for i in lvls.size():
		if sc >= float(lvls[i]["at"]):
			lv = i
	return lv


func mult() -> float:
	return clampf(float(cfg.get("mult_min", 0.9)) + level() * float(cfg.get("mult_step", 0.07)), 0.9, 1.25)


func level_name(lv := -1) -> String:
	var lvls: Array = cfg.get("levels", [])
	return str(lvls[clampi(level() if lv < 0 else lv, 0, lvls.size() - 1)]["name"])


# --- state -----------------------------------------------------------------------------------------

func st() -> Dictionary:
	var s: Variant = Game.flags.get("reputation", null)
	if not (s is Dictionary):
		s = {}
	var d: Dictionary = s
	for k in ["bonus", "gone", "talks", "jobs"]:
		if not (d.get(k) is Dictionary):
			d[k] = {}
	for k in ["level", "clean_day", "picked", "carried", "binned", "events", "event_day", "streak", "streak_day", "thanks_n"]:
		if not d.has(k):
			d[k] = 0
	if not d.has("clean"):
		d["clean"] = 1.0
	if not (d.get("perks") is Array):
		d["perks"] = []
	Game.flags["reputation"] = d
	return d


func _src(id: String) -> Dictionary:
	return (cfg.get("sources", {}) as Dictionary).get(id, {})


## Each source: {"id", "name", "pts", "cap", "n"}.
func breakdown() -> Array:
	var s := st()
	var out: Array = []
	var sales := EmpireGoals.stat("face_sales")
	out.append(_row("sales", sales, sales * float(_src("sales").get("per", 0.5))))
	out.append(_row("clean", 0, clean() * float(_src("clean").get("cap", 15))))
	var jobs: int = (s["jobs"] as Dictionary).size()
	out.append(_row("jobs", jobs, jobs * float(_src("jobs").get("per", 5))))
	var co := 0
	var hall := false
	if main != null and main.towngrowth != null:
		co = main.towngrowth.shops().size()
		hall = main.towngrowth.hall() != null
	out.append(_row("companies", co, co * float(_src("companies").get("per", 3)) + (float(_src("companies").get("hall", 5)) if hall else 0.0)))
	var hm := Hamlets.found().size()
	out.append(_row("hamlets", hm, hm * float(_src("hamlets").get("per", 3))))
	out.append(_row("events", int(s["events"]), int(s["events"]) * float(_src("events").get("per", 2))))
	var deeds := deed_count()
	out.append(_row("deeds", deeds, deeds * float(_src("deeds").get("per", 3))))
	var bonus := 0.0
	for k in s["bonus"]:
		bonus += float(s["bonus"][k])
	out.append(_row("bonus", 0, bonus))
	return out


func _row(id: String, n: int, pts: float) -> Dictionary:
	var src := _src(id)
	var cap := float(src.get("cap", 10))
	return {"id": id, "name": str(src.get("name", id)), "n": n, "pts": clampf(pts, 0.0, cap), "cap": cap}


func deed_count() -> int:
	var n := 0
	for k in Game.flags:
		if str(k).begins_with("deed_") and Game.flags[k]:
			n += 1
	return n


# --- setup -----------------------------------------------------------------------------------------

func _ready() -> void:
	cfg = Data.load_json("reputation")
	if main == null:
		return
	main.extra_rows.append(_rows)
	main.extra_actions.append(_action)
	main.extra_panels.append(func(): return panel != null and panel.visible)
	main.extra_objectives.append(_objectives)
	main.extra_keys.append(_key)
	call_deferred("_build_hud")


func _build_hud() -> void:
	if main.hud == null or main.hud.root == null:
		return
	_star_tex = ImageTexture.create_from_image(_star_image())
	chip = PanelContainer.new()
	chip.tooltip_text = "The town's reputation: click for the breakdown"
	chip.mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = _star_tex
	icon.custom_minimum_size = Vector2(20, 20)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_name = Label.new()
	chip_name.add_theme_font_size_override("font_size", 14)
	chip_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(chip_name)
	chip_bar = ProgressBar.new()
	chip_bar.show_percentage = false
	chip_bar.custom_minimum_size = Vector2(78, 5)
	chip_bar.max_value = 1.0
	chip_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.95, 0.78, 0.3)
	chip_bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0, 0, 0, 0.35)
	chip_bar.add_theme_stylebox_override("background", bg)
	col.add_child(chip_bar)
	row.add_child(col)
	chip.add_child(row)
	chip.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			toggle_panel())
	main.hud.root.add_child(chip)
	chip.visible = false
	panel = PanelContainer.new()
	panel.visible = false
	var vb := VBoxContainer.new()
	var title := Label.new()
	title.text = "Town reputation"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.4))
	vb.add_child(title)
	panel_text = Label.new()
	panel_text.add_theme_font_size_override("font_size", 14)
	vb.add_child(panel_text)
	var close := Button.new()
	close.text = "Close (Esc)"
	close.pressed.connect(func(): panel.visible = false)
	vb.add_child(close)
	panel.add_child(vb)
	main.hud.root.add_child(panel)


## A five-pointed gold star in a ring (the rosette), drawn here.
static func _star_image() -> Image:
	var sz := 40
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var c := Vector2(sz, sz) * 0.5
	var pts: PackedVector2Array = []
	for i in 10:
		var r := 17.0 if i % 2 == 0 else 7.5
		var a := -PI * 0.5 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	for y in sz:
		for x in sz:
			var p := Vector2(x + 0.5, y + 0.5)
			if Geometry2D.is_point_in_polygon(p, pts):
				var t := clampf((p.y - 3.0) / 34.0, 0.0, 1.0)
				img.set_pixel(x, y, Color(1.0, 0.9 - 0.2 * t, 0.45 - 0.3 * t))
			elif absf(p.distance_to(c) - 18.5) < 1.3:
				img.set_pixel(x, y, Color(0.8, 0.55, 0.2, 0.9))
	return img


# --- every frame -----------------------------------------------------------------------------------

## The meter and the litter run once Act 1 is done; with the town revival on (revival.gd), from her
## arrival (act1_toured): the town starts littered and she can start clearing it at once.
func _live() -> bool:
	if Game.flag("act1_done") == true:
		return true
	return _rv() and Game.flag("act1_toured") == true


func _rv() -> bool:
	return main != null and main.get("revival") != null and main.revival.active()


## The starting backlog of litter (revival on, and not an older game whose town was already fixed).
func _backlog_n() -> int:
	if not _rv() or main.revival.is_legacy():
		return 0
	return int(L("backlog", 24))


func _cap() -> int:
	return int(L("cap", 16)) + _backlog_n()


func _shown() -> bool:
	return on and main != null and _live() and not main.title_on and not main.story.is_playing() \
		and not main.cinema.active and not main.sleeping


func _process(delta: float) -> void:
	if main == null or chip == null:
		return
	var show := _shown()
	chip.visible = show
	main.hud.coin_pop_shift = (chip.size.x + 8.0) if show else 0.0 # the "+N" coin pop rises left of this chip, not over it
	if not show:
		panel.visible = false
	else:
		_place_chip()
	if panel.visible:
		panel_text.text = panel_body()
	_t -= delta
	_animate(delta)
	if _t > 0.0:
		return
	_t = 0.5
	if not on or not _live():
		_show_litter(false)
		return
	if _built_day != Game.day:
		_new_day()
	_show_litter(not main.story.is_playing() and not main.title_on)
	_bin_check()
	_events_check()
	if show:
		_update_chip()
		_level_check()


func _place_chip() -> void:
	var cc: Control = main.hud.coin_chip
	var sz := chip.get_combined_minimum_size()
	chip.size = sz
	chip.position = Vector2(cc.global_position.x - sz.x - 8.0, cc.global_position.y + (cc.size.y - sz.y) * 0.5)
	if panel.visible:
		var ps := panel.get_combined_minimum_size()
		panel.size = ps
		var mm: Control = main.hud.minimap
		var right := mm.global_position.x - 10.0 if mm != null and mm.visible else cc.global_position.x + cc.size.x
		panel.position = Vector2(right - ps.x, chip.position.y + sz.y + 8.0)


func _update_chip() -> void:
	var lv := level()
	chip_name.text = "Town: " + level_name(lv)
	var lvls: Array = cfg["levels"]
	var lo := float(lvls[lv]["at"])
	var hi := float(lvls[lv + 1]["at"]) if lv + 1 < lvls.size() else 100.0
	chip_bar.value = clampf((score() - lo) / maxf(hi - lo, 0.01), 0.0, 1.0)
	chip.tooltip_text = "Town reputation: %s (%d of 100). Click for the breakdown." % [level_name(lv), int(score())]


func toggle_panel() -> void:
	if panel == null:
		return
	panel.visible = not panel.visible
	if panel.visible:
		panel_text.text = panel_body()
		_place_chip()


func shops_line() -> String:
	var pct := roundi((mult() - 1.0) * 100.0)
	if pct > 0:
		return "Shops pay you %d%% more" % pct
	if pct < 0:
		return "Shops pay you %d%% less" % -pct
	return "Shops pay you the usual"


func panel_body() -> String:
	var lines: Array = []
	lines.append("%s  ·  %d of 100" % [level_name(), int(score())])
	lines.append(shops_line())
	lines.append("")
	for r in breakdown():
		lines.append("%s:  %d of %d" % [r["name"], roundi(float(r["pts"])), int(r["cap"])])
	var s := st()
	lines.append("")
	lines.append("Litter lying about: %d   ·   picked up: %d   ·   in the bins: %d" % [pieces.size(), int(s["picked"]), int(s["binned"])])
	if int(s["carried"]) > 0:
		lines.append("Carrying %d to a bin" % int(s["carried"]))
	lines.append("Tidy streak: %d day%s   ·   grabber: %s" % [int(s["streak"]), "" if int(s["streak"]) == 1 else "s", "yes" if has_grabber() else "no (Steve sells one)"])
	var staff: Array = []
	for vid in s["jobs"]:
		staff.append("%s (%s)" % [_name_of(str(vid)), str(s["jobs"][vid].get("name", ""))])
	if not staff.is_empty():
		lines.append("Staff: " + ", ".join(staff))
	return "\n".join(lines)


func _key(keycode: int, _shift: bool) -> bool:
	if keycode == KEY_ESCAPE and panel != null and panel.visible:
		panel.visible = false
		return true
	return false


func _input(e: InputEvent) -> void: # Esc closes the breakdown before the Esc menu sees it
	if panel != null and panel.visible and e is InputEventKey and e.pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		panel.visible = false
		get_viewport().set_input_as_handled()


# --- levels and perks ------------------------------------------------------------------------------

func _level_check() -> void:
	var s := st()
	var lv := level()
	if lv <= int(s["level"]):
		s["level"] = maxi(int(s["level"]), 0)
		return
	for l in range(int(s["level"]) + 1, lv + 1):
		_gain(l)
	s["level"] = lv


func _gain(lv: int) -> void:
	var s := st()
	var lvl: Dictionary = cfg["levels"][lv]
	main.hud.announce("The town's reputation rose: %s!" % lvl["name"])
	main.audio.play("journal")
	if chip != null:
		chip.pivot_offset = chip.size * 0.5
		var tw := chip.create_tween()
		tw.tween_property(chip, "scale", Vector2(1.3, 1.3), 0.12)
		tw.tween_property(chip, "modulate", Color(1.6, 1.4, 0.8), 0.1)
		tw.tween_property(chip, "scale", Vector2.ONE, 0.3)
		tw.parallel().tween_property(chip, "modulate", Color.WHITE, 0.4)
	if (s["perks"] as Array).has(lv):
		return
	(s["perks"] as Array).append(lv)
	var perk: Dictionary = lvl.get("perk", {})
	if perk.is_empty():
		return
	var snap := ItemReveal.snap()
	if perk.has("given"):
		var g: Dictionary = Game.flag("given", {})
		g[str(perk["given"])] = int(g.get(str(perk["given"]), 0)) + 1
		Game.flags["given"] = g
	if perk.has("newcomers"):
		Game.flags["rep_newcomers"] = int(Game.flag("rep_newcomers", 0)) + int(perk["newcomers"])
	ItemReveal.grant(snap, "The town's thanks")
	if perk.has("line"):
		var who := str(cfg.get("speaker", "wren"))
		main.hud.show_dialogue(_name_of(who), -1, str(perk["line"]), who)


func _name_of(vid: String) -> String:
	var v = main._villager(vid) if main != null else null
	return v.display_name() if v != null else vid.capitalize()


# --- litter ----------------------------------------------------------------------------------------

func L(k: String, d: Variant) -> Variant:
	return (cfg.get("litter", {}) as Dictionary).get(k, d)


## The spots litter of day `d` may lie on: the town, and round each company's door.
func _areas() -> Array:
	var out: Array = [Town.TOWN.grow(-1.0)]
	if main.towngrowth != null:
		var r := float(L("near_company", 7.0))
		for f in main.towngrowth.shops():
			var dp: Vector3 = main.towngrowth.door_point(f)
			out.append(Rect2(dp.x - r, dp.z - r, r * 2.0, r * 2.0))
	return out


func ok_spot(p: Vector3) -> bool:
	return main._walkable(main._cell(p)) and not main.building_at(p)


## The pieces dropped on day `d`: [[key, pos, kind]], the same for the same day.
func dropped(d: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("litter/%d" % d)
	var co: int = main.towngrowth.shops().size() if main.towngrowth != null else 0
	var n := int(L("base", 3)) + int(round(co * (float(L("per_company", 1)) + float(L("per_newcomer", 0.5)))))
	if main.events != null and not main.events.event_for(d).is_empty():
		n += int(L("event_extra", 3))
	var areas := _areas()
	var out: Array = []
	for i in n:
		for _try in 12:
			var a: Rect2 = areas[rng.randi() % areas.size()]
			var p := Vector3(a.position.x + rng.randf() * a.size.x, 0.0, a.position.y + rng.randf() * a.size.y)
			if ok_spot(p):
				out.append(["%d:%d" % [d, i], p, rng.randi() % 4, rng.randf() * TAU])
				break
	return out


## The litter the town starts with (revival on): [[key "bl:i", pos, kind, turn]], the same every time,
## cleared only by picking it up. The square and the streets of Maple Grove.
func backlog() -> Array:
	var n := _backlog_n()
	var out: Array = []
	if n <= 0:
		return out
	var a := Town.TOWN.grow(-1.0)
	for i in n:
		# Each piece has its own stream, so its place never depends on whether another piece's tries were accepted.
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("litter/backlog/%d" % i)
		for _try in 20:
			var p := Vector3(a.position.x + rng.randf() * a.size.x, 0.0, a.position.y + rng.randf() * a.size.y)
			if ok_spot(p):
				out.append(["bl:%d" % i, p, rng.randi() % 4, rng.randf() * TAU])
				break
	return out


## Lying now: the last keep_days days' drops less what she picked, newest first, up to the cap.
func lying() -> Array:
	var gone: Dictionary = st()["gone"]
	var out: Array = []
	for back in int(L("keep_days", 3)):
		for e in dropped(Game.day - back):
			if not gone.has(e[0]):
				out.append(e)
	for e in backlog():
		if not gone.has(e[0]):
			out.append(e)
	return out.slice(0, _cap())


func _new_day() -> void:
	var s := st()
	var first := _built_day == -999
	_built_day = Game.day
	var gone: Dictionary = s["gone"]
	for k in gone.keys(): # forget picks older than anything still lying
		if not str(k).begins_with("bl:") and int(str(k).split(":")[0]) < Game.day - int(L("keep_days", 3)):
			gone.erase(k)
	if int(s["clean_day"]) != Game.day:
		var was_clean := pieces.size() == 0 and int(s["clean_day"]) == Game.day - 1 and not first
		s["clean"] = lerpf(float(s["clean"]), clean_now(), float(L("smooth", 0.4)))
		if was_clean:
			s["streak"] = int(s["streak"]) + 1
			add("tidy", minf(float(L("streak_points", 0.5)), float(L("streak_cap", 5)) - float((s["bonus"] as Dictionary).get("tidy", 0.0))))
		elif not first:
			s["streak"] = 0
		s["clean_day"] = Game.day
	rebuild_litter()


func rebuild_litter() -> void:
	for p in pieces:
		if is_instance_valid(p):
			p.queue_free()
	pieces.clear()
	for e in lying():
		var p := Litter.new()
		p.rep = self
		p.key = str(e[0])
		p.kind = int(e[2])
		main.add_child(p)
		p.position = e[1]
		p.rotation.y = float(e[3])
		p.build()
		pieces.append(p)


func clean_now() -> float:
	return clampf(1.0 - float(pieces.size()) / float(_cap()), 0.0, 1.0)


func clean() -> float:
	return clampf(0.5 * float(st()["clean"]) + 0.5 * clean_now(), 0.0, 1.0)


func _show_litter(want: bool) -> void:
	var far := true
	if want and main.player != null:
		var c := float(L("cull", 90.0))
		far = main.player.position.distance_to(Vector3(Town.TOWN.get_center().x, 0, Town.TOWN.get_center().y)) > c + 30.0
		for p in pieces:
			if is_instance_valid(p):
				p.visible = p.position.distance_to(main.player.position) < c
	if not want:
		for p in pieces:
			if is_instance_valid(p):
				p.visible = false
	if far:
		for p in pieces:
			if is_instance_valid(p):
				p.visible = false


func _animate(delta: float) -> void:
	for p in pieces:
		if is_instance_valid(p) and p.visible:
			p.spin(delta)


func has_grabber() -> bool:
	return Game.flag("rep_grabber") == true


## Picked up: by hand after the crouch, or at once with the grabber.
func pick(p) -> void:
	if not is_instance_valid(p) or not pieces.has(p):
		return
	var s := st()
	(s["gone"] as Dictionary)[p.key] = Game.day
	s["picked"] = int(s["picked"]) + 1
	s["carried"] = int(s["carried"]) + 1
	pieces.erase(p)
	p.queue_free()
	if main.audio != null:
		main.audio.play("needle_2", -2.0, 0.15)
	_thanks()


func pick_by_hand(p) -> void:
	if not is_instance_valid(p):
		return
	if has_grabber() and main.player.position.distance_to(p.position) <= float(L("grab_reach", 3.2)):
		pick(p)
		return
	main.player.start_activity("Picking up litter", float(L("hand_secs", 1.6)), func():
		Game.use_energy(float(L("hand_energy", 1.0)))
		pick(p))


## With the grabber in hand: a click on a piece within reach snaps it up (no ring, no walk).
func _unhandled_input(e: InputEvent) -> void:
	if not on or not has_grabber() or pieces.is_empty() or main.story.is_playing():
		return
	if main.dog != null and main.dog.controlled: # the dog has no grabber
		return
	var mb := e as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var p = piece_at_screen(cam, mb.position)
	if p != null and main.player.position.distance_to(p.position) <= float(L("grab_reach", 3.2)):
		grab(p)
		get_viewport().set_input_as_handled()


func piece_at_screen(cam: Camera3D, at: Vector2):
	var best = null
	var bd := 28.0
	for p in pieces:
		if is_instance_valid(p) and p.visible and not cam.is_position_behind(p.position):
			var d := cam.unproject_position(p.position + Vector3(0, 0.08, 0)).distance_to(at)
			if d < bd:
				bd = d
				best = p
	return best


func grab(p) -> void:
	main.player.face_point(p.position)
	pick(p)


## Within bin_reach of any trash can in town: what she carries goes in.
func _bin_check() -> void:
	var s := st()
	if int(s["carried"]) <= 0 or main.player == null:
		return
	for f in bins():
		if f.global_position.distance_to(main.player.position) < float(L("bin_reach", 2.6)):
			s["binned"] = int(s["binned"]) + int(s["carried"])
			main.hud.announce("Into the bin: %d piece%s of litter." % [int(s["carried"]), "" if int(s["carried"]) == 1 else "s"])
			s["carried"] = 0
			return


var _bins: Array = []
var _bins_day := -1


func bins() -> Array:
	if _bins_day != Game.day:
		_bins_day = Game.day
		_bins = main.find_children("*", "Node3D", true, false).filter(func(n): return n is Furniture and not n.is_ghost and n.item_id == "trash_can")
	return _bins.filter(func(n): return is_instance_valid(n))


func _thanks() -> void:
	var s := st()
	s["thanks_n"] = int(s["thanks_n"]) + 1
	var every := int(L("thanks_every", 12))
	if int(s["thanks_n"]) % every != 0:
		return
	var lines: Array = L("thanks", [])
	if lines.is_empty():
		return
	var t: Array = lines[(int(s["thanks_n"]) / every) % lines.size()]
	main.hud.show_dialogue(_name_of(str(t[0])), -1, str(t[1]), str(t[0]))


func _events_check() -> void:
	var s := st()
	if int(Game.flag("party_joined", 0)) == Game.day and int(s["event_day"]) != Game.day:
		s["event_day"] = Game.day
		s["events"] = int(s["events"]) + 1


# --- rows: the grabber at Steve's, jobs for the townsfolk -------------------------------------------

func _rows(v) -> Array:
	if not on or not _live():
		return []
	var out: Array = []
	if v.vid == "steve":
		var g: Dictionary = cfg.get("grabber", {})
		var price := int(g.get("price", 45))
		if has_grabber():
			out.append(main._shop(main._act("noop", "Litter grabber  (you have one)", false), "Tools", "", price))
		else:
			out.append(main._shop(main._act("rep_grabber", "Buy a litter grabber  (%dc)" % price, Game.coins >= price), "Tools", "", price))
	if str(v.vid).begins_with("tf_") and not (st()["jobs"] as Dictionary).has(v.vid):
		var co = job_company()
		if co != null and talk_days(v.vid) >= int((cfg["jobs"] as Dictionary).get("talk_days", 2)):
			out.append(main._act("rep_job", "Offer %s a job at %s…" % [_tf_name(v), company_name(co)], true))
	return out


func _tf_name(v) -> String:
	return str(v.title) if str(v.title) != "" else str(v.vid).substr(3).capitalize()


func _action(v, id: String) -> bool:
	if id == "talk" and str(v.vid).begins_with("tf_"):
		var t: Dictionary = st()["talks"]
		var r: Array = t.get(v.vid, [-1, 0])
		if int(r[0]) != Game.day:
			t[v.vid] = [Game.day, int(r[1]) + 1]
		return false
	if id == "rep_grabber":
		buy_grabber()
		return true
	if id == "rep_job":
		offer_job(v)
		return true
	return false


func buy_grabber() -> bool:
	var price := int((cfg.get("grabber", {}) as Dictionary).get("price", 45))
	if has_grabber() or Game.coins < price:
		return false
	if not Game.spend(price):
		return false
	Game.set_flag("rep_grabber", true)
	main.hud.announce("A litter grabber: click litter within a few steps to snap it up.")
	return true


func talk_days(vid: String) -> int:
	return int(((st()["talks"] as Dictionary).get(vid, [-1, 0]) as Array)[1])


func posts(f) -> int:
	var k := str(main.towngrowth.kind_of(f).get("id", ""))
	return int(((cfg["jobs"] as Dictionary).get("posts", {}) as Dictionary).get(k, 1))


func staff_at(f) -> int:
	var co := int(f.get_meta("co", -1))
	var n := 0
	for vid in st()["jobs"]:
		if int(st()["jobs"][vid].get("co", -2)) == co:
			n += 1
	return n


## The first company of hers with a free post, or null.
func job_company():
	if main.towngrowth == null:
		return null
	for f in main.towngrowth.shops():
		if staff_at(f) < posts(f):
			return f
	return null


func company_name(f) -> String:
	var r: Dictionary = main.towngrowth.record_of(int(f.get_meta("co", -1)))
	return str(r.get("name", main.towngrowth.kind_of(f).get("name", "your shop")))


func offer_job(v) -> bool:
	var f = job_company()
	var jc: Dictionary = cfg["jobs"]
	if f == null:
		main.hud.show_dialogue(_tf_name(v), -1, str(jc.get("full", "")), v.vid)
		return false
	st()["jobs"][v.vid] = {"co": int(f.get_meta("co", -1)), "kind": str(main.towngrowth.kind_of(f).get("id", "")), "name": company_name(f), "day": Game.day}
	var yes: Array = jc.get("yes", ["Yes."])
	main.hud.show_dialogue(_tf_name(v), -1, str(yes[(st()["jobs"] as Dictionary).size() % yes.size()]), v.vid)
	main.hud.announce("%s works at %s now. The town notices." % [_tf_name(v), company_name(f)])
	return true


## For the lead to wire into town_growth.gd commission_for(): 1 + sales_lift for each of its staff.
func sales_lift(f) -> float:
	return 1.0 + staff_at(f) * float((cfg["jobs"] as Dictionary).get("sales_lift", 0.05))


# --- objectives --------------------------------------------------------------------------------------

func _objectives() -> Array:
	if not on or not _live():
		return []
	var out: Array = []
	if pieces.size() >= int(L("heavy", 8)) and main.player != null:
		var near = null
		var bd := INF
		for p in pieces:
			if is_instance_valid(p):
				var d: float = p.position.distance_to(main.player.position)
				if d < bd:
					bd = d
					near = p
		out.append({"id": "rep_litter", "kind": "side", "text": "Tidy up Maple Grove: %d pieces of litter" % pieces.size(), "target": near})
	var f = job_company()
	if f != null:
		out.append({"id": "rep_job", "kind": "side", "text": "Find someone a job at %s" % company_name(f), "target": main.towngrowth.door_point(f)})
	return out.slice(0, 1) # one side line at a time (journey check)


# --- a piece of litter -------------------------------------------------------------------------------

class Litter extends Node3D:
	var rep
	var key := ""
	var kind := 0
	var _t := 0.0
	var _mesh: Node3D

	const NAMES := ["A paper cup", "A drinks can", "Crumpled paper", "A bottle"]

	func build() -> void:
		_mesh = Node3D.new()
		_mesh.scale = Vector3(2.6, 2.6, 2.6) # the whole piece, so its parts stay on the ground together: readable from the game's camera
		add_child(_mesh)
		match kind:
			0: # a paper cup on its side, white with a brown band
				_part(_cyl(0.035, 0.045, 0.11), Color(0.96, 0.95, 0.9), Vector3(0, 0.045, 0), Vector3(0, 0, 90))
				_part(_cyl(0.042, 0.043, 0.03), Color(0.55, 0.35, 0.2), Vector3(0.02, 0.045, 0), Vector3(0, 0, 90))
			1: # a red can on its side
				_part(_cyl(0.033, 0.033, 0.12), Color(0.82, 0.12, 0.12), Vector3(0, 0.034, 0), Vector3(0, 0, 90))
				_part(_cyl(0.034, 0.034, 0.012), Color(0.8, 0.8, 0.82), Vector3(0.055, 0.034, 0), Vector3(0, 0, 90))
			2: # a crumpled sheet
				var s := SphereMesh.new()
				s.radius = 0.06
				s.height = 0.09
				s.radial_segments = 7
				s.rings = 4
				_part(s, Color(0.98, 0.97, 0.93), Vector3(0, 0.04, 0), Vector3(20, 30, 10))
			_: # a green bottle on its side
				_part(_cyl(0.035, 0.035, 0.15), Color(0.2, 0.55, 0.3, 1.0), Vector3(0, 0.036, 0), Vector3(0, 0, 90))
				_part(_cyl(0.013, 0.02, 0.06), Color(0.2, 0.55, 0.3), Vector3(0.1, 0.036, 0), Vector3(0, 0, 90))
		# a soft glint ring under it so it reads from the game's camera
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.3 # wide enough to catch the eye from the game's camera over cobbles and grass (journey check)
		tm.outer_radius = 0.37
		ring.mesh = tm
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.albedo_color = Color(1.0, 0.92, 0.55, 0.55)
		rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		ring.material_override = rm
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position.y = 0.04
		ring.scale = Vector3(1, 0.1, 1)
		ring.name = "Glint"
		add_child(ring)
		var body := StaticBody3D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.4, 0.3, 0.4)
		cs.shape = bs
		cs.position.y = 0.15
		body.add_child(cs)
		body.set_meta("target", self)
		add_child(body)

	func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
		var c := CylinderMesh.new()
		c.top_radius = top
		c.bottom_radius = bottom
		c.height = h
		c.radial_segments = 10
		c.rings = 1
		return c

	func _part(m: Mesh, col: Color, at: Vector3, rot_deg: Vector3) -> void:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.5
		mat.emission_enabled = true
		mat.emission = col * 0.25
		mi.material_override = mat
		mi.position = at
		mi.rotation_degrees = rot_deg
		_mesh.add_child(mi)

	func spin(delta: float) -> void:
		_t += delta
		var g := get_node_or_null("Glint")
		if g:
			var a := 0.35 + 0.3 * sin(_t * 3.0 + float(kind))
			(g.material_override as StandardMaterial3D).albedo_color.a = a

	func display_name() -> String:
		return NAMES[kind % NAMES.size()]

	func ke_actions() -> Array:
		var lbl := "Snap it up with the grabber" if rep.has_grabber() else "Pick it up"
		return [{"id": "rep_pick", "label": lbl, "enabled": true}]

	func ke_action(id: String) -> void:
		if id == "rep_pick":
			rep.pick_by_hand(self)
