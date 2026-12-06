extends Node
## The "learn the ropes" lessons (Alex, 2026-12-06: "Work on fleshing out the tutorial elements in the
## beginning, explain each core loop in detail (certain plants take longer than others, explain star
## rating system for knits and rarity, explain how to make a bonfire, the build system (walk them
## through one step at a time their first house extension with walls etc.) one at a time as main
## objectives").
##
## Once Act 1's guided part is over (`act1_done`) the lessons in data/tutorial.json come one at a time:
## crops, knitting, bonfires (from 6 PM), building, then harvesting once a crop is ripe. The current step
## is the first main objective (objectives.gd asks objective()), with the blue route to wherever it is
## done, and a card (the dialogue box, a villager speaking) explains it the first time it starts. Each
## step is done by the game's real state: stats and flags read against baselines taken when the lesson
## starts, so a step she has already done by herself ticks over. A lesson whose `when` isn't true yet
## (the bonfire in the morning) waits and the next goes first. A veteran's save skips a lesson its
## `skip_if` says is already learnt. State: Game.flags["tutorial"] = {"done": [lesson ids], "lesson",
## "step", "base", "told": ["lesson:step"], "off"}. Every line is a draft (data/tutorial.json's _about).

const Data = preload("res://scripts/data.gd")
const Keys = preload("res://scripts/keybinds.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")

## Off in the autotest but for its own check (like Objectives.on): no lessons, no cards.
static var on := true

var main: Node
var data := {}
var _t := 1.0
var gap := 0.0 # seconds to leave after a lesson ends before the next card, so its closing words can be read


func _ready() -> void:
	name = "Tutorial"
	data = Data.load_json("tutorial")


# --- state -----------------------------------------------------------------------------------------

func st() -> Dictionary:
	var d: Variant = Game.flags.get("tutorial")
	if not (d is Dictionary):
		d = {"done": [], "lesson": "", "step": 0, "base": {}, "told": []}
		Game.flags["tutorial"] = d
	return d as Dictionary


func lessons() -> Array:
	return data.get("lessons", [])


func lesson_def(id: String) -> Dictionary:
	for l in lessons():
		if str((l as Dictionary).get("id", "")) == id:
			return l
	return {}


func is_done(id: String) -> bool:
	return (st().get("done", []) as Array).has(id)


## Stops every lesson for good (an old hand who wants none of it).
func skip_all() -> void:
	st()["off"] = true
	st()["lesson"] = ""
	_cleanup()


func active() -> bool:
	return on and main != null and Game.flag("act1_done") == true and st().get("off", false) != true


## The lesson running now ({} when none).
func current() -> Dictionary:
	return lesson_def(str(st().get("lesson", "")))


func step_index() -> int:
	return int(st().get("step", 0))


## The step she is on ({} when none).
func current_step() -> Dictionary:
	var l := current()
	var steps: Array = l.get("steps", [])
	var i := step_index()
	return steps[i] if i >= 0 and i < steps.size() else {}


# --- what the game says ----------------------------------------------------------------------------

func _built_walls() -> Dictionary:
	var b: Variant = Game.flags.get("built_walls", {})
	return b as Dictionary if b is Dictionary else {}


func _doors() -> int:
	var n := 0
	for k in _built_walls():
		if str(_built_walls()[k]) in ["door", "hdoor", "slide"]:
			n += 1
	var ho: Variant = Game.flags.get("house_openings", {}) # a door cut into the house's own wall
	if ho is Dictionary:
		for k in ho:
			if str((ho as Dictionary)[k]) in ["door", "hdoor", "slide"]:
				n += 1
	return n


func _dsize(key: String) -> int:
	var v: Variant = Game.flags.get(key, {})
	return (v as Dictionary).size() if v is Dictionary else 0


func _seeds() -> int:
	var n := 0
	for k in Game.inv:
		if str(k).ends_with("_seeds"):
			n += int(Game.inv[k])
	return n


## The numbers a lesson's steps are measured against, taken when it starts.
func snapshot() -> Dictionary:
	return {"planted": EmpireGoals.stat("planted"), "harvested": EmpireGoals.stat("harvested"), "knit": Game.knit_xp,
		"walls": _built_walls().size(), "rooms": main.builder.rooms.size() if main.builder != null else 0, "doors": _doors(),
		"floors": _dsize("floors"), "paint": _dsize("wall_paint")}


func _fires() -> int:
	return main.bonfire.fires.size() if main.bonfire != null else 0


func _plot_has(pred: Callable) -> bool:
	for p in main.plots:
		if is_instance_valid(p) and pred.call(p):
			return true
	return false


