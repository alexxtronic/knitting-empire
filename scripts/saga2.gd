extends Node
## Act 2's story, "Loose Threads" (2026-12-08, docs/STORY_BIBLE.md, data/scenes/act2.scene,
## data/saga2.json). Nora is fifty and nobody in Maple Grove has aged a day. Every line is a draft.
##
## The scenes do the telling; this module keeps them paced and findable:
## - gates: a2_on (Act 2 or later, Act 1 done), a2_day<N> (game days since the skip, from
##   Game.flags["acts_log"]["2"], or the first day it saw Act 2 for an older save: "a2_start"),
##   a2_clues_3 / a2_clues_5 (how many a2_clue_* she has; the count is Game.flags["a2_clues"]),
##   a2_can_pay (the giant's share in her purse), a2_knits_ok (Rosa's test), a2_truth_next (the day
##   after Wren's confession).
## - plays the scenes with no trigger: a2_morning (the morning after the skip), a2_fountain (once Wren
##   has asked, after dark, when Nora walks up to the fountain), and the clue rows' scenes.
## - rows: Giorgio's photograph, Lars's radio, Lily's and Pip's ages (townsfolk: shown in the dialogue
##   box), and the Mayor's Office cornerstone on the ground ring near it.
## - the Objectives list: the story's next step as the main objective, the giant as a side one.

const Data = preload("res://scripts/data.gd")
const Story = preload("res://scripts/story.gd")
const Town = preload("res://scripts/town.gd")

## Off in the autotest but for its own check (scripts/checks/saga2_check.gd, --only=saga2).
static var on := true

## Every flag this module sets (the check's whitelist of flags a scene may wait for).
const GATE_FLAGS := ["a2_on", "a2_clues_3", "a2_clues_5", "a2_can_pay", "a2_knits_ok", "a2_truth_next"]

var main: Node
var cfg: Dictionary = {}
var _t := 0.0
var _hooked := false


func _ready() -> void:
	cfg = Data.load_json("saga2")
	if main == null:
		return
	main.extra_rows.append(rows_for)
	main.extra_actions.append(action)
	main.extra_ground_rows.append(ground_rows)
	main.extra_ground_actions.append(ground_action)
	main.extra_objectives.append(objectives)


func live() -> bool: # Act 2 only: its leftover talks would be odd at 75 or 100 (journey check)
	return on and Game.act == 2 and Game.flag("act1_done") == true


## The day the act began: the logged skip, else the first day this module saw Act 2.
func start_day() -> int:
	var raw: Variant = Game.flags.get("acts_log", {})
	if raw is Dictionary and (raw as Dictionary).has("2") and (raw as Dictionary)["2"] is Dictionary:
		return int(((raw as Dictionary)["2"] as Dictionary).get("day", Game.day))
	if not Game.flags.has("a2_start"):
		Game.flags["a2_start"] = Game.day
	return int(Game.flags["a2_start"])


func days_in() -> int:
	return Game.day - start_day()


func clue_count() -> int:
	var n := 0
	for c in cfg.get("clues", []):
		if Game.flag(str(c)) == true:
			n += 1
	return n


func knits_this_act() -> int:
	if not Game.flags.has("a2_knit_base"):
		Game.flags["a2_knit_base"] = Game.knit_xp
	return Game.knit_xp - int(Game.flags["a2_knit_base"])


func has_fine_sweater() -> bool:
	var want := int(cfg.get("rosa_stars", 4))
	for s in Game.sweaters:
		if int(s) >= want:
			return true
	return false


func _gate(flag_name: String, on_now: bool) -> void:
	if on_now:
		if Game.flag(flag_name) != true:
			Game.set_flag(flag_name)
	elif Game.flags.has(flag_name):
		Game.flags.erase(flag_name)


