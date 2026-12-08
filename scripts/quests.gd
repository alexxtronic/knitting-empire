extends Node
## Side quests, Gran's bell, the rare coloured animals, two minigames and the story needles (2026-12-08,
## data/quests.json; Alex: "even more rare knitting needles ... silly elements like minigames and side
## quests (townsfolk ... want you to find a rare red animal ... giving you clues ... ringing a bell at a
## specific time of day"). Every line and number is a DRAFT.
##
## - The bell: `has_bell` (Act 2's letter sets it; Rowan lends his shepherd's bell from act1_done, the same
##   bell). N (Keys action "bell") or the ground ring's "Ring the bell" rings it out of doors: a sound, a ring
##   of light at her feet, `rang(pos, hour)` for anyone listening (the finale), and the hunts' answer.
## - Hunts (data "hunts"): an asker, two clue-givers, then the bell in a land at an hour. The animal is an
##   existing wildlife model tinted and glowing (`Curio`, never in wildlife.json), combed once for 5-star yarn,
##   kept in the Curiosities list. All six found: the bone needles.
## - Side quests: Giorgio's escaped starter Brenda (a flour trail), Barbara's fragile parcel to a hamlet
##   keeper (no running, no horse), Lars's lamb-naming quiz from what she has really seen.
## - Minigames: winding wool at Rosa's, counting sheep with Lars (quest_minigame_*.gd).
## - Needles: the flags needles_moonstone/starlight/evergreen (story) and needles_bone raise
##   empire.needle_floor() through `story_floor()`; not bag items.
## State: Game.flags["quests"] = {"salt", "hunts": {id: {"stage", "spot", "day"}}, "last_done", "curios":
## {id: {"day", "land"}}, "needles_seen": [], "brenda": {...}, "parcel": {...}, "quiz": {...}, "plays": {...}}.

signal rang(pos: Vector3, hour: float)

const Data = preload("res://scripts/data.gd")
const Keys = preload("res://scripts/keybinds.gd")
const OnlineStore = preload("res://scripts/online_store.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Stars = preload("res://scripts/stars.gd")
const KnitCraft = preload("res://scripts/knit_craft.gd")
const ItemReveal = preload("res://scripts/item_reveal.gd")
const MiniWind = preload("res://scripts/quest_minigame_wind.gd")
const MiniCount = preload("res://scripts/quest_minigame_count.gd")
const BELL_SOUND := "res://assets/audio/bell.wav"

## Off in the autotest but for its own check (scripts/checks/quests_check.gd, --only=quests).
static var on := true

var main: Node
var data := {}
var curio: Node3D = null # the animal that answered the bell, while it's out
var flour: Array = [] # the flour marks' nodes (Brenda's trail)
var brenda_jar: Node3D = null
var _bell_t := -100.0 # real seconds at the last ring
var _poll := 0.0
var _sfx: AudioStreamPlayer
var _layer: CanvasLayer
var mini: Control = null # the minigame open now
var curios_panel: PanelContainer
var _curios_label: RichTextLabel
var _clock_was := true
var last_line := "" # what the last ring said (for the check)


func _ready() -> void:
	name = "Quests"
	data = Data.load_json("quests")
	_sfx = AudioStreamPlayer.new()
	_sfx.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	if ResourceLoader.exists(BELL_SOUND):
		_sfx.stream = load(BELL_SOUND)
	add_child(_sfx)
	_layer = CanvasLayer.new()
	_layer.layer = 60
	add_child(_layer)
	_build_curios_panel()
	if main != null:
		main.extra_rows.append(rows_for)
		main.extra_actions.append(action)
		main.extra_ground_rows.append(ground_rows)
		main.extra_ground_actions.append(ground_action)
		main.extra_keys.append(key)
		main.extra_panels.append(panel_open)
		main.extra_objectives.append(objectives)


# --- state -------------------------------------------------------------------------------------

static func st() -> Dictionary:
	var s = Game.flags.get("quests", {})
	if not (s is Dictionary):
		s = {}
		Game.flags["quests"] = s
	if not s.has("salt"):
		s["salt"] = randi() % 1000000
	Game.flags["quests"] = s
	return s


static func _sub(key: String) -> Dictionary:
	var s := st()
	var d = s.get(key, {})
	if not (d is Dictionary):
		d = {}
	s[key] = d
	return d


static func now_h() -> float:
	return OnlineStore.now_h()


func L(key: String) -> String:
	return str(data.get("lines", {}).get(key, ""))


func B(key: String) -> String:
	return str(data.get("bell", {}).get(key, ""))


## Days since the quests first opened (the day after Act 1's guided part ended, or the first day seen).
func open_days() -> int:
	return Game.day - int(st().get("opened", Game.day))


func ready_for_play() -> bool:
	return on and Game.flag("act1_done") == true and main != null and not main.story.is_playing() and not main.sleeping and not main.title_on


# --- needles -----------------------------------------------------------------------------------

## The best floor among the story's pairs and the bone needles she has (0: none). empire.needle_floor().
static func story_floor() -> int:
	var best := 0
	for n in Data.load_json("quests").get("needles", []):
		if Game.flag(str(n.get("flag", ""))) == true:
			best = maxi(best, int(n.get("floor", 0)))
	return best


static func story_name() -> String:
	var best := 0
	var nm := ""
	for n in Data.load_json("quests").get("needles", []):
		if Game.flag(str(n.get("flag", ""))) == true and int(n.get("floor", 0)) > best:
			best = int(n.get("floor", 0))
			nm = str(n.get("name", ""))
	return nm.capitalize() if nm != "" else ""


func has_needles(id: String) -> bool:
	for n in data.get("needles", []):
		if str(n.get("id", "")) == id:
			return Game.flag(str(n.get("flag", ""))) == true
	return false


## A pair whose flag has just appeared: a toast and the journal chime (they aren't bag items, so the
## item reveal, which lists the bag, has nothing to show).
func _notice_needles() -> void:
	var s := st()
	var seen: Array = s.get("needles_seen", [])
	for n in data.get("needles", []):
		var id := str(n.get("id", ""))
		if Game.flag(str(n.get("flag", ""))) == true and not seen.has(id):
			seen.append(id)
			s["needles_seen"] = seen
			if main != null and main.hud != null:
				main.hud.click("journal")
				main.hud.show_toast(L("needles_got").format({"name": str(n.get("name", "")), "ease": KnitCraft.ease_text(int(n.get("floor", 1)))}))


# --- the bell ----------------------------------------------------------------------------------

static func has_bell() -> bool:
	return Game.flag("has_bell") == true


## "" if she can ring it now, else why not.
func ring_problem() -> String:
	if not has_bell():
		return B("busy")
	if not ready_for_play() or main.knit.active or main.panel_open():
		return B("busy")
	if main.dog != null and main.dog.controlled: # playing the dog: no bell (journey check)
		return B("dog")
	if main.building_at(main.player.position):
		return B("indoors")
	if Time.get_ticks_msec() / 1000.0 - _bell_t < float(data.get("bell", {}).get("cooldown", 3.0)):
		return B("rest")
	return ""


## Rings the bell where she stands. Returns whether it rang.
func ring() -> bool:
	var why := ring_problem()
	if why != "":
		last_line = why
		main.hud.show_toast(why)
		return false
	_bell_t = Time.get_ticks_msec() / 1000.0
	var pos: Vector3 = main.player.position
	_sfx.volume_db = float(data.get("bell", {}).get("volume_db", -3.0))
	if _sfx.stream != null:
		_sfx.play()
	st()["rings"] = int(st().get("rings", 0)) + 1
	_ring_fx(pos)
	rang.emit(pos, Game.hour)
	last_line = _answer(pos)
	if last_line != "":
		main.hud.show_toast(last_line)
	return true


func _ring_fx(pos: Vector3) -> void:
	var cfg: Dictionary = data.get("bell", {})
	var mi := MeshInstance3D.new()
	mi.name = "BellRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.92
	tm.outer_radius = 1.0
	tm.rings = 48
	mi.mesh = tm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.86, 0.45, 0.9)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(0.4, 0.05, 0.4)
	main.add_child(mi)
	mi.global_position = pos + Vector3(0, 0.12, 0)
	var secs := float(cfg.get("ring_secs", 1.6))
	var size := float(cfg.get("ring_size", 9.0))
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(size, 0.05, size), secs).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, secs)
	tw.chain().tween_callback(mi.queue_free)


