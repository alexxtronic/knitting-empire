extends RefCounted
## --only=saga2: Act 2's story (scripts/saga2.gd, data/scenes/act2.scene, data/saga2.json,
## data/goals_act2.json). The scenes read with no problems, every speaker has a portrait and every
## flag a scene waits for is one something sets; the day gates open by day; the morning after the
## skip plays by itself; the way a player gets there: talking to Barbara and Lars, Giorgio's
## photograph row, Lily's row, the cornerstone on the ground ring, the clue count and Rebecca's
## scenes waiting for 3 and then 5, the Objectives line pointing at each next step, Wren's
## invitation and the confession by the fountain after dark, Rosa's test (refused, then passed) and
## the moonstone needles flag; the goals file loading and a flag goal met. Then every scene in
## act2.scene played to its end down every choice and every @if branch, and every line shown at
## least once. Saves 99_saga2_*.png. Leaves the game as it found it.

const Story = preload("res://scripts/story.gd")
const Saga2 = preload("res://scripts/saga2.gd")

var m: Node
var s2: Node
var seen_lines := {}


class FakeTf:
	var vid := "tf_lily"
	var title := "Lily"


func _until_free(limit: float) -> bool:
	var t := 0.0
	while m.story.is_playing() and t < limit:
		await m._wait(0.1)
		t += 0.1
	return not m.story.is_playing()


func _talk(vid: String) -> String:
	var v = m._villager(vid)
	if v == null:
		return ""
	m._villager_action(v, "talk")
	var sid: String = m.story.playing
	await _until_free(60.0)
	m.hud.hide_dialogue()
	return sid


func _row_ids(v) -> Array:
	return m._villager_actions(v).map(func(r): return str(r.get("id", "")))


func _main_obj() -> Dictionary:
	for o in s2.objectives():
		if str(o.get("kind", "")) == "main":
			return o
	return {}


func _act2_ids() -> Array:
	var out := []
	for id in Story.scenes():
		if str(Story.scenes()[id]["where"]).begins_with("act2.scene"):
			out.append(id)
	return out