## Whether step `id` of the running lesson is true now.
func step_done(id: String) -> bool:
	var b: Dictionary = st().get("base", {})
	match id:
		"seeds":
			return _seeds() > 0 or EmpireGoals.stat("planted") > int(b.get("planted", 0))
		"plant":
			return EmpireGoals.stat("planted") > int(b.get("planted", 0))
		"water":
			return _plot_has(func(p): return str(p.crop) != "" and p.watered)
		"harvest":
			return EmpireGoals.stat("harvested") > int(b.get("harvested", 0))
		"yarn":
			return Game.count("wool") >= 2 or Game.knit_xp > int(b.get("knit", 0)) or _knit_menu_open()
		"menu":
			return _knit_menu_open() or Game.knit_xp > int(b.get("knit", 0))
		"knit":
			return Game.knit_xp > int(b.get("knit", 0))
		"reveal":
			return Game.knit_xp > int(b.get("knit", 0)) and not (main.reveal != null and main.reveal.visible)
		"supplies":
			return _fires() > 0 or (Game.count("wood") >= main.bonfire.wood_cost() and Game.count("matches") >= main.bonfire.match_cost())
		"light":
			return _fires() > 0
		"open":
			return int(main.mode) == 1 or _built_walls().size() > int(b.get("walls", 0))
		"tool":
			return (main.builder != null and main.builder.tool != "") or _built_walls().size() > int(b.get("walls", 0))
		"wall1":
			return _built_walls().size() > int(b.get("walls", 0))
		"room":
			return main.builder != null and main.builder.rooms.size() > int(b.get("rooms", 0))
		"door":
			return _doors() > int(b.get("doors", 0))
		"floor":
			return _dsize("floors") > int(b.get("floors", 0))
		"paint":
			return _dsize("wall_paint") > int(b.get("paint", 0))
	return false


func _knit_menu_open() -> bool:
	return main.knit_menu != null and main.knit_menu.visible


## Whether a lesson may start now.
func _may_start(l: Dictionary) -> bool:
	for a in l.get("after", []):
		if not is_done(str(a)):
			return false
	match str(l.get("when", "")):
		"evening":
			return main.bonfire != null and main.bonfire.is_evening()
		"ripe":
			return _plot_has(func(p): return p.is_ready())
	return true


## A veteran's save: the lesson is already learnt.
func _learnt(l: Dictionary) -> bool:
	var s: Variant = l.get("skip_if", {})
	if not (s is Dictionary):
		return false
	var d := s as Dictionary
	if d.has("stat_at_least"):
		var a: Array = d["stat_at_least"]
		return EmpireGoals.stat(str(a[0])) >= int(a[1])
	if d.has("knit_at_least"):
		return Game.knit_xp >= int(d["knit_at_least"])
	if d.has("walls_at_least"):
		return _built_walls().size() >= int(d["walls_at_least"])
	if d.has("flag"):
		return Game.flag(str(d["flag"])) == true
	return false


# --- running -----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if main == null:
		return
	gap = maxf(0.0, gap - delta)
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	tick()


## One look at the game: remember a fire, start the next lesson, move a step on, speak.
func tick() -> void:
	if _fires() > 0:
		Game.flags["tutorial_bonfire_lit"] = true
	if not active() or main.story.is_playing() or main.hud.title_visible():
		return
	var s := st()
	if str(s.get("lesson", "")) == "":
		if gap > 0.0:
			return
		for l in lessons():
			var ld := l as Dictionary
			var id := str(ld.get("id", ""))
			if is_done(id):
				continue
			if _learnt(ld):
				_finish(id, false)
				continue
			if _may_start(ld):
				_begin(id)
				break
		if str(s.get("lesson", "")) == "":
			return
	# move on past every step already true
	var guard := 0
	while guard < 12:
		guard += 1
		var cs := current_step()
		if cs.is_empty():
			break
		var done := step_done(str(cs["id"]))
		if not done and cs.get("optional", false) == true and int(main.mode) != 1 and step_done("floor") and str(cs["id"]) == "paint":
			done = true # she's left Build & Buy: the optional last step is hers to skip
		if not done:
			break
		s["step"] = step_index() + 1
		if step_index() >= (current().get("steps", []) as Array).size():
			_finish(str(s["lesson"]), true)
			return
	_speak()


func _begin(id: String) -> void:
	var s := st()
	s["lesson"] = id
	s["step"] = 0
	s["base"] = snapshot()


func _finish(id: String, show: bool) -> void:
	var s := st()
	var d: Array = s.get("done", [])
	if not d.has(id):
		d.append(id)
	s["done"] = d
	s["lesson"] = ""
	s["step"] = 0
	var l := lesson_def(id)
	if show and main != null:
		gap = float(data.get("gap_secs", 14.0))
		main.hud.show_toast("Lesson done: %s" % str(l.get("title", id)))
		var sp: Array = l.get("speaker", ["", ""])
		main.hud.show_dialogue(str(sp[1]), -1, _fill(str(l.get("outro", ""))), str(sp[0]), 22.0)
		if main.objectives != null:
			main.objectives.call_deferred("_refresh")


func _cleanup() -> void:
	if main != null and main.objectives != null:
		main.objectives.call_deferred("_refresh")