func ground_rows(_g: Vector3) -> Array:
	if not on or Game.flag("act1_done") != true:
		return []
	var rows: Array = []
	if has_bell():
		var why := ring_problem()
		var r: Dictionary = main._act("q_ring", B("hint") + "  (" + Keys.key_name(Keys.bound("bell")) + ")", why == "" or why == B("rest"))
		if why != "" and why != B("rest"):
			r["hint"] = why
		rows.append(r)
		rows.append(main._act("q_curios", L("curios_row")))
	return rows


func ground_action(id: String, _g: Vector3) -> bool:
	match id:
		"q_ring":
			ring()
			return true
		"q_curios":
			open_curios()
			return true
	return false


func key(kc: int, _shift: bool) -> bool:
	if mini != null and mini.visible:
		mini.key(kc)
		return true
	if curios_panel.visible:
		if kc == KEY_ESCAPE:
			curios_panel.visible = false
		return true
	if not on or not has_bell() or Game.flag("act1_done") != true:
		return false
	if Keys.map(kc, ["world"]) == KEY_N and not main.panel_open() and not main.knit.active:
		ring()
		return true
	return false


func panel_open() -> bool:
	return (mini != null and mini.visible) or curios_panel.visible


# --- the hunts ---------------------------------------------------------------------------------

func hunts() -> Array:
	return data.get("hunts", [])


func hunt(id: String) -> Dictionary:
	for h in hunts():
		if str(h["id"]) == id:
			return h
	return {}


func hstate(id: String) -> Dictionary:
	var hs := _sub("hunts")
	var d = hs.get(id, {})
	if not (d is Dictionary):
		d = {}
	hs[id] = d
	return d


func stage(id: String) -> String:
	return str((_sub("hunts").get(id, {}) as Dictionary).get("stage", ""))


## The hunt under way (asked and not yet thanked for), or "".
func active_hunt() -> String:
	for h in hunts():
		var s := stage(str(h["id"]))
		if s != "" and s != "done":
			return str(h["id"])
	return ""


## The next hunt that may be offered now, or "".
func next_hunt() -> String:
	if active_hunt() != "" or not ready_for_play():
		return ""
	var last := int(st().get("last_done", int(st().get("opened", Game.day)) + int(data.get("first_hunt_after", 1)) - int(data.get("days_between", 3))))
	if Game.day - last < int(data.get("days_between", 3)):
		return ""
	for h in hunts():
		if stage(str(h["id"])) == "":
			return str(h["id"]) if Game.act >= int(h.get("act", 1)) else ""
	return ""


func land_name(land: String) -> String:
	if main != null and main.regions != null:
		return str(main.regions.display_name(land))
	return land.capitalize()


func hours_text(h: Dictionary) -> String:
	return "%s (%s to %s)" % [str(h.get("hours", "")), _clock(float(h["from"])), _clock(float(h["to"]))]


static func _clock(hr: float) -> String:
	var hh := int(floor(hr)) % 24
	var mm := int(round((hr - floor(hr)) * 60.0))
	var ap := "AM" if hh < 12 else "PM"
	var h12 := hh % 12
	if h12 == 0:
		h12 = 12
	return "%d:%02d %s" % [h12, mm, ap]


func _fmt(h: Dictionary, text: String) -> String:
	return text.format({"land": land_name(str(h.get("land", ""))), "name": str(h.get("name", "")), "hours": hours_text(h),
		"n": int(h.get("n", 1)), "fibre": _fibre_name(str(h.get("fibre", "")))})


func _fibre_name(id: String) -> String:
	if main != null and main.wildlife != null and main.wildlife.has_method("item_name"):
		return str(main.wildlife.item_name(id))
	return id.replace("_", " ")