## Works the gates out from the state. Called twice a second and after every scene.
func update() -> void:
	if on and Game.act > 2 and Game.flags.has("a2_on"): # the act is over: its unplayed talks stop (they all need a2_on)
		Game.flags.erase("a2_on")
	if not live():
		return
	if main != null and not _hooked and main.story != null:
		main.story.scene_finished.connect(func(_id): update())
		_hooked = true
	Game.set_flag("a2_on")
	var d := days_in()
	for g in cfg.get("day_gates", []):
		if d >= int(g) and Game.flag("a2_day%d" % int(g)) != true:
			Game.set_flag("a2_day%d" % int(g))
	var n := clue_count()
	Game.flags["a2_clues"] = n
	if n >= 3:
		Game.set_flag("a2_clues_3")
	if n >= 5:
		Game.set_flag("a2_clues_5")
	_gate("a2_can_pay", Game.coins >= int(cfg.get("giant_pay", 400)))
	_gate("a2_knits_ok", knits_this_act() >= int(cfg.get("rosa_knits", 4)) or has_fine_sweater())
	if Game.flag("a2_truth_told") == true:
		if not Game.flags.has("a2_truth_day"):
			Game.flags["a2_truth_day"] = Game.day
		if Game.day > int(Game.flags["a2_truth_day"]):
			Game.set_flag("a2_truth_next")


func busy() -> bool:
	if main == null or main.story == null or main.story.is_playing():
		return true
	return main.title_on or main.sleeping or main.panel_open()


func is_night() -> bool:
	return Game.hour >= float(cfg.get("night_from", 19.0)) or Game.hour < float(cfg.get("night_to", 4.0))


func fountain() -> Node3D:
	for b in Town.built:
		if str(b[1]) == "fountain" and is_instance_valid(b[0]):
			return b[0] as Node3D
	return null


func mayors_office() -> Node3D:
	for b in Town.built:
		if "mayor" in str(b[1]) and is_instance_valid(b[0]):
			return b[0] as Node3D
	return null


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.5:
		return
	_t = 0.0
	update()
	if not live() or busy():
		return
	if Game.flag("seen_a2_morning") != true and Game.day > start_day():
		main.story.play("a2_morning")
		return
	if Game.flag("a2_fountain_asked") == true and Game.flag("seen_a2_fountain") != true and is_night():
		var f := fountain()
		if f != null and main.player.global_position.distance_to(f.global_position) <= float(cfg.get("fountain_reach", 9.0)):
			main.story.play("a2_fountain")


func _row_text(key: String) -> String:
	return str((cfg.get("rows", {}) as Dictionary).get(key, key))


func rows_for(v) -> Array:
	if not live() or v == null:
		return []
	var out := []
	match str(v.vid):
		"giorgio":
			if Story.has_scene("a2_giorgio_photo") and Story.can_play("a2_giorgio_photo"):
				out.append(main._act("a2_photo", _row_text("photo")))
		"lars":
			if Story.has_scene("a2_lars_radio") and Story.can_play("a2_lars_radio"):
				out.append(main._act("a2_radio", _row_text("radio")))
		"tf_lily":
			if Game.flag("a2_clue_lily") != true:
				out.append(main._act("a2_lily", _row_text("lily")))
		"tf_pip":
			if Game.flag("a2_pip_asked") != true:
				out.append(main._act("a2_pip", _row_text("pip")))
	return out


func action(v, id: String) -> bool:
	if not id.begins_with("a2_"):
		return false
	match id:
		"a2_photo":
			main.story.play("a2_giorgio_photo")
		"a2_radio":
			main.story.play("a2_lars_radio")
		"a2_lily":
			main.hud.show_dialogue(str(v.title), Game.hearts(str(v.vid)), str(cfg.get("lily", "")), str(v.vid))
			Game.set_flag("a2_clue_lily")
			update()
		"a2_pip":
			main.hud.show_dialogue(str(v.title), Game.hearts(str(v.vid)), str(cfg.get("pip", "")), str(v.vid))
			Game.set_flag("a2_pip_asked")
		_:
			return false
	return true


func ground_rows(g: Vector3) -> Array:
	if not live() or Game.flag("seen_a2_cornerstone") == true:
		return []
	var o := mayors_office()
	if o == null:
		return []
	var p := o.global_position
	if Vector2(g.x - p.x, g.z - p.z).length() > float(cfg.get("stone_reach", 10.0)):
		return []
	return [main._act("a2_stone", _row_text("stone"))]


func ground_action(id: String, _g: Vector3) -> bool:
	if id != "a2_stone":
		return false
	main.story.play("a2_cornerstone")
	return true


func _line(key: String) -> String:
	return str((cfg.get("objectives", {}) as Dictionary).get(key, key))