## The card for a step, once.
func _speak() -> void:
	var cs := current_step()
	if cs.is_empty():
		return
	var key := "%s:%s" % [str(st().get("lesson", "")), str(cs["id"])]
	var told: Array = st().get("told", [])
	if told.has(key):
		return
	told.append(key)
	st()["told"] = told
	var sp: Array = current().get("speaker", ["", ""])
	main.hud.show_dialogue(str(sp[1]), -1, _fill(str(cs.get("explain", ""))), str(sp[0]), 28.0)
	if main.objectives != null:
		main.objectives.call_deferred("_refresh")


## Plays a step's card again (the Objectives list can ask).
func repeat() -> void:
	var cs := current_step()
	if cs.is_empty():
		return
	var sp: Array = current().get("speaker", ["", ""])
	main.hud.show_dialogue(str(sp[1]), -1, _fill(str(cs.get("explain", ""))), str(sp[0]), 28.0)


# --- words -------------------------------------------------------------------------------------------

func crop_times() -> String:
	var parts: Array = []
	var rows: Array = Data.load_json("crops").get("crops", [])
	for c in rows:
		var days: int = int(round(float((c as Dictionary).get("hours", 24.0)) / 24.0))
		var nm := str((c as Dictionary).get("name", "")).to_lower()
		parts.append("%s %d" % [nm, days])
	if parts.is_empty():
		return ""
	var last: String = parts.pop_back()
	return "Days to ripen: " + ", ".join(parts) + " and " + last + "."


func _fill(t: String) -> String:
	var eco := Data.load_json("economy")
	var b: Dictionary = eco.get("building", {})
	var op: Dictionary = b.get("openings", {})
	var store: Dictionary = eco.get("store", {})
	var matches: Array = store.get("matches", [20, 30])
	var story: Dictionary = eco.get("story", {})
	var tokens := {
		"{key_build}": Keys.key_name(Keys.bound("build")),
		"{key_dog}": Keys.key_name(Keys.bound("dog")),
		"{crop_times}": crop_times(),
		"{wall_c}": str(int(b.get("wall", 80))),
		"{wall_wood}": str(int(b.get("wall_wood", 10))),
		"{door_c}": str(int((op.get("hdoor", {}) as Dictionary).get("coins", 40))),
		"{floor_c}": str(int(((b.get("floors", {}) as Dictionary).get("carpet_grey", {}) as Dictionary).get("coins", 12))),
		"{paint_c}": str(int(b.get("paint", 5))),
		"{wood_cost}": str(main.bonfire.wood_cost() if main != null and main.bonfire != null else 10),
		"{pack_wood}": str(int(story.get("wood_pack", 10))),
		"{pack_price}": str(int(story.get("wood_pack_price", 30))),
		"{matches}": str(int(matches[0])),
		"{match_price}": str(int(matches[1])),
		"{tree_wood}": str(int((eco.get("forage", {}) as Dictionary).get("tree_wood", 8))),
	}
	for k in tokens:
		t = t.replace(k, str(tokens[k]))
	return t


# --- the objective -----------------------------------------------------------------------------------

## {"id", "text", "target"} for the Objectives list, or {} when no lesson is running.
func objective() -> Dictionary:
	if not active():
		return {}
	var l := current()
	var cs := current_step()
	if l.is_empty() or cs.is_empty():
		return {}
	var n: int = (l.get("steps", []) as Array).size()
	var text := "%s %d/%d · %s" % [str(l.get("title", "")), step_index() + 1, n, _fill(str(cs.get("text", "")))]
	return {"id": "tutorial", "text": text, "target": target_for(str(cs["id"]))}


## Where a step is done: a villager, the chair, a bed, a spot on open ground.
func target_for(id: String) -> Variant:
	var ob = main.objectives
	if ob == null:
		return null
	var hr: Rect2 = main.house_rect()
	match id:
		"seeds":
			return main._villager("steve")
		"plant":
			return _nearest_plot(func(p): return str(p.crop) == "")
		"water":
			return _nearest_plot(func(p): return str(p.crop) != "" and not p.watered)
		"harvest":
			return _nearest_plot(func(p): return p.is_ready())
		"yarn":
			var w: Variant = ob.coach_target("shear")
			if w != null:
				return w
			return _nearest_plot(func(_p): return false) if main.sheep_list.is_empty() else main.sheep_list[0]
		"menu", "knit", "reveal":
			return ob._chair()
		"supplies":
			if Game.count("matches") < main.bonfire.match_cost() or (Game.count("wood") < main.bonfire.wood_cost() and Game.count("axe") <= 0):
				return main._villager("steve")
			return ob._tree()
		"light":
			return Vector3(hr.get_center().x, 0, hr.end.y + 7.0)
		"open", "tool", "wall1", "room", "door", "floor", "paint":
			return Vector3(hr.end.x + 1.5, 0, hr.get_center().y)
	return null


func _nearest_plot(pred: Callable) -> Variant:
	var best: Variant = null
	var bd := INF
	var h: Vector3 = main.player.position
	for p in main.plots:
		if not is_instance_valid(p) or not pred.call(p):
			continue
		var d := Vector2(p.global_position.x - h.x, p.global_position.z - h.z).length()
		if d < bd:
			bd = d
			best = p
	return best