static func in_hours(h: Dictionary, hr: float) -> bool:
	var f := float(h["from"])
	var t := float(h["to"])
	if f <= t:
		return hr >= f and hr < t
	return hr >= f or hr < t


## True if the window is nearer ahead of `hr` than behind it (so it's "too early").
static func early(h: Dictionary, hr: float) -> bool:
	var until := fposmod(float(h["from"]) - hr, 24.0)
	var since := fposmod(hr - float(h["to"]), 24.0)
	return until < since


## Where a hunt's animal answers, for a salt: open ground in its land's walk rect.
func spot_for(id: String, salt: int) -> Vector3:
	var h := hunt(id)
	var land := str(h.get("land", ""))
	var walk: Array = main.regions.defs.get(land, {}).get("walk", [0, 0, 10, 10])
	var r := Rect2(float(walk[0]), float(walk[1]), float(walk[2]), float(walk[3])).grow(-6.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:%s" % [salt, id])
	for i in 400:
		var p := Vector3(rng.randf_range(r.position.x, r.end.x), 0, rng.randf_range(r.position.y, r.end.y))
		if spot_ok(p):
			return p
	return Vector3(r.get_center().x, 0, r.get_center().y)


## Open ground away from Bretton Oaks, the hamlets, buildings, water and the farm (so ringing at home
## never seems to answer).
func spot_ok(p: Vector3) -> bool:
	if not main._walkable(main._cell(p)) or main.building_at(p):
		return false
	if main.get("suburb") != null and main.suburb.clears(p):
		return false
	if main.get("hamlets") != null and main.hamlets.clears(p):
		return false
	if main.regions.water_depth(p.x, p.z) > 0.0:
		return false
	if main.get("god") != null: # off the painted streets (Bretton Oaks' circle wherever Alex painted it), 6 m round
		for i in 9:
			var o := Vector3.ZERO if i == 8 else Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0)) * 6.0
			var surf := str(main.god.road_at(p.x + o.x, p.z + o.z))
			if surf != "" and surf != "grass":
				return false
	var hc: Vector2 = main.house_rect().get_center()
	return Vector2(p.x, p.z).distance_to(hc) > float(data.get("bell", {}).get("near", 28.0)) * 2.0


func spot(id: String) -> Vector3:
	var hs := hstate(id)
	if not hs.has("spot"):
		var p := spot_for(id, int(st()["salt"]))
		hs["spot"] = [p.x, p.z]
	var a: Array = hs["spot"]
	return Vector3(float(a[0]), 0, float(a[1]))


## Who she should talk to next on a hunt (a villager node), or null.
func next_giver(id: String) -> Node:
	var h := hunt(id)
	var s := stage(id)
	var givers: Array = h.get("givers", [])
	if s == "asked" and givers.size() > 0:
		return main._villager(str(givers[0]))
	if s == "clue2" and givers.size() > 1:
		return main._villager(str(givers[1]))
	if s == "found":
		return main._villager(str(h.get("asker", "")))
	return null


func _who(id: String) -> String:
	var v = main._villager(id)
	return str(v.display_name()) if v != null else id.capitalize()


## What the bell says at `pos` now; brings the animal if it's the place and the hour.
func _answer(pos: Vector3) -> String:
	var id := active_hunt()
	if id == "" or stage(id) != "hunting":
		return B("silence") if id != "" else ""
	var h := hunt(id)
	var sp := spot(id)
	var d := Vector2(pos.x, pos.z).distance_to(Vector2(sp.x, sp.z))
	var near := float(data.get("bell", {}).get("near", 28.0))
	var far := float(data.get("bell", {}).get("far", 95.0))
	var hr := Game.hour
	if d <= near and in_hours(h, hr):
		_bring(id, pos)
		return _fmt(h, B("came"))
	if d <= near:
		return _fmt(h, B("early") if early(h, hr) else B("late"))
	if d <= far and in_hours(h, hr):
		return B("far_off").format({"dir": _dir(pos, sp)})
	return B("silence")


static func _dir(from: Vector3, to: Vector3) -> String:
	var v := Vector2(to.x - from.x, to.z - from.z) # north is -z
	var a := fposmod(rad_to_deg(atan2(v.x, -v.y)), 360.0)
	var names := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	return names[int(round(a / 45.0)) % 8]


func _bring(id: String, pos: Vector3) -> void:
	if curio != null and is_instance_valid(curio):
		curio.queue_free()
	var h := hunt(id)
	var c := Curio.new()
	c.q = self
	c.hunt_id = id
	c.info = h
	main.add_child(c)
	var from := pos
	for i in 16: # set it out 7 m off on open ground, and let it walk up
		var a := TAU * i / 16.0
		var p := pos + Vector3(cos(a), 0, sin(a)) * 7.0
		if main._walkable(main._cell(p)):
			from = p
			break
	c.position = from
	c.goal = pos + (from - pos).normalized() * 1.8
	curio = c


## Combing the curio: 5-star yarn, the Curiosities list, and it trots off.
func comb_curio(c: Node3D) -> void:
	var id := str(c.hunt_id)
	var h := hunt(id)
	if stage(id) != "hunting":
		return
	Game.add_starred(str(h.get("fibre", "wool")), int(h.get("n", 1)), 5)
	hstate(id)["stage"] = "found"
	var cs := _sub("curios")
	cs[id] = {"day": Game.day, "land": str(h.get("land", ""))}
	main.hud.click("journal")
	main.hud.show_toast(_fmt(h, L("combed")))
	c.leave()
	if cs.size() >= hunts().size() and Game.flag("needles_bone") != true:
		Game.flags["needles_bone"] = true
		main.hud.show_toast(L("bone_got").format({"name": "bone needles"}))


# --- rows and actions on people ----------------------------------------------------------------

