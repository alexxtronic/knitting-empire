extends Node
## Act 2's first snow and the café (the town revival, docs/TOWN_REVIVAL.md part 4; Alex, 2026-12-11: "the first
## snow is a dramatic cutscene: everyone upset, they all run into the café to hide from the cold, and she has to
## knit each of them a sweater, one at a time, before they come out"). Every line and number is a DRAFT.
##
## - Until it has played no snow lies on the town (weather.gd asks `first_snow_waits()`).
## - On Act 2's first free morning (9:00 to 16:00; after a2_morning has played when saga2 is on) the cutscene
##   plays (data/scenes/first_snow.scene) and the people in data/first_snow.json "hiders" run into the
##   Cappuccino Café. Barbara and Lars don't; anyone already in one of her sweaters stays out.
## - They are borrowed the way town_events.gd borrows party guests (home, roam, route, _route_i, rest_yaw and
##   talk_spot kept; put back when they come out). `holds(id)` is true while they're inside, and
##   town_events.holds() also answers it, so the bedtime walk, the café visits, the barista, the market stall
##   and the party leave them be. They sit on the café's reading seats (the seat's occupant is marked, so
##   cafe_visits leaves it) or stand on open cells, and stay overnight. The townsfolk stay home meanwhile
##   (Game.flags["tf_off"], put back as it was).
## - Each hider's menu has "Give <name> a sweater (Nc)": her plainest sweater, sold through
##   main.sell_sweater_to(v, i, price, "cafe") at main.sale.fair(). Dressed, they thank her and walk back out.
##   A sweater sold to one any other way (the haggle panel) counts too.
## - The Objectives list's first main line counts them; when all are out: first_snow_done, winter_storm_seen
##   (the Spirit's quest starts from it), tf_off put back.
## State: Game.flags["first_snow"] = {"judged", "hiding": {id: its post as it was}, "out": [ids], "total",
## "day", "tf", "warm": [ids]}; flags first_snow_seen, first_snow_hiding, first_snow_done, cafe_rescued_<id>.
## Old saves: Act 3 or later, or Act 2 with winter_storm_seen already set, are marked seen and done unseen.

