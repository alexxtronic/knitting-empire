extends Node3D
## The giant of Larkspur Downs (data/giant.json, 2026-12-01): a one-eyed giant who knows where the
## cashmere goats graze. For a price he tells her where (`Game.flags["goat_area_known"]`, a gold circle
## on the minimap: draw_on_map()) and, each day, for a smaller one, when they'll be out today
## (`Game.flags["goat_hint"]` = {"day", "from", "to"}).
##
## The goat is the goat session's: its area and hours come from Wildlife.goat_area() and
## Wildlife.goat_hours(day) when they exist (has_method), else from data/wildlife.json's
## "cashmere_goat" "graze" / "time_of_day", else from this file's fallbacks. Nothing here writes them.
##
## He is a Giant (villager.gd with his own menu, like the hamlet keepers): never in main.villagers, so
## no story scene, gift, job or sweater sale reaches him. Built after the grid (apply(), from main).

const Data = preload("res://scripts/data.gd")

static var on := true # off in the autotest but for its own check (giant_check.gd)

var main
var data: Dictionary = {}
var giant # Giant
var _t := 0.0


func _ready() -> void:
	data = Data.load_json("giant")


func cfg(key: String, default = null):
	return data.get(key, default)


## Builds him (only while `on`), on the open cell nearest his spot. A load reloads the scene.
func apply() -> void:
	if giant != null and is_instance_valid(giant):
		giant.queue_free()
	giant = null
	if not on:
		return
	var g := Giant.new()
	g.ctl = self
	g.setup("giant", str(cfg("name", "Giant")), "", "", spot(), {"model": "giant", "scale": float(cfg("scale", 1.8))})
	g.job = str(cfg("title", ""))
	g.roam = Vector2(0.3, 0.3)
	g.rest_yaw = deg_to_rad(float(cfg("yaw", 180.0)))
	g.rotation.y = float(g.rest_yaw)
	main.add_child(g)
	if g.tag:
		g.tag.text = g.display_name()
	giant = g


## Where he stands: the open cell nearest `spot` in the data.
func spot() -> Vector3:
	var s: Array = cfg("spot", [196.0, -46.0])
	var p := Vector3(float(s[0]), 0, float(s[1]))
	if main != null and main.has_method("_nearest_walkable"):
		var c = main._nearest_walkable(main._cell(p), p)
		if c != null:
			p = main._cell_center(c)
	return Vector3(p.x, 0, p.z)


func _process(delta: float) -> void:
	if giant == null or not is_instance_valid(giant) or main == null or main.player == null:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var eye: Vector3 = main.cam.global_position if main.cam else main.player.position
	var d := minf(_flat(giant.position, main.player.position), _flat(giant.position, eye))
	giant.visible = d < 150.0 and not main.story.is_playing() and not main.title_on
	giant.process_mode = Node.PROCESS_MODE_INHERIT if giant.visible else Node.PROCESS_MODE_DISABLED


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- the goat: read from the goat session's code and data, with fallbacks -----------------------

## {"x", "z", "r", "land"}: where the cashmere goats graze.
func goat_area() -> Dictionary:
	if main != null and main.wildlife != null and main.wildlife.has_method("goat_area"):
		var a = main.wildlife.goat_area()
		if a is Dictionary and not a.is_empty():
			return a
	var g = _goat_entry().get("graze", null)
	if g is Dictionary and not g.is_empty():
		return g
	return cfg("fallback_area", {"x": 236.0, "z": -78.0, "r": 14.0, "land": "downs"})


## Vector2i(from hour, to hour): when they're out on game day `day` (the same day, the same answer).
func goat_hours(day: int) -> Vector2i:
	if main != null and main.wildlife != null and main.wildlife.has_method("goat_hours"):
		var h = main.wildlife.goat_hours(day)
		if h is Vector2i:
			return h
	var fb: Array = cfg("fallback_hours", [5, 8])
	return Vector2i(int(fb[0]), int(fb[1]))


## The general answer: "dawn", "dusk" ...
func goat_time() -> String:
	if main != null and main.wildlife != null and main.wildlife.has_method("goat_time"):
		return str(main.wildlife.goat_time())
	return str(_goat_entry().get("time_of_day", cfg("fallback_time_of_day", "dawn")))


func _goat_entry() -> Dictionary:
	return Data.load_json("wildlife").get("animals", {}).get("cashmere_goat", {})


static func area_known() -> bool:
	return int(Game.flags.get("goat_area_known", 0)) == 1


## Today's hours if she has paid for them today, else {}.
static func hint_today() -> Dictionary:
	var h = Game.flags.get("goat_hint", {})
	if h is Dictionary and int(h.get("day", -1)) == Game.day:
		return h
	return {}