func rows_for(v) -> Array:
	if not on or Game.flag("act1_done") != true or v == null:
		return []
	var vid := str(v.vid)
	var out: Array = []
	if vid == "rowan" and not has_bell():
		out.append(main._act("q_lend_bell", B("lend_label")))
	var nh := next_hunt()
	if nh != "" and str(hunt(nh)["asker"]) == vid:
		out.append(main._act("q_hunt_ask:" + nh, L("hunt_row")))
	var ah := active_hunt()
	if ah != "":
		var g = next_giver(ah)
		if g != null and str(g.vid) == vid:
			if stage(ah) == "found":
				out.append(main._act("q_hunt_report:" + ah, _fmt(hunt(ah), L("hunt_report_row"))))
			else:
				out.append(main._act("q_hunt_clue:" + ah, _fmt(hunt(ah), L("hunt_clue_row"))))
	out.append_array(_side_rows(v))
	out.append_array(_mini_rows(v))
	return out


func action(v, id: String) -> bool:
	if not id.begins_with("q_"):
		return false
	if id == "q_lend_bell":
		Game.flags["has_bell"] = true
		st()["bell_from"] = "rowan"
		main._say(v, B("lend_line").format({"key": Keys.key_name(Keys.bound("bell"))}))
		main.hud.click("journal")
		main.hud.show_hint("bell", [Keys.key_name(Keys.bound("bell"))], "Ring the bell")
		return true
	var parts := id.split(":")
	var hid := parts[1] if parts.size() > 1 else ""
	match parts[0]:
		"q_hunt_ask":
			var h := hunt(hid)
			hstate(hid)["stage"] = "asked"
			hstate(hid)["day"] = Game.day
			spot(hid)
			main._say(v, _fmt(h, str(h.get("ask", ""))))
			main.hud.click("journal")
			return true
		"q_hunt_clue":
			var h := hunt(hid)
			var s := stage(hid)
			var clues: Array = h.get("clues", [])
			if s == "asked":
				hstate(hid)["stage"] = "clue2"
				main._say(v, _fmt(h, str(clues[0])))
			elif s == "clue2":
				hstate(hid)["stage"] = "hunting"
				main._say(v, _fmt(h, str(clues[1])))
				if not has_bell():
					main.hud.show_toast("You'll want a bell. Rowan has one.")
			return true
		"q_hunt_report":
			var h := hunt(hid)
			hstate(hid)["stage"] = "done"
			st()["last_done"] = Game.day
			main._say(v, _fmt(h, str(h.get("thanks", ""))))
			_reward(v, h.get("reward", {}), "quest_" + hid)
			return true
	return _side_action(v, id) or _mini_action(v, id)


## Friendship, reputation, a deed flag, a few coins (a goal-sized reward), things and a piece given free.
func _reward(v, r: Dictionary, deed: String) -> void:
	var snap: Dictionary = ItemReveal.snap()
	if v != null and int(r.get("friend", 0)) > 0:
		Game.add_friendship(str(v.vid), int(r["friend"]))
	if int(r.get("coins", 0)) > 0:
		Game.coins += int(r["coins"])
	var items: Dictionary = r.get("items", {})
	for it in items:
		Game.add_item(str(it), int(items[it]))
	var piece := str(r.get("piece", ""))
	if piece != "":
		var g: Dictionary = (Game.flag("given", {}) as Dictionary).duplicate()
		g[piece] = int(g.get(piece, 0)) + 1
		Game.flags["given"] = g
	Game.flags["deed_" + deed] = true # reputation.gd counts every deed_ flag once (no reputation.add on top)
	ItemReveal.grant(snap, str(v.display_name()) if v != null else "A thank-you")
	main.hud.click("journal")


# --- the side quests ---------------------------------------------------------------------------

func _cfg(id: String) -> Dictionary:
	return data.get(id, {})


func _side_rows(v) -> Array:
	var vid := str(v.vid)
	var out: Array = []
	var od := open_days()
	# Brenda
	var b := _cfg("brenda")
	var bs := _sub("brenda")
	if vid == str(b.get("giver")):
		if str(bs.get("stage", "")) == "" and od >= int(b.get("after_days", 0)):
			out.append(main._act("q_brenda_ask", str(b["row"])))
		elif str(bs.get("stage", "")) == "carrying":
			out.append(main._act("q_brenda_give", str(b["give_row"])))
	# the parcel
	var p := _cfg("parcel")
	var ps := _sub("parcel")
	var pst := str(ps.get("stage", ""))
	if vid == str(p.get("giver")):
		if (pst == "" and od >= int(p.get("after_days", 0))) or (pst == "failed_told" and int(ps.get("day", 0)) < Game.day):
			out.append(main._act("q_parcel_ask", str(p["row"])))
		elif pst == "failed" or pst == "delivered":
			out.append(main._act("q_parcel_back", "Tell Barbara about the parcel"))
	if pst == "carrying" and vid == str(ps.get("to", "")):
		out.append(main._act("q_parcel_hand", str(p["hand_row"])))
	# the quiz
	var z := _cfg("quiz")
	var zs := _sub("quiz")
	if vid == str(z.get("giver")) and not bool(zs.get("won", false)) and od >= int(z.get("after_days", 0)):
		if int(zs.get("day", -1)) == Game.day and int(zs.get("q", -1)) < 0:
			out.append(main._act("noop", str(z["done_today"]), false))
		elif int(zs.get("q", -1)) >= 0 and int(zs.get("day", -1)) == Game.day:
			var q := int(zs["q"])
			for n in quiz_options(q):
				var r: Dictionary = main._act("q_quiz_ans:%d" % int(n), str(z["answer"]).format({"n": int(n)}))
				r["group"] = str((z["questions"] as Array)[q])
				out.append(r)
		else:
			out.append(main._act("q_quiz_ask", str(z["row"])))
	return out