const Data = preload("res://scripts/data.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Saga2 = preload("res://scripts/saga2.gd")

## Off in the autotest but for its own check (scripts/checks/firstsnow_check.gd, --only=firstsnow).
static var on := true

const NO_YAW := 1.0e9

var main: Node
var cfg: Dictionary = {}
var recs := {} # id -> {"v", "seat", "to", "at", "state", "t"}: where each hider is going / sits now
var _t := 0.0
var _held := false # we hold the weather at snow
var _walk_in := false # the cutscene has just ended: they walk in (a load puts them there at once)
var _hooked := false


func _ready() -> void:
	name = "FirstSnow"
	on = bool(main.module_on.get("first_snow", true))
	cfg = Data.load_json("first_snow")
	if not on:
		set_process(false)
		return
	main.extra_rows.append(_rows)
	main.extra_actions.append(_action)
	main.extra_objectives.insert(0, _objectives) # leads the main objectives while people hide
	if main.story != null:
		main.story.scene_finished.connect(_on_scene_finished)
		_hooked = true


# --- state -------------------------------------------------------------------------------------------

func st() -> Dictionary:
	var d: Variant = Game.flags.get("first_snow", null)
	if not (d is Dictionary):
		d = {"judged": false, "hiding": {}, "out": [], "total": 0, "day": 0, "tf": -1, "warm": []}
		Game.flags["first_snow"] = d
	return d


## True while `id` is in the café out of the snow: other routines leave them be.
func holds(id: String) -> bool:
	if not on:
		return false
	var d: Variant = Game.flags.get("first_snow", null)
	return d is Dictionary and (d.get("hiding", {}) as Dictionary).has(id)


func hiding_ids() -> Array:
	return (st()["hiding"] as Dictionary).keys()


func _text(key: String, vars := {}) -> String:
	return str(cfg.get(key, key)).format(vars)


# --- each half second ---------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if main == null:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	update()


func update() -> void:
	if not on or main == null or main.title_on:
		return
	_judge()
	var s := st()
	var hiding: Dictionary = s["hiding"]
	if not hiding.is_empty():
		if Game.act >= 3: # the act was skipped over them: out they go
			_abandon()
			return
		_hold_weather()
		if main.story.is_playing():
			return
		if Game.flag("first_snow_seen") != true:
			_after_scene() # a reload mid-cutscene: finish the step it never reached
		_sync()
		_tend()
		return
	if _held:
		_release_weather()
	if _can_start():
		start()


## A save this module has never seen: judged on its first tick (old saves keep the town as it was).
func _judge() -> void:
	var s := st()
	if bool(s["judged"]) or Game.flag("act1_done") != true:
		return
	if Game.act >= 3 or (Game.act == 2 and Game.flags.has("winter_storm_seen")):
		s["judged"] = true
		Game.set_flag("first_snow_seen")
		Game.set_flag("first_snow_done")
	elif Game.act == 2:
		s["judged"] = true


func _can_start() -> bool:
	if Game.flag("act1_done") != true or Game.act != 2 or Game.flag("first_snow_seen") == true:
		return false
	if Game.flags.has("winter_storm_seen"):
		return false
	if Game.hour < float(cfg.get("from_hour", 9.0)) or Game.hour >= float(cfg.get("to_hour", 16.0)):
		return false
	if main.saga2 != null and Saga2.on and Game.flag("seen_a2_morning") != true:
		return false
	if main.fp_blocked() or main.panel_open():
		return false
	if main.fps != null and main.fps.active:
		return false
	if main.barista != null and main.barista.active:
		return false
	if main.stall != null and bool(main.stall.get("active")):
		return false
	if main.events != null and main.events.party:
		return false
	return true


## The cutscene, and everyone it takes into the café. `Game.flags["first_snow_seen"]` is set by the scene itself.
func start() -> void:
	var s := st()
	if main.cafe_visits != null:
		main.cafe_visits.end_all() # anyone out for a coffee is back at their own post before we record it
	var hid := {}
	var warm := []
	for idv in cfg.get("hiders", []):
		var id := str(idv)
		var v = main._villager(id)
		if v == null or not is_instance_valid(v):
			continue
		if _is_warm(id, Game.day):
			warm.append(id) # already warm in her sweater
			continue
		if Game.flag("home_" + id, null) != null or main.visitors.has(id):
			continue
		hid[id] = _snapshot(v)
	s["hiding"] = hid
	s["total"] = hid.size()
	s["out"] = []
	s["day"] = Game.day
	s["warm"] = warm
	if hid.is_empty():
		Game.set_flag("first_snow_seen")
	else:
		Game.set_flag("first_snow_hiding")
		s["tf"] = -1 if not Game.flags.has("tf_off") else (1 if Game.flags["tf_off"] == true else 0)
		Game.flags["tf_off"] = true # the townsfolk stay home till it's over
	_walk_in = true
	if not main.story.play("first_snow"):
		_after_scene()


func _on_scene_finished(id: String) -> void:
	if on and id == "first_snow":
		_after_scene()


func _after_scene() -> void:
	Game.set_flag("first_snow_seen")
	Game.set_flag("weather", "snow")
	var warm: Array = st().get("warm", [])
	for idv in warm:
		var line := str((cfg.get("warm", {}) as Dictionary).get(str(idv), ""))
		if line != "":
			main.hud.show_toast(line)
			break
	if (st()["hiding"] as Dictionary).is_empty():
		_all_out(false)


# --- the café ----------------------------------------------------------------------------------------

func _snapshot(v) -> Dictionary:
	var route: Array = []
	for p in v.route:
		route.append([p.x, p.z] if p is Vector3 else [float(p[0]), float(p[1])])
	return {
		"home": [v.home.x, v.home.y, v.home.z],
		"roam": [v.roam.x, v.roam.y],
		"route": route,
		"route_i": v._route_i,
		"rest": float(v.rest_yaw) if v.rest_yaw != null else NO_YAW,
		"talk": [v.talk_spot.x, v.talk_spot.y, v.talk_spot.z] if v.talk_spot != null else [],
	}


func _restore(v, sv: Dictionary, now: bool) -> void:
	var h: Array = sv["home"]
	var home := Vector3(float(h[0]), float(h[1]), float(h[2]))
	var path: Array = [] if now else main._find_path(v.position, home)
	if now or path.is_empty():
		v.settle_at(home)
	else:
		v.walk_to(home, path)
	var r: Array = sv["roam"]
	v.home = home
	v.roam = Vector2(float(r[0]), float(r[1]))
	v.route = (sv["route"] as Array).duplicate()
	v._route_i = int(sv["route_i"])
	v.rest_yaw = null if float(sv["rest"]) >= NO_YAW * 0.5 else float(sv["rest"])
	var t: Array = sv["talk"]
	v.talk_spot = null if t.size() < 3 else Vector3(float(t[0]), float(t[1]), float(t[2]))


func _seats() -> Array:
	var out: Array = []
	for r in Interiors.read_spots("cafe"):
		if r.kind == "seat" and not r.upstairs and (r.occupant == null or not is_instance_valid(r.occupant)):
			out.append(r)
	return out


## Open cells inside the café (not in the doorway's aisle, not by a seat, not one on top of another).
func _stand_cells(count: int, avoid: Array) -> Array:
	var shop = Interiors.shops.get("cafe")
	if shop == null or not is_instance_valid(shop.node):
		return []
	var node: Node3D = shop.node
	var door_x := float(shop.info.get("door_x", 0.0))
	var gap := float(cfg.get("stand_gap", 1.3))
	var out: Array = []
	var z := -4.2
	while z <= 2.0 and out.size() < count:
		var x := -5.0
		while x <= 5.0 and out.size() < count:
			var p: Vector3 = node.global_transform * Vector3(x, 0, z)
			p.y = 0.0
			var ok: bool = Interiors.inside_of(p) == "cafe" and main._walkable(main._cell(p))
			if ok and absf(x - door_x) < 1.8 and z > -0.5:
				ok = false
			if ok:
				for q in avoid:
					if Vector2(p.x - q.x, p.z - q.z).length() < gap:
						ok = false
						break
			if ok:
				for q in out:
					if Vector2(p.x - q.x, p.z - q.z).length() < gap:
						ok = false
						break
			if ok:
				out.append(p)
			x += 1.0
		z += 1.0
	return out


## Gives every hider a runtime record and a place (a reading seat first, else an open cell).
func _sync() -> void:
	var hiding: Dictionary = st()["hiding"]
	for id in recs.keys():
		if not hiding.has(id) or not is_instance_valid(recs[id]["v"]):
			_free_rec(str(id))
	var fresh: Array = []
	for idv in hiding.keys():
		var id := str(idv)
		if recs.has(id):
			continue
		var v = main._villager(id)
		if v == null or not is_instance_valid(v):
			continue
		recs[id] = {"v": v, "seat": null, "to": v.position, "at": v.position, "state": "new", "t": 0.0}
		fresh.append(id)
	if fresh.is_empty():
		return
	fresh.sort()
	var seats := _seats()
	var used: Array = []
	for r in seats:
		used.append(r.stand_point())
		used.append(r.seat_point())
	var rest: Array = []
	for id in fresh:
		var rec: Dictionary = recs[id]
		if not seats.is_empty():
			var seat = seats.pop_front()
			seat.occupant = rec["v"]
			rec["seat"] = seat
			rec["to"] = seat.stand_point()
		else:
			rest.append(id)
	var cells := _stand_cells(rest.size(), used)
	for id in rest:
		var rec: Dictionary = recs[id]
		rec["to"] = cells.pop_front() if not cells.is_empty() else (rec["v"] as Node3D).position
	for id in fresh:
		var rec: Dictionary = recs[id]
		rec["at"] = rec["to"]
		_send(rec, not _walk_in)
	_walk_in = false


## Off to the spot (`now`: there at once).
func _send(rec: Dictionary, now: bool) -> void:
	var v = rec["v"]
	var to: Vector3 = rec["to"]
	rec["at"] = to
	rec["t"] = 0.0
	rec["state"] = "walking"
	v.talk_spot = null
	v.rest_yaw = null
	if v.anim_override == "SitIdle":
		v.anim_override = ""
		v.position.y = 0.0
	var path: Array = [] if now else main._find_path(v.position, to)
	var stuck: bool = path.is_empty() and Vector2(v.position.x - to.x, v.position.z - to.z).length() > 1.0
	if now or stuck:
		v.settle_at(to)
		_arrive(rec)
	else:
		v.walk_to(to, path)


func _arrive(rec: Dictionary) -> void:
	var v = rec["v"]
	var seat = rec["seat"]
	rec["state"] = "there"
	if seat != null and is_instance_valid(seat):
		v.settle_at(seat.seat_point())
		v.rotation.y = seat.seat_yaw()
		v.anim_override = "SitIdle"
		rec["to"] = seat.seat_point()
		rec["at"] = rec["to"]
		seat.occupant = v


## Warm = wearing or holding one of her sweaters by any route: a fitted one (npc_sweaters), anything sold or given
## (npc_sweater_info, written for every sale, Rebecca's too), or a sale since `since` (npc_sweater_day).
## Warm enough to come out: a sweater of hers received since `since` (the day the hiding began), by her
## row or any other sale or gift (npc_sweater_day is written for them all: buyback.gd, main.sell_sweater_to).
## A sweater sold in Act 1 doesn't count (Alex: "all the NPCs ... run inside ... make them all sweaters one
## at a time"): a light knit from the autumn is no match for the first snow (a draft reading).
func _is_warm(id: String, since: int) -> bool:
	var days: Dictionary = Game.flag("npc_sweater_day", {})
	return days.has(id) and int(days[id]) >= since


func _tend() -> void:
	var since := int(st().get("day", Game.day))
	for idv in (st()["hiding"] as Dictionary).keys():
		var id := str(idv)
		if _is_warm(id, since): # a sweater sold the usual way: warm, so out they go
			_release(id, false, true)
			continue
		var rec: Variant = recs.get(id)
		if rec == null:
			continue
		var v = rec["v"]
		if not is_instance_valid(v):
			continue
		var to: Vector3 = rec["to"]
		var at: Vector3 = rec["at"]
		var d := Vector2(v.position.x - to.x, v.position.z - to.z).length()
		if str(rec["state"]) == "walking":
			rec["t"] = float(rec["t"]) + 0.5
			if d <= 0.45 or float(rec["t"]) > 90.0 or not v.visible or v.process_mode == Node.PROCESS_MODE_DISABLED:
				v.settle_at(to)
				_arrive(rec)
			elif Vector2(v.home.x - at.x, v.home.z - at.z).length() > 0.5:
				_send(rec, false) # another routine sent them elsewhere (Rosa's stall hours)
		else:
			if Vector2(v.home.x - to.x, v.home.z - to.z).length() > 0.5 and v.anim_override == "":
				_send(rec, false)
			elif rec["seat"] != null and v.anim_override == "" and d < 0.8:
				_arrive(rec) # a scene stood them up: back in the seat


func _free_rec(id: String) -> void:
	var rec: Variant = recs.get(id)
	recs.erase(id)
	if rec == null:
		return
	var seat = rec["seat"]
	if seat != null and is_instance_valid(seat) and seat.occupant == rec["v"]:
		seat.occupant = null
	var v = rec["v"]
	if is_instance_valid(v) and v.anim_override == "SitIdle":
		v.anim_override = ""
		v.position.y = 0.0


# --- weather -----------------------------------------------------------------------------------------

## The snow keeps falling on the day it began, so the café's window has something to look at.
func _hold_weather() -> void:
	var w = main.weather
	if w == null:
		return
	if Game.day == int(st()["day"]):
		if w.hold == "":
			w.hold = "snow"
			_held = true
	elif _held:
		_release_weather()


func _release_weather() -> void:
	_held = false
	var w = main.weather
	if w != null and w.hold == "snow":
		w.hold = ""


# --- giving a sweater --------------------------------------------------------------------------------

func plainest() -> int:
	var best := -1
	for i in Game.sweaters.size():
		if best < 0 or Game.plainness(i) < Game.plainness(best):
			best = i
	return best


func price_of(i: int) -> int:
	return int(main.sale.fair(int(Game.sweaters[i]), Game.tier_of(i)))


func _rows(v) -> Array:
	if not on or v == null or not holds(str(v.vid)):
		return []
	var i := plainest()
	var nm := str(v.title)
	if i < 0:
		return [main._act("fs_give", _text("give_none", {"name": nm}), false)]
	return [main._act("fs_give", _text("give_row", {"name": nm, "price": price_of(i)}), true)]


func _action(v, id: String) -> bool:
	if id != "fs_give":
		return false
	give(v)
	return true


## Her plainest sweater to `v`, who's in the café. Returns whether it was given.
func give(v) -> bool:
	var vid := str(v.vid)
	if not holds(vid):
		return false
	var i := plainest()
	if i < 0:
		main.hud.show_toast(_text("toast_none"))
		return false
	main.sell_sweater_to(v, i, price_of(i), "cafe")
	_release(vid, true, false)
	return true


## `id` is warm: they put it on and walk back out. `say`: they thank her.
func _release(id: String, say: bool, quiet: bool) -> void:
	var s := st()
	var hiding: Dictionary = s["hiding"]
	if not hiding.has(id):
		return
	var sv: Dictionary = hiding[id]
	var rec: Variant = recs.get(id)
	var v = rec["v"] if rec != null else main._villager(id)
	_free_rec(id)
	hiding.erase(id)
	s["hiding"] = hiding
	var out: Array = s["out"]
	out.append(id)
	s["out"] = out
	Game.set_flag("cafe_rescued_" + id)
	if v != null and is_instance_valid(v):
		v.anim_override = "" if v.anim_override == "SitIdle" else v.anim_override
		v.position.y = 0.0
		_restore(v, sv, false)
		if say and not quiet:
			var line := str((cfg.get("thanks", {}) as Dictionary).get(id, ""))
			if line != "":
				main._say(v, line)
	if hiding.is_empty():
		_all_out(true)


## Everyone is out: it's over.
func _all_out(toast: bool) -> void:
	var s := st()
	Game.flags.erase("first_snow_hiding")
	Game.set_flag("first_snow_done")
	var was := int(s.get("tf", -1))
	if was == -1:
		Game.flags.erase("tf_off")
	else:
		Game.flags["tf_off"] = was == 1
	s["tf"] = -1
	recs.clear()
	_release_weather()
	if not Game.flags.has("winter_storm_seen"):
		var sp = main.hamlets.get("spirit") if main.hamlets != null else null
		if sp != null:
			sp.storm_seen() # the town will ask her about the Spirit (winter.scene)
		else:
			Game.flags["winter_storm_seen"] = Game.day
	if toast:
		main.hud.show_toast(_text("toast_done"))


## Act 3 came while they were still inside: out, without thanks.
func _abandon() -> void:
	for id in (st()["hiding"] as Dictionary).keys():
		var sv: Dictionary = (st()["hiding"] as Dictionary)[id]
		var rec: Variant = recs.get(id)
		var v = rec["v"] if rec != null else main._villager(str(id))
		_free_rec(str(id))
		if v != null and is_instance_valid(v):
			_restore(v, sv, true)
	st()["hiding"] = {}
	_all_out(false)


# --- the Objectives list -----------------------------------------------------------------------------

func _objectives() -> Array:
	if not on:
		return []
	var s := st()
	var hiding: Dictionary = s["hiding"]
	if hiding.is_empty() or Game.flag("first_snow_hiding") != true:
		return []
	var target: Variant = null
	for id in hiding.keys():
		var v = main._villager(str(id))
		if v != null and is_instance_valid(v):
			target = v
			break
	var total := int(s["total"])
	return [{"id": "first_snow", "kind": "main", "text": _text("objective", {"n": total - hiding.size(), "total": total}), "target": target}]