func run(main: Node) -> void:
	m = main
	s2 = m.saga2
	var keep := {"flags": Game.flags.duplicate(true), "day": Game.day, "hour": Game.hour, "coins": Game.coins, "clock": Game.time_running,
		"act": Game.act, "friends": Game.friends.duplicate(true), "inv": Game.inv.duplicate(true), "pos": m.player.position,
		"sw": Game.sweaters.duplicate(), "swt": Game.sweater_tiers.duplicate(), "swd": Game.sweater_designs.duplicate(), "swf": Game.sweater_fibres.duplicate(),
		"xp": Game.knit_xp, "line": m.story.auto_line, "auto": m.story.auto}
	Game.time_running = false
	Game.hour = 10.0
	m.hud.hide_dialogue()
	m.story.auto = true
	m.story.auto_line = 0.01
	for k in Game.flags.keys():
		if str(k).begins_with("a2_") or str(k).begins_with("seen_a2_") or str(k) in ["partner", "has_bell", "needles_moonstone", "daily_scene_day"]:
			Game.flags.erase(k)
	Game.set_flag("act1_done")
	Game.act = 2
	Game.flags["acts_log"] = {"2": {"day": Game.day, "secs": 0}}
	var start := Game.day
	Saga2.on = true

	# --- the scenes read, speakers and flags
	var errs: Array = Story.validate().filter(func(e): return "act2.scene" in str(e))
	var ids := _act2_ids()
	m._check("act2.scene reads (%d problems%s) and holds %d scenes" % [errs.size(), (": " + str(errs[0])) if not errs.is_empty() else "", ids.size()],
		errs.is_empty() and ids.size() >= 35)
	var set_flags := {}
	var waits := {}
	var bad_speakers := []
	var lines := 0
	for id in ids:
		var sc: Dictionary = Story.scenes()[id]
		for r in sc["requires"]:
			waits[str(r).trim_prefix("!")] = id
		for c in sc["when"]:
			if c.size() == 1:
				waits[str(c[0]).trim_prefix("!")] = id
		for op in sc["ops"]:
			var effects: Array = []
			if op["op"] == "say":
				lines += 1
				var who := str(op["who"])
				if who != "" and who != "nora" and not ResourceLoader.exists("res://assets/portraits/%s_%s.png" % [who, op["mood"]]):
					bad_speakers.append("%s (%s)" % [who, op["mood"]])
			elif op["op"] == "cmd":
				effects = [op]
				if op["cmd"] == "if":
					var cond: Array = Story.split_if(str(op["rest"]))[0]
					if cond.size() == 1:
						waits[str(cond[0]).trim_prefix("!")] = id
			elif op["op"] == "choice":
				for o in op["options"]:
					effects.append_array(o["effects"])
			for e in effects:
				if str(e["cmd"]) == "set" and not e["args"].is_empty():
					set_flags[str(e["args"][0])] = true
	var known := set_flags.duplicate()
	for f in Saga2.GATE_FLAGS + ["a2_clue_lily"]:
		known[f] = true
	for g in s2.cfg.get("day_gates", []):
		known["a2_day%d" % int(g)] = true
	for id in Story.scenes():
		known["seen_" + str(id)] = true
	var unknown := waits.keys().filter(func(f): return not known.has(f))
	m._check("every speaker has a portrait (%s) and every flag a scene waits for is set somewhere (unknown: %s); %d lines in %d scenes" % [str(bad_speakers), str(unknown), lines, ids.size()],
		bad_speakers.is_empty() and unknown.is_empty())
	print("SAGA2 scenes %d lines %d" % [ids.size(), lines])

	# --- gates by day
	s2.update()
	m._check("Act 2 begun: a2_on set, a2_day3 not yet on the skip's day", Game.flag("a2_on") == true and Game.flag("a2_day3") != true)
	Game.day = start + 3
	s2.update()
	m._check("three days on: a2_day3 open, a2_day4 not (days in %d)" % s2.days_in(), Game.flag("a2_day3") == true and Game.flag("a2_day4") != true)
	Game.flags.erase("acts_log")
	Game.flags.erase("a2_start")
	var ds: int = s2.start_day()
	m._check("an older save with no logged skip counts from the first day it's seen (%d)" % ds, ds == Game.day and s2.days_in() == 0)
	Game.flags["acts_log"] = {"2": {"day": start, "secs": 0}}
	Game.flags.erase("a2_start")
	Game.day = start + 1
	for g in s2.cfg.get("day_gates", []): # the gate test above opened day 3's
		Game.flags.erase("a2_day%d" % int(g))
	s2.update()

	# --- the morning after plays by itself
	s2._process(1.0)
	var morning: String = m.story.playing
	await _until_free(30.0)
	m._check("the morning after the skip plays by itself (%s)" % morning, morning == "a2_morning" and Game.flag("seen_a2_morning") == true)

	# --- first objective: Rebecca
	var o := _main_obj()
	m._check("the main objective first points at Rebecca ('%s')" % str(o.get("text", "")),
		str(o.get("id", "")) == "a2_rebecca1" and o.get("target") == m._villager("rebecca"))
	var built: Array = m.objectives.build_list() if m.objectives != null else []
	var in_list := built.any(func(x): return str(x.get("id", "")) == "a2_rebecca1")
	m._check("the Objectives list carries it", in_list)
	var r1 := await _talk("rebecca")
	m._check("talking to Rebecca plays her quiet word (%s)" % r1, r1 == "a2_rebecca_1")
	o = _main_obj()
	m._check("then the objective asks for three clues and points at someone with one ('%s')" % str(o.get("text", "")),
		str(o.get("id", "")) == "a2_clues3" and o.get("target") != null)

	# --- clues the way a player finds them
	var b1 := await _talk("barbara")
	m._check("Barbara shows her dead letters (%s): a clue" % b1, b1 == "a2_barbara_1" and Game.flag("a2_clue_letters") == true)
	Game.day = start + 2
	s2.update()
	var giorgio = m._villager("giorgio")
	m._check("Giorgio's menu has the photograph row from day 2", "a2_photo" in _row_ids(giorgio))
	m._villager_action(giorgio, "a2_photo")
	var ph: String = m.story.playing
	await m._wait(0.3)
	m._shot("99_saga2_photo.png")
	await _until_free(30.0)
	m._check("the photograph scene plays and is a clue (%s)" % ph, ph == "a2_giorgio_photo" and Game.flag("a2_clue_photo") == true)
	m._check("the row is gone once seen", not ("a2_photo" in _row_ids(giorgio)))
	s2.update()
	m._check("two clues: Rebecca's next scene still waits", Game.flag("a2_clues_3") != true and Story.find_trigger("talk", "rebecca") == "")
	var lily := FakeTf.new()
	var lrows: Array = s2.rows_for(lily)
	m._check("Lily has 'Ask Lily how old she is'", lrows.any(func(r): return str(r["id"]) == "a2_lily"))
	s2.action(lily, "a2_lily")
	await m._wait(0.2)
	m.hud.hide_dialogue()
	s2.update()
	m._check("Lily's answer is a clue, and three open Rebecca's notes (count %d)" % int(Game.flags.get("a2_clues", 0)),
		Game.flag("a2_clue_lily") == true and Game.flag("a2_clues_3") == true)
	o = _main_obj()
	m._check("the objective moves on to comparing notes ('%s')" % str(o.get("text", "")), str(o.get("id", "")) == "a2_notes1" and o.get("target") == m._villager("rebecca"))
	var g3: Dictionary = {}
	for g in m.goals.all_defs:
		if str(g.get("id", "")) == "a2_clues3":
			g3 = g
	m._check("goals_act2.json loaded, and its flag goal 'three things' is met (%s)" % str(g3.get("line", "missing")), not g3.is_empty() and m.goals.met(g3))
	m._check("Rebecca's notes wait for day 3 (pacing: %s)" % Story.find_trigger("talk", "rebecca"), Story.find_trigger("talk", "rebecca") != "a2_rebecca_2")
	Game.day = start + 3
	s2.update()
	var r2 := await _talk("rebecca")
	m._check("Rebecca compares notes (%s)" % r2, r2 == "a2_rebecca_2" and Game.flag("a2_notes1") == true)

	# --- the letter
	m._check("Gran's letter waits for day 5 (%s)" % Story.find_trigger("talk", "barbara"), Story.find_trigger("talk", "barbara") != "a2_barbara_2")
	Game.day = start + 5
	s2.update()
	o = _main_obj()
	m._check("next: Barbara and the old mailbag ('%s')" % str(o.get("text", "")), str(o.get("id", "")) == "a2_letter" and o.get("target") == m._villager("barbara"))
	m.story.pause_on = "first part of something"
	m._villager_action(m._villager("barbara"), "talk")
	var b2: String = m.story.playing
	var tw := 0.0
	while not m.story.holding and tw < 20.0:
		await m._wait(0.1)
		tw += 0.1
	await m._wait(2.0)
	m._shot("99_saga2_letter.png")
	m.story.holding = false
	await _until_free(60.0)
	m._check("Gran's letter at fifty (%s): the bell and the pattern's first third" % b2, b2 == "a2_barbara_2" and Game.flag("has_bell") == true and Game.flag("a2_gran_letter") == true)

	# --- more clues: Lars, the cornerstone
	var l1 := await _talk("lars")
	m._check("Lars is thirty-four (%s)" % l1, l1 == "a2_lars_1" and Game.flag("a2_clue_age") == true)
	var office: Node3D = s2.mayors_office()
	if office != null:
		var gp := office.global_position + Vector3(0, 0, 6)
		var grows: Array = s2.ground_rows(gp)
		m._check("the ground ring by the Mayor's Office has the cornerstone", grows.any(func(r): return str(r["id"]) == "a2_stone"))
		s2.ground_action("a2_stone", gp)
		await _until_free(30.0)
	else:
		m.story.play("a2_cornerstone")
		await _until_free(30.0)
		m._check("no Mayor's Office in Town.built: the cornerstone played directly", false)
	s2.update()
	m._check("five clues (%d) open Rebecca's last scene" % int(Game.flags.get("a2_clues", 0)), Game.flag("a2_clues_5") == true and Game.flag("a2_clue_stone") == true)
	m._check("Rebecca's last scene waits for day 8 (%s)" % Story.find_trigger("talk", "rebecca"), Story.find_trigger("talk", "rebecca") != "a2_rebecca_3")
	Game.day = start + 8
	s2.update()
	var r3 := await _talk("rebecca")
	m._check("Rebecca: ask Wren, together (%s)" % r3, r3 == "a2_rebecca_3" and Game.flag("a2_notes2") == true)
	o = _main_obj()
	m._check("next: ask Wren ('%s')" % str(o.get("text", "")), str(o.get("id", "")) == "a2_wren" and not ("day or two" in str(o.get("text", ""))) and o.get("target") == m._villager("wren"))
	var w1 := await _talk("wren")
	m._check("Wren won't ask her to the fountain before day 10 (%s)" % Story.find_trigger("talk", "wren"), Story.find_trigger("talk", "wren") != "a2_wren_3")
	Game.day = start + 10
	s2.update()
	var w3 := ""
	for i in 3: # her second scene (day 9) may come first
		if Game.flag("a2_fountain_asked") == true:
			break
		w3 = await _talk("wren")
	m._check("Wren deflects, then asks her to the fountain (%s, %s)" % [w1, w3], w1 == "a2_wren_1" and w3 == "a2_wren_3" and Game.flag("a2_fountain_asked") == true)

	# --- the confession, after dark at the fountain
	var f: Node3D = s2.fountain()
	o = _main_obj()
	m._check("next: the fountain after dark, pointing at it ('%s')" % str(o.get("text", "")), str(o.get("id", "")) == "a2_fountain" and o.get("target") == f and f != null)
	Game.hour = 14.0
	m.player.position = f.global_position + Vector3(0, 0, 4)
	s2._process(1.0)
	m._check("by day nothing plays at the fountain", not m.story.is_playing())
	Game.hour = 21.0
	m.story.auto_choices = [1]
	m.story.pause_on = "Three hundred years ago this was a field"
	s2._process(1.0)
	var fc: String = m.story.playing
	tw = 0.0
	while not m.story.holding and tw < 40.0:
		await m._wait(0.1)
		tw += 0.1
	await m._wait(2.5)
	m._shot("99_saga2_fountain.png")
	m.story.holding = false
	await _until_free(90.0)
	var homes := Game.flags.keys().filter(func(k): return str(k).begins_with("home_"))
	m._check("after dark she walks up and Wren tells the truth (%s); a2_truth_told, took it sad, nobody left pinned (%s)" % [fc, str(homes)],
		fc == "a2_fountain" and Game.flag("a2_truth_told") == true and Game.flag("a2_took_sad") == true and homes.is_empty())

	# --- Rosa's test and the needles
	m._check("Rosa waits for the next day", Story.find_trigger("talk", "rosa") != "a2_rosa_3")
	Game.day += 1
	Game.knit_xp = int(Game.flags.get("a2_knit_base", Game.knit_xp))
	s2.update()
	var ro := ""
	for i in 3: # her first and second scenes come first if she hadn't had them this act
		ro = await _talk("rosa")
		if ro == "a2_rosa_3" or ro == "":
			break
	m._check("the next day Rosa tests her and she hasn't knitted enough (%s)" % ro, ro == "a2_rosa_3" and Game.flag("a2_rosa_test_set") == true and Game.flag("needles_moonstone") != true)
	o = _main_obj()
	m._check("the objective counts the test's knits ('%s')" % str(o.get("text", "")), str(o.get("id", "")) == "a2_rosa_test")
	Game.knit_xp += int(s2.cfg.get("rosa_knits", 4))
	s2.update()
	var rb := await _talk("rosa")
	m._check("four knits later she passes and gets the moonstone needles (%s)" % rb, rb == "a2_rosa_3b" and Game.flag("needles_moonstone") == true and Game.flag("a2_needles_given") == true)

	# --- every scene, every branch
	Saga2.on = false # the gates hold still while the walker sets them
	var total_runs := 0
	var stuck := []
	for id in ids:
		var res: Array = await _cover(str(id))
		total_runs += int(res[0])
		if not bool(res[1]):
			stuck.append(id)
	var missing := []
	for id in ids:
		for op in Story.scenes()[id]["ops"]:
			if op["op"] == "say" and not seen_lines.has(m.story._fill(str(op["text"]))):
				missing.append("%s: %s" % [id, str(op["text"]).left(40)])
	m._check("every scene ends down every branch (%d runs; stuck: %s)" % [total_runs, str(stuck)], stuck.is_empty())
	m._check("every line of act2.scene shown at least once (%d missing%s)" % [missing.size(), (": " + str(missing.slice(0, 4))) if not missing.is_empty() else ""], missing.is_empty())

	# --- put it all back
	Saga2.on = false
	Game.flags = keep["flags"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.coins = keep["coins"]
	Game.act = keep["act"]
	Game.friends = keep["friends"]
	Game.inv = keep["inv"]
	Game.sweaters = keep["sw"]
	Game.sweater_tiers = keep["swt"]
	Game.sweater_designs = keep["swd"]
	Game.sweater_fibres = keep["swf"]
	Game.knit_xp = keep["xp"]
	Game.time_running = keep["clock"]
	m.player.position = keep["pos"]
	m.story.auto_line = keep["line"]
	m.story.auto = keep["auto"]
	m.story.auto_choices = []
	m.hud.hide_dialogue()


## Makes a condition hold (true) or not (false) for the walker.
func _make(c: Array, want: bool) -> void:
	if c.size() == 1:
		var f := str(c[0])
		var positive := not f.begins_with("!")
		if positive == want:
			Game.set_flag(f.trim_prefix("!"))
		else:
			Game.flags.erase(f.trim_prefix("!"))
	elif str(c[0]) == "partner":
		if want and str(c[1]) != "none":
			Game.flags["partner"] = str(c[1])
		else:
			Game.flags.erase("partner")
	elif str(c[0]) == "has":
		var item := str(c[1])
		var n := int(c[2]) if c.size() > 2 else 1
		if want:
			while Game.count(item) < n:
				if item == "sweater":
					Game.add_sweater(4, "")
				else:
					Game.add_item(item, n)
		else:
			while Game.count(item) > 0:
				Game.take_item(item, Game.count(item))
	elif str(c[0]) == "hearts" or str(c[0]) in Story.STATS:
		if want:
			Game.add_friendship(str(c[1]), 2000)
	elif str(c[0]) == "hour":
		Game.hour = float(c[2]) + (0.5 if want else -0.5)


## Plays one scene down every choice in every "world" (each @if made true in turn). Returns [runs, ok].
func _cover(id: String) -> Array:
	var sc: Dictionary = Story.scenes()[id]
	var ifs: Array = []
	var opts_of := {} # option text -> [choice number in the scene, index, how many]
	var ci := 0
	for op in sc["ops"]:
		if op["op"] == "cmd" and op["cmd"] == "if":
			ifs.append(Story.split_if(str(op["rest"]))[0])
		elif op["op"] == "choice":
			for i in op["options"].size():
				opts_of[m.story._fill(str(op["options"][i]["text"]))] = [ci, i, op["options"].size()]
			ci += 1
	var worlds: Array = [-1]
	for i in ifs.size():
		worlds.append(i)
	var runs := 0
	for w in worlds:
		var queue: Array = [[]]
		var done := 0
		while not queue.is_empty() and done < 24:
			var prefix: Array = queue.pop_front()
			done += 1
			# the scene's own gates, then this world
			Game.flags.erase("seen_" + id)
			Game.flags.erase("daily_scene_day")
			Game.hour = 10.0
			for r in sc["requires"]:
				_make([str(r)], true)
			for c in sc["when"]:
				_make(c, true)
			for i in ifs.size():
				_make(ifs[i], i == int(w))
			m.story.shown.clear()
			m.story.auto_choices = prefix.duplicate()
			if not m.story.play(id):
				return [runs, false]
			runs += 1
			if not await _until_free(120.0):
				return [runs, false]
			m.hud.hide_dialogue()
			var path: Array = []
			for s in m.story.shown:
				var t := str(s)
				if t.begins_with("> ") and opts_of.has(t.substr(2)):
					path.append(opts_of[t.substr(2)])
				else:
					var colon := t.find(": ")
					seen_lines[t] = true
					if colon >= 0:
						seen_lines[t.substr(colon + 2)] = true
			for d in range(prefix.size(), path.size()):
				for alt in range(1, int(path[d][2])):
					var np: Array = path.slice(0, d).map(func(p): return int(p[1]))
					np.append(alt)
					queue.append(np)
		if done >= 24 and not queue.is_empty():
			push_warning("saga2 check: %s has more branches than the walker tries" % id)
	return [runs, true]