func _side_action(v, id: String) -> bool:
	var parts := id.split(":")
	match parts[0]:
		"q_brenda_ask":
			_start_brenda(v)
			main._say(v, str(_cfg("brenda")["ask"]))
			return true
		"q_brenda_give":
			_sub("brenda")["stage"] = "done"
			main._say(v, str(_cfg("brenda")["thanks"]))
			_reward(v, _cfg("brenda").get("reward", {}), "quest_brenda")
			return true
		"q_parcel_ask":
			var p := _cfg("parcel")
			if Game.hour > float(p.get("latest_start", 15.0)):
				main._say(v, str(p["late_start"]))
				return true
			var k = parcel_keeper()
			if k == null:
				main._say(v, str(p["late_start"]))
				return true
			var ps := _sub("parcel")
			ps["stage"] = "carrying"
			ps["to"] = str(k.vid)
			ps["by"] = float(Game.day - 1) * 24.0 + float(p.get("deadline", 20.0))
			ps["day"] = Game.day
			main._say(v, str(p["ask"]).format({"who": str(k.display_name()), "where": land_name(main.regions.region_at(k.global_position.x, k.global_position.z))}))
			main.hud.click("journal")
			return true
		"q_parcel_hand":
			var ps := _sub("parcel")
			ps["stage"] = "delivered"
			main._say(v, str(_cfg("parcel")["delivered"]))
			main.hud.click("journal")
			return true
		"q_parcel_back":
			var ps := _sub("parcel")
			if str(ps.get("stage")) == "delivered":
				ps["stage"] = "done"
				main._say(v, str(_cfg("parcel")["thanks"]))
				_reward(v, _cfg("parcel").get("reward", {}), "quest_parcel")
			else:
				ps["stage"] = "failed_told"
				ps["day"] = Game.day
				main._say(v, str(_cfg("parcel")["failed"]))
			return true
		"q_quiz_ask":
			var zs := _sub("quiz")
			zs["day"] = Game.day
			zs["q"] = 0
			main._say(v, str(_cfg("quiz")["ask"]) + "  " + str((_cfg("quiz")["questions"] as Array)[0]))
			return true
		"q_quiz_ans":
			var zs := _sub("quiz")
			var q := int(zs.get("q", 0))
			var right := quiz_answer(q)
			var z := _cfg("quiz")
			if int(parts[1]) != right:
				zs["q"] = -1
				main._say(v, str(z["wrong"]).format({"n": right}))
				return true
			if q + 1 >= (z["questions"] as Array).size():
				zs["q"] = -1
				zs["won"] = true
				var names: Array = z.get("names", ["Duchess"])
				var nm := str(names[(Game.day + int(st()["salt"])) % names.size()])
				zs["name"] = nm
				main._say(v, str(z["won"]).format({"name": nm}))
				_reward(v, z.get("reward", {}), "quest_quiz")
			else:
				zs["q"] = q + 1
				main._say(v, str(z["right"]) + "  " + str((z["questions"] as Array)[q + 1]))
			return true
	return false


## The true answer to quiz question q, from what she has really seen.
func quiz_answer(q: int) -> int:
	var guide: Dictionary = Game.flags.get("guide", {})
	match q:
		0:
			var n := 0
			for k in guide:
				if (guide[k] as Dictionary).has("seen"):
					n += 1
			return n
		1:
			var n := 0
			for k in guide:
				n += int((guide[k] as Dictionary).get("caught", 0))
			return n
		_:
			return Game.sheep_count


func quiz_options(q: int) -> Array:
	var a := quiz_answer(q)
	var opts := [a, a + 1 + (Game.day % 2), maxi(0, a - 1) if a > 0 else a + 3]
	if opts[2] == opts[0]:
		opts[2] = a + 4
	var rot := (Game.day + q) % 3
	return opts.slice(rot) + opts.slice(0, rot)


## The keeper of a hamlet she has found nearest the town (or Thistle's, else any), for Barbara's parcel.
func parcel_keeper() -> Node:
	var hm = main.get("hamlets")
	if hm == null or hm.keepers.is_empty():
		return null
	var best: Node = null
	var bd := INF
	for k in hm.keepers:
		if not is_instance_valid(k):
			continue
		var found: bool = hm.is_found(str(k.hamlet_id))
		var d: float = k.global_position.length() + (0.0 if found else 10000.0)
		if d < bd:
			bd = d
			best = k
	return best


func _start_brenda(v) -> void:
	var b := _cfg("brenda")
	var bs := _sub("brenda")
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("brenda:%d" % int(st()["salt"]))
	var p: Vector3 = v.global_position
	var pts: Array = []
	var ang := rng.randf() * TAU
	for i in int(b.get("spots", 6)):
		var placed := false
		for t in 24:
			var a := ang + (rng.randf() - 0.5) * (0.9 + t * 0.25)
			var q := p + Vector3(cos(a), 0, sin(a)) * float(b.get("step", 13.0))
			if main._walkable(main._cell(q)) and not main.building_at(q) and not main._find_path(p, q).is_empty():
				ang = a
				p = q
				placed = true
				break
		if not placed:
			p = main._open_near(p, 4.0)
		pts.append([p.x, p.z])
	bs["stage"] = "trail"
	bs["pts"] = pts
	bs["next"] = 0
	_draw_trail()


func _draw_trail() -> void:
	for n in flour:
		if is_instance_valid(n):
			n.queue_free()
	flour.clear()
	if brenda_jar != null and is_instance_valid(brenda_jar):
		brenda_jar.queue_free()
	brenda_jar = null
	var bs := _sub("brenda")
	if str(bs.get("stage", "")) != "trail":
		return
	var pts: Array = bs.get("pts", [])
	var nx := int(bs.get("next", 0))
	for i in pts.size():
		if i < nx - 1 or i > nx:
			continue
		var at := Vector3(float(pts[i][0]), 0.02, float(pts[i][1]))
		if i == pts.size() - 1 and i == nx:
			brenda_jar = BrendaJar.new()
			brenda_jar.q = self
			main.add_child(brenda_jar)
			brenda_jar.position = at
		else:
			var spot_n := Node3D.new()
			spot_n.name = "FlourSpot"
			main.add_child(spot_n)
			spot_n.position = at
			Catalog.cyl(spot_n, 0.55, 0.6, 0.02, Vector3.ZERO, Color(0.98, 0.96, 0.9))
			Catalog.ball(spot_n, 0.08, Vector3(0.35, 0.02, 0.2), Color(0.98, 0.96, 0.9), Vector3(1, 0.3, 1))
			Catalog.ball(spot_n, 0.06, Vector3(-0.3, 0.02, -0.25), Color(0.98, 0.96, 0.9), Vector3(1, 0.3, 1))
			flour.append(spot_n)