static func hour_text(h: int) -> String:
	h = posmod(h, 24)
	var ampm := "AM" if h < 12 else "PM"
	var h12 := h % 12
	return "%d %s" % [12 if h12 == 0 else h12, ampm]


func _land_name(id: String) -> String:
	var lands: Dictionary = Data.load_json("regions").get("regions", {})
	return str(lands.get(id, {}).get("name", "the far hills"))


# --- his menu -------------------------------------------------------------------------------

func _open() -> bool:
	return not bool(cfg("from_act1_done", true)) or Game.flag("act1_done") == true


func actions() -> Array:
	var acts := [{"id": "talk", "label": "Talk", "enabled": true}]
	if not _open():
		return acts
	var ap := int(cfg("area_price", 2000))
	var hp := int(cfg("hint_price", 200))
	if not area_known():
		acts.append({"id": "area", "label": "Ask where the cashmere goats graze  (%sc)" % main._thousands(ap), "enabled": Game.coins >= ap})
	elif hint_today().is_empty():
		acts.append({"id": "hint", "label": "Ask when they'll be out today  (%dc)" % hp, "enabled": Game.coins >= hp})
	else:
		var t := hint_today()
		acts.append({"id": "noop", "label": "Out today %s to %s" % [hour_text(int(t["from"])), hour_text(int(t["to"]))], "enabled": false})
	return acts


func action(id: String) -> void:
	giant.face_point(main.player.position, 6.0)
	match id:
		"talk":
			var text := ""
			if not _open():
				text = str(cfg("before_act", "..."))
			elif Game.flag("giant_greeted") != true:
				Game.set_flag("giant_greeted", true)
				text = str(cfg("greet", "Ho there."))
			elif area_known() and not hint_today().is_empty():
				var t := hint_today()
				text = str(cfg("hint_known", "")).format({"from": hour_text(int(t["from"])), "to": hour_text(int(t["to"]))})
			elif area_known():
				text = str(cfg("known_line", ""))
			else:
				var lines: Array = cfg("lines", ["..."])
				giant.talks += 1
				text = str(lines[(Game.day + giant.talks) % maxi(1, lines.size())])
			_say(text)
		"area":
			buy_area()
		"hint":
			buy_hint()


## Pays for where they graze: true if she could.
func buy_area() -> bool:
	if area_known() or not _open():
		return false
	if not Game.spend(int(cfg("area_price", 2000))):
		return false
	Game.flags["goat_area_known"] = 1
	var a := goat_area()
	_say(str(cfg("area_told", "")).format({"land": _land_name(str(a.get("land", "downs"))), "time": goat_time()}))
	main.hud.show_toast("The cashmere goats' grazing ground is marked in gold on your map.")
	main.hud.click("journal")
	return true


## Pays for today's hours: true if she could. Once a day; needs the area first.
func buy_hint() -> bool:
	if not area_known() or not hint_today().is_empty() or not _open():
		return false
	if not Game.spend(int(cfg("hint_price", 200))):
		return false
	var h := goat_hours(Game.day)
	Game.flags["goat_hint"] = {"day": Game.day, "from": h.x, "to": h.y}
	_say(str(cfg("hint_told", "")).format({"from": hour_text(h.x), "to": hour_text(h.y)}))
	return true


func _say(text: String) -> void:
	main.hud.show_dialogue(giant.display_name(), -1, text, "giant")


# --- the minimap -----------------------------------------------------------------------------

## The goats' grazing ground as a gold circle on the minimap, once she has paid for it.
func draw_on_map(m) -> void:
	if not area_known():
		return
	var a := goat_area()
	var c := Vector3(float(a.get("x", 0.0)), 0, float(a.get("z", 0.0)))
	var r := float(a.get("r", 12.0))
	var cp: Vector2 = m.to_map(c)
	var rp: float = (m.to_map(c + Vector3(r, 0, 0)) - cp).length()
	var gold := Color(str(cfg("circle_colour", "#f2c94c")))
	m.draw_circle(cp, rp, Color(gold, 0.22))
	m.draw_arc(cp, rp, 0, TAU, 40, Color(0.25, 0.16, 0.02, 0.8), 3.5, true)
	m.draw_arc(cp, rp, 0, TAU, 40, gold, 2.0, true)


## The giant: a villager body with his own menu (main._actions_for asks ke_actions first).
class Giant extends "res://scripts/villager.gd":
	var ctl # giant.gd
	var talks := 0

	func ke_actions() -> Array:
		return ctl.actions()

	func ke_action(id: String) -> void:
		ctl.action(id)
