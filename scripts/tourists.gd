extends Node
## The tourists (docs/TOWN_REVIVAL.md part 6, 2026-12-11): Theo the skater, Hank the old hippie, Dev and
## Marcus are not in Maple Grove at the start. After the first snow (first_snow_done; when that module is
## off, once Act 1 is done and Act 2 has begun) one arrives every couple of days, in a fixed order, from the
## town's way in (townsfolk.gd walks them in: their "from_flag" in data/townsfolk.json), upset at the cold,
## and wants a sweater: tf_want_<vid> is set each day until they have one of hers. Dressed, they stay for
## Christmas. Marcus owns a holiday home in Bretton Oaks: his favour and the house sale (house_sale.gd) wait
## for tourist_marcus.
## Flags: tourist_<id> (theo, hank, dev, marcus), tourists_n. State: Game.flags["tourists_st"].
## Every name and line is a draft.

const Data = preload("res://scripts/data.gd")
const Acts = preload("res://scripts/acts.gd")
const Story = preload("res://scripts/story.gd")

## Off in the autotest but for its own check (scripts/checks/tourists_check.gd, --only=tourists).
static var on := true

var main: Node
var cfg: Dictionary = {}
var _t := 0.0
var _seen_secs := 0.0


func _ready() -> void:
	name = "Tourists"
	on = bool(main.module_on.get("tourists", true)) if main != null else true
	cfg = Data.load_json("tourists")
	if not on or main == null:
		return
	main.extra_rows.append(rows_for)
	main.extra_actions.append(action)
	main.extra_objectives.append(objectives)
	Acts.extra_shift.append(shift_days)


# --- state ---------------------------------------------------------------------------------------------

func st() -> Dictionary:
	var s: Variant = Game.flags.get("tourists_st", null)
	if not (s is Dictionary):
		s = {}
	var d: Dictionary = s
	for k in ["judged", "open_day", "last_day"]:
		if not d.has(k):
			d[k] = 0
	Game.flags["tourists_st"] = d
	return d


func ids() -> Array:
	return cfg.get("order", ["theo", "hank", "dev", "marcus"])


func vid_of(id: String) -> String:
	return str(((cfg.get("people", {}) as Dictionary).get(id, {}) as Dictionary).get("vid", "tf_" + id))


func arrived(id: String) -> bool:
	return Game.flag("tourist_" + id) == true


func count() -> int:
	var n := 0
	for id in ids():
		if arrived(str(id)):
			n += 1
	return n


func next_id() -> String:
	for id in ids():
		if not arrived(str(id)):
			return str(id)
	return ""


func dressed(id: String) -> bool:
	var vid := vid_of(id)
	var info: Variant = Game.flags.get("npc_sweater_info", {})
	if info is Dictionary and (info as Dictionary).has(vid):
		return true
	var worn: Variant = Game.flags.get("npc_sweaters", {})
	return worn is Dictionary and (worn as Dictionary).has(vid)


func shift_days(days: int) -> void:
	var s := st()
	for k in ["open_day", "last_day"]:
		if int(s[k]) > 0:
			s[k] = int(s[k]) + days


## Whether the town has been through its first snow (or, with that module off, is in Act 2).
func opened() -> bool:
	if Game.flag("act1_done") != true:
		return false
	if main != null and bool(main.module_on.get("first_snow", false)) and main.get("first_snow") != null:
		return Game.flag("first_snow_done") == true
	return Game.act >= 2


func _arrive(id: String) -> void:
	Game.set_flag("tourist_" + id)
	Game.flags["tourists_n"] = count()
	st()["last_day"] = Game.day
	var info: Dictionary = (cfg.get("people", {}) as Dictionary).get(id, {})
	if main != null and main.hud != null:
		main.hud.show_toast(str(cfg.get("toast", "")).format({"name": str(info.get("name", id)), "blurb": str(info.get("blurb", ""))}))
	_want_today()


## Everyone here who hasn't a sweater of hers wants one today.
func _want_today() -> void:
	for id in ids():
		if arrived(str(id)) and not dressed(str(id)):
			Game.flags["tf_want_" + vid_of(str(id))] = Game.day


# --- the days -------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if not on or main == null or main.title_on:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	_seen_secs += 0.5
	var s := st()
	if int(s["judged"]) == 0:
		if _seen_secs < 1.5:
			return # the other modules judge their old saves first
		_judge(s)
		return
	if Game.flag("act1_done") != true:
		return
	_want_today()
	if next_id() == "" or not opened():
		return
	if int(s["open_day"]) == 0:
		s["open_day"] = Game.day
	var due: int = int(s["last_day"]) + int(cfg.get("every", 2)) if int(s["last_day"]) > 0 else int(s["open_day"]) + int(cfg.get("first_delay", 1))
	if Game.day < due or Game.hour < float(cfg.get("from_hour", 9.0)) or Game.hour >= float(cfg.get("to_hour", 17.0)):
		return
	if main.story.is_playing() or main.sleeping:
		return
	_arrive(next_id())


## A save this module has never seen (docs/TOWN_REVIVAL.md, decisions for old saves).
func _judge(s: Dictionary) -> void:
	s["judged"] = 1
	var all_here: bool = Game.act >= 3 or (Game.act >= 2 and Game.flag("first_snow_done") == true)
	if all_here:
		for id in ids():
			Game.set_flag("tourist_" + str(id))
		Game.flags["tourists_n"] = count()
		return
	if str(Game.flag("marcus_task", "")) != "" or Game.flag("marcus_house_owned") == true:
		Game.set_flag("tourist_marcus")
		Game.flags["tourists_n"] = count()


# --- talking ---------------------------------------------------------------------------------------------

func _scene_for(v) -> String:
	for id in ids():
		if vid_of(str(id)) == str(v.vid):
			return "tourist_" + str(id)
	return ""


func rows_for(_v) -> Array:
	return []


## Her first word with each tourist plays their scene, then the usual talk.
func action(v, id: String) -> bool:
	if id != "talk" or not on or v == null:
		return false
	var sid := _scene_for(v)
	if sid == "" or not arrived(sid.substr(8)) or Game.flag("seen_" + sid) == true:
		return false
	if not Story.has_scene(sid) or not Story.can_play(sid):
		return false
	main.story.play(sid)
	return true


func objectives() -> Array:
	var out := []
	for id in ids():
		var sid := str(id)
		if not arrived(sid) or dressed(sid):
			continue
		var node = main.townsfolk.find(vid_of(sid)) if main.townsfolk != null else null
		var info: Dictionary = (cfg.get("people", {}) as Dictionary).get(sid, {})
		out.append({"id": "tourist_" + sid, "kind": "side", "text": str(cfg.get("want_objective", "")).format({"name": str(info.get("name", sid))}), "target": node})
	return out