func pick_brenda() -> void:
	var bs := _sub("brenda")
	bs["stage"] = "carrying"
	main.hud.show_toast(str(_cfg("brenda")["found"]))
	main.hud.click("journal")
	_draw_trail()


func _tick_side() -> void:
	# Brenda's trail: walking over the next mark
	var bs := _sub("brenda")
	if str(bs.get("stage", "")) == "trail":
		var pts: Array = bs.get("pts", [])
		var nx := int(bs.get("next", 0))
		if flour.is_empty() and brenda_jar == null:
			_draw_trail()
		if nx < pts.size() - 1:
			var at := Vector3(float(pts[nx][0]), 0, float(pts[nx][1]))
			var pp: Vector3 = main.player.position
			if Vector2(pp.x, pp.z).distance_to(Vector2(at.x, at.z)) < float(_cfg("brenda").get("reach", 2.2)):
				bs["next"] = nx + 1
				main.hud.show_toast(str(_cfg("brenda")["spot"]).format({"n": nx + 1, "of": pts.size()}))
				_draw_trail()
	# the parcel: no running, no riding, before the deadline
	var ps := _sub("parcel")
	if str(ps.get("stage", "")) == "carrying":
		var why := ""
		if main.player.riding:
			why = "broke_ride"
		elif main.player.running and main.player.speed > main.player.walk_speed * 1.15:
			why = "broke_run"
		elif now_h() > float(ps.get("by", 0.0)):
			why = "too_late"
		if why != "":
			ps["stage"] = "failed"
			main.hud.show_toast(str(_cfg("parcel")[why]))


# --- minigames ---------------------------------------------------------------------------------

func _plays_left(id: String) -> int:
	var pl := _sub("plays")
	var rec: Dictionary = pl.get(id, {})
	var cfg: Dictionary = data.get("minigames", {}).get(id, {})
	if int(rec.get("day", -1)) != Game.day:
		return int(cfg.get("plays_a_day", 3))
	return int(cfg.get("plays_a_day", 3)) - int(rec.get("n", 0))


func _mini_rows(v) -> Array:
	var out: Array = []
	var mg: Dictionary = data.get("minigames", {})
	for id in ["wind", "count"]:
		var cfg: Dictionary = mg.get(id, {})
		if str(v.vid) == str(cfg.get("host", "")):
			var left := _plays_left(id)
			var r: Dictionary = main._act("q_mini:" + id, str(cfg["row"]).format({"left": left}), left > 0)
			if left <= 0:
				r["hint"] = str(cfg.get("none", ""))
			out.append(r)
	return out


func _mini_action(v, id: String) -> bool:
	var parts := id.split(":")
	if parts[0] != "q_mini":
		return false
	open_mini(parts[1], v)
	return true


func open_mini(id: String, host) -> bool:
	if _plays_left(id) <= 0:
		main.hud.show_toast(str(data["minigames"][id].get("none", "")))
		return false
	if mini != null and is_instance_valid(mini):
		mini.queue_free()
	mini = (MiniWind.new() if id == "wind" else MiniCount.new()) as Control
	mini.q = self
	mini.cfg = data["minigames"][id]
	mini.game_id = id
	mini.host = host
	_layer.add_child(mini)
	_clock_was = Game.time_running
	Game.time_running = false
	mini.begin()
	return true


## The minigame ended: `grade` is "great", "good", "poor" or "" (quit with Esc: nothing counted).
func mini_done(grade: String) -> void:
	var id := str(mini.game_id)
	var host = mini.host
	Game.time_running = _clock_was
	mini.visible = false
	mini.queue_free()
	mini = null
	if grade == "":
		return
	var pl := _sub("plays")
	var rec: Dictionary = pl.get(id, {})
	if int(rec.get("day", -1)) != Game.day:
		rec = {"day": Game.day, "n": 0}
	rec["n"] = int(rec["n"]) + 1
	rec["best"] = grade if grade == "great" else str(rec.get("best", grade))
	pl[id] = rec
	var r: Dictionary = data["minigames"]["reward"].get(grade, {})
	if host != null:
		Game.add_friendship(str(host.vid), int(r.get("friend", 0)))
	Game.add_need("happiness", float(r.get("happy", 0)))
	if int(r.get("rep", 0)) > 0 and main.get("reputation") != null and main.reputation.has_method("add"):
		main.reputation.add("minigame_" + id, float(r["rep"]))
	if host != null:
		main._say(host, str(data["minigames"][id].get(grade, "")))


# --- the Curiosities panel ---------------------------------------------------------------------

func _build_curios_panel() -> void:
	curios_panel = PanelContainer.new()
	curios_panel.visible = false
	curios_panel.set_anchors_preset(Control.PRESET_CENTER)
	curios_panel.custom_minimum_size = Vector2(460, 360)
	curios_panel.position = Vector2(-230, -180)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.09, 0.07, 0.94)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(18)
	sb.border_color = Color(0.85, 0.7, 0.4)
	sb.set_border_width_all(2)
	curios_panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	curios_panel.add_child(vb)
	_curios_label = RichTextLabel.new()
	_curios_label.bbcode_enabled = true
	_curios_label.fit_content = true
	_curios_label.custom_minimum_size = Vector2(420, 280)
	vb.add_child(_curios_label)
	var close := Button.new()
	close.text = "Close  (Esc)"
	close.pressed.connect(func(): curios_panel.visible = false)
	vb.add_child(close)
	_layer.add_child(curios_panel)