func _can(scene_id: String) -> bool:
	return scene_id != "" and Story.has_scene(scene_id) and Story.can_play(scene_id)


## Who to go and see for the next clue: the first one whose scene (or row) is ready now.
func next_clue_target() -> Variant:
	var tries := [
		["a2_clue_letters", "a2_barbara_1", "barbara"],
		["a2_clue_age", "a2_lars_1", "lars"],
		["a2_clue_photo", "a2_giorgio_photo", "giorgio"],
		["a2_clue_radio", "a2_lars_radio", "lars"],
		["a2_clue_sign", "a2_rowan_2", "rowan"],
		["a2_clue_sign", "a2_rowan_1", "rowan"],
		["a2_clue_dreams", "a2_sabrina_2", "sabrina"],
		["a2_clue_dreams", "a2_sabrina_1", "sabrina"],
		["a2_clue_stone", "a2_cornerstone", ""],
	]
	for t in tries:
		if Game.flag(str(t[0])) == true or not _can(str(t[1])):
			continue
		if str(t[2]) == "":
			return mayors_office()
		return main._villager(str(t[2]))
	if Game.flag("a2_clue_lily") != true:
		var lily = main._villager("tf_lily")
		if lily != null:
			return lily
	return null


## The story's next step for the Objectives list (one main objective), and the giant as a side one.
func objectives() -> Array:
	if not live():
		return []
	var out := []
	var n := clue_count()
	var step := {}
	if Game.flag("seen_a2_rebecca_1") != true:
		step = {"id": "a2_rebecca1", "text": _line("rebecca1"), "who": "rebecca", "scene": "a2_rebecca_1"}
	elif n < 3:
		step = {"id": "a2_clues3", "text": _line("clues3") % n, "target": next_clue_target(), "detail": _line("clue_detail")}
	elif Game.flag("a2_notes1") != true:
		step = {"id": "a2_notes1", "text": _line("notes1"), "who": "rebecca", "scene": "a2_rebecca_2"}
	elif Game.flag("a2_gran_letter") != true:
		step = {"id": "a2_letter", "text": _line("letter"), "who": "barbara", "scene": "a2_barbara_2", "or": "a2_barbara_1"}
	elif n < 5:
		step = {"id": "a2_clues5", "text": _line("clues5") % n, "target": next_clue_target(), "detail": _line("clue_detail")}
	elif Game.flag("a2_notes2") != true:
		step = {"id": "a2_notes2", "text": _line("notes2"), "who": "rebecca", "scene": "a2_rebecca_3"}
	elif Game.flag("a2_fountain_asked") != true:
		step = {"id": "a2_wren", "text": _line("wren"), "who": "wren", "scene": "a2_wren_3", "or": "a2_wren_1"}
	elif Game.flag("seen_a2_fountain") != true:
		step = {"id": "a2_fountain", "text": _line("fountain"), "target": fountain()}
	elif Game.flag("a2_needles_given") != true:
		if Game.flag("a2_rosa_test_set") == true and Game.flag("a2_knits_ok") != true:
			step = {"id": "a2_rosa_test", "text": _line("rosa_test") % [mini(knits_this_act(), int(cfg.get("rosa_knits", 4))), int(cfg.get("rosa_knits", 4))], "who": "rosa"}
		elif Game.flag("a2_rosa_test_set") == true:
			step = {"id": "a2_rosa", "text": _line("rosa_show"), "who": "rosa", "scene": "a2_rosa_3b"}
		else:
			step = {"id": "a2_rosa", "text": _line("rosa"), "who": "rosa", "scene": "a2_rosa_3", "or": "a2_rosa_1"}
	if not step.is_empty():
		var text := str(step["text"])
		if step.has("scene") and not _can(str(step["scene"])) and not _can(str(step.get("or", ""))):
			text += _line("soon")
		var target: Variant = step.get("target", null)
		if step.has("who"):
			target = main._villager(str(step["who"]))
		out.append({"id": str(step["id"]), "kind": "main", "text": text, "target": target, "detail": str(step.get("detail", ""))})
	if _can("a2_gary_2"):
		out.append({"id": "a2_giant", "kind": "side", "text": _line("giant"), "target": main._villager("gary")})
	return out