func open_curios() -> void:
	var cs := _sub("curios")
	var t := "[center][b][font_size=24]%s[/font_size][/b][/center]\n\n" % L("curios_title")
	for h in hunts():
		var id := str(h["id"])
		if cs.has(id):
			var c: Dictionary = cs[id]
			t += "[color=%s]●[/color]  [b]%s[/b], %s, day %d\n" % [str(h.get("glow", "#ffffff")), str(h["name"]).capitalize(), land_name(str(c.get("land", ""))), int(c.get("day", 0))]
		else:
			t += "[color=#6b5d4f]●  %s[/color]\n" % L("curios_unknown")
	if cs.is_empty():
		t += "\n[i]%s[/i]" % L("curios_empty")
	_curios_label.text = t
	curios_panel.position = (curios_panel.get_viewport_rect().size - curios_panel.custom_minimum_size) * 0.5
	curios_panel.visible = true


# --- objectives --------------------------------------------------------------------------------

func objectives() -> Array:
	if not on or Game.flag("act1_done") != true:
		return []
	var out: Array = []
	var ah := active_hunt()
	if ah != "":
		var h := hunt(ah)
		var s := stage(ah)
		if s == "hunting":
			var walk: Array = main.regions.defs.get(str(h["land"]), {}).get("walk", [0, 0, 1, 1])
			var mid := Vector3(float(walk[0]) + float(walk[2]) * 0.5, 0, float(walk[1]) + float(walk[3]) * 0.5)
			out.append({"id": "quest_hunt:" + ah, "kind": "side", "text": _fmt(h, L("obj_hunt")), "target": mid})
		else:
			var g = next_giver(ah)
			if g != null:
				var key_l := "obj_report" if s == "found" else "obj_clue"
				out.append({"id": "quest_hunt:" + ah, "kind": "side", "text": _fmt(h, L(key_l)).format({"who": str(g.display_name())}), "target": g})
	else: # a hunt waiting to be offered: point at its asker, or nobody would know to ask (journey check)
		var nh := next_hunt()
		if nh != "":
			var a = main._villager(str(hunt(nh).get("asker", "")))
			if a != null:
				out.append({"id": "quest_offer:" + nh, "kind": "side", "text": str(L("obj_offer")).format({"who": str(a.display_name())}), "target": a})
	var bs := _sub("brenda")
	match str(bs.get("stage", "")):
		"trail":
			var pts: Array = bs.get("pts", [])
			var nx := mini_i(int(bs.get("next", 0)), pts.size() - 1)
			if nx >= 0:
				out.append({"id": "quest_brenda", "kind": "side", "text": str(_cfg("brenda")["obj_trail"]).format({"n": nx, "of": pts.size()}),
					"target": Vector3(float(pts[nx][0]), 0, float(pts[nx][1]))})
		"carrying":
			out.append({"id": "quest_brenda", "kind": "side", "text": str(_cfg("brenda")["obj_back"]), "target": main._villager("giorgio")})
	var ps := _sub("parcel")
	match str(ps.get("stage", "")):
		"carrying":
			var k = _keeper(str(ps.get("to", "")))
			if k != null:
				var hm = main.hamlets
				var tgt: Variant = k
				if not hm.is_found(str(k.hamlet_id)): # never a hidden hamlet's exact spot: its land's middle
					var land := str(main.regions.region_at(k.global_position.x, k.global_position.z))
					var w: Array = main.regions.defs.get(land, {}).get("walk", [k.global_position.x, k.global_position.z, 0, 0])
					tgt = Vector3(float(w[0]) + float(w[2]) * 0.5, 0, float(w[1]) + float(w[3]) * 0.5)
				out.append({"id": "quest_parcel", "kind": "side", "text": str(_cfg("parcel")["obj"]).format({"who": str(k.display_name())}), "target": tgt})
		"failed":
			out.append({"id": "quest_parcel", "kind": "side", "text": str(_cfg("parcel")["obj_back"]), "target": main._villager("barbara")})
		"delivered":
			out.append({"id": "quest_parcel", "kind": "side", "text": str(_cfg("parcel")["obj_done"]), "target": main._villager("barbara")})
	return out.slice(0, 1) # one side line at a time, so the quests don't flood the list (journey check)


static func mini_i(a: int, b: int) -> int:
	return a if a < b else b


func _keeper(vid: String) -> Node:
	var hm = main.get("hamlets")
	if hm == null:
		return null
	for k in hm.keepers:
		if is_instance_valid(k) and str(k.vid) == vid:
			return k
	return null


# --- every frame -------------------------------------------------------------------------------

var _state_seen = null # the quests dictionary last seen: another one means a load or a new game


func _process(delta: float) -> void:
	if not on or main == null:
		return
	var cur = Game.flags.get("quests", null)
	if cur == null or not is_same(cur, _state_seen):
		_state_seen = st()
		reset()
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = 0.25
	_notice_needles()
	if Game.flag("act1_done") == true and not st().has("opened"):
		st()["opened"] = Game.day
	if Game.flag("a2_gran_letter") == true and Game.flag("has_bell") != true:
		Game.flags["has_bell"] = true # Gran's letter gives the bell (the story)
	if Game.flag("a2_gran_letter") == true and str(st().get("bell_from", "")) == "rowan" and not bool(st().get("bell_told", false)):
		st()["bell_told"] = true
		main.hud.show_toast(B("gran_line"))
	if Game.flag("act1_done") != true or main.story.is_playing():
		return
	_tick_side()


## A load or a new game: the trail and any animal out are put back as the state has them.
func reset() -> void:
	if curio != null and is_instance_valid(curio):
		curio.queue_free()
	curio = null
	_draw_trail()


# --- the animal that answers -------------------------------------------------------------------

class Curio extends Node3D:
	var q
	var hunt_id := ""
	var info: Dictionary = {}
	var goal := Vector3.ZERO
	var _anim: AnimationPlayer
	var _leaving := false
	var _model: Node3D
	var glow: MeshInstance3D

	func _ready() -> void:
		name = "Curio_" + hunt_id
		_model = Catalog.model(str(info.get("model", "")), self)
		if _model != null:
			_model.scale *= float(info.get("scale", 1.0))
			_tint(_model)
			var aps := _model.find_children("*", "AnimationPlayer", true, false)
			if not aps.is_empty():
				_anim = aps[0] as AnimationPlayer
				for n in ["Idle", "Walk"]:
					if _anim.has_animation(n):
						_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
				if _anim.has_animation("Walk"):
					_anim.play("Walk")
		var body := StaticBody3D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var s := float(info.get("click", 0.5))
		bs.size = Vector3(s * 1.0, s * 1.2, s * 1.6)
		cs.shape = bs
		cs.position.y = s * 0.6
		body.add_child(cs)
		body.set_meta("target", self)
		add_child(body)
		_glow(s)

	func _tint(m: Node3D) -> void:
		var tint := Color.html(str(info.get("tint", "#ffffff")))
		var bright := float(info.get("brighten", 0.18))
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var inst := mi as MeshInstance3D
			if inst.mesh == null:
				continue
			for i in inst.mesh.get_surface_count():
				var mat := inst.get_active_material(i)
				if mat is StandardMaterial3D:
					var own := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
					own.albedo_color = own.albedo_color * tint
					if bool(info.get("flat", false)): # a white one: the coat's own colour can't be tinted pale, so it goes plain
						own.albedo_texture = null
						own.albedo_color = tint
					own.emission_enabled = true
					own.emission = tint
					own.emission_energy_multiplier = bright
					if own.albedo_texture != null: # glow through the coat's own map, so its fur and face keep their detail (journey check)
						own.emission_texture = own.albedo_texture
					inst.set_surface_override_material(i, own)

	func _glow(s: float) -> void:
		glow = MeshInstance3D.new()
		glow.name = "CurioGlow"
		var qm := QuadMesh.new()
		var size := maxf(1.4, s * 3.2)
		qm.size = Vector2(size, size)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = Stars._halo()
		m.proximity_fade_enabled = true
		m.proximity_fade_distance = 0.6
		var c := Color.html(str(info.get("glow", "#ffd75a")))
		c.a = 0.55
		m.albedo_color = c
		qm.material = m
		glow.mesh = qm
		glow.position.y = size * 0.3
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glow)
		var tw := glow.create_tween().set_loops()
		tw.tween_property(glow, "scale", Vector3.ONE * 1.15, 1.2).set_trans(Tween.TRANS_SINE)
		tw.tween_property(glow, "scale", Vector3.ONE, 1.2).set_trans(Tween.TRANS_SINE)

	func display_name() -> String:
		return str(info.get("name", "")).capitalize() + "  ★★★★★"

	func ke_actions() -> Array:
		if _leaving:
			return []
		var n := int(info.get("n", 1))
		return [q.main._act("q_comb", q.L("comb_row").format({"n": n, "fibre": q._fibre_name(str(info.get("fibre", "")))})),
			q.main._act("q_watch", q.L("watch_row"))]

	func ke_action(id: String) -> void:
		match id:
			"q_comb":
				if _leaving:
					return
				q.main.player.start_activity("Combing", 2.0, Callable(q, "comb_curio").bind(self))
			"q_watch":
				Game.add_need("happiness", 3.0)
				q.main.hud.show_toast(q.L("watch"))

	func leave() -> void:
		_leaving = true
		var pp: Vector3 = q.main.player.position
		var away: Vector3 = position + (position - pp).normalized() * 14.0
		goal = away
		var tw := create_tween()
		tw.tween_interval(5.0)
		tw.tween_property(self, "scale", Vector3.ONE * 0.01, 1.2)
		tw.tween_callback(queue_free)

	func _process(delta: float) -> void:
		var to := goal - position
		to.y = 0.0
		if to.length() > 0.15:
			var runs: bool = info.has("run") and _anim != null and _anim.has_animation("Run")
			var loop := "Run" if runs else "Walk"
			var sp := float(info.get("run" if runs else "walk", 0.4)) * float(info.get("scale", 1.0)) # the loop's own stride: no sliding feet
			position += to.normalized() * minf(sp * delta, to.length())
			rotation.y = lerp_angle(rotation.y, atan2(to.x, to.z), minf(1.0, delta * 6.0))
			if _anim and _anim.has_animation(loop) and _anim.current_animation != loop:
				_anim.play(loop)
		elif _anim and _anim.has_animation("Idle") and _anim.current_animation != "Idle":
			_anim.play("Idle")
		if q.main.regions != null:
			position.y = float(q.main.regions.ground_y(position.x, position.z))


class BrendaJar extends Node3D:
	var q

	func _ready() -> void:
		name = "Brenda"
		Catalog.cyl(self, 0.11, 0.12, 0.24, Vector3(0, 0.12, 0), Color(0.75, 0.88, 0.9, 1.0))
		Catalog.ball(self, 0.14, Vector3(0, 0.3, 0), Color(0.96, 0.92, 0.8), Vector3(1, 0.7, 1))
		Catalog.ball(self, 0.05, Vector3(0.09, 0.36, 0.03), Color(0.98, 0.96, 0.88))
		Catalog.ball(self, 0.035, Vector3(-0.06, 0.38, -0.05), Color(0.98, 0.96, 0.88))
		Catalog.cyl(self, 0.6, 0.62, 0.02, Vector3(0, 0.01, 0), Color(0.98, 0.96, 0.9))
		var body := StaticBody3D.new()
		body.collision_layer = 2
		body.collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.6, 0.6, 0.6)
		cs.shape = bs
		cs.position.y = 0.3
		body.add_child(cs)
		body.set_meta("target", self)
		add_child(body)
		var tw := create_tween().set_loops() # she breathes
		tw.tween_property(self, "scale", Vector3(1.0, 1.08, 1.0), 0.9).set_trans(Tween.TRANS_SINE)
		tw.tween_property(self, "scale", Vector3.ONE, 0.9).set_trans(Tween.TRANS_SINE)

	func display_name() -> String:
		return "Brenda, a sourdough starter"

	func ke_actions() -> Array:
		return [q.main._act("q_brenda_pick", str(q._cfg("brenda")["found_row"]))]

	func ke_action(id: String) -> void:
		if id == "q_brenda_pick":
			q.pick_brenda()
