extends RefCounted
## --only=townvote: the town's monthly vote for mayor (scripts/town_vote.gd, data/town_vote.json,
## data/scenes/vote.scene, and Act 3's skip when she has won, scripts/saga3.gd). The count's four parts and
## their caps (with a stand-in for revival.gd's count), the schedule (nothing before first_snow_done; the
## charter calls the first vote 7 days on and plays its scene; a due vote waits for a2_truth_told while Act
## 2's story is on; 28 days on after each vote; the act skip moving the date once), a loss (the scene, the
## toast, the next date), Barbara's early-vote row greyed with its reason and then live, a win setting the
## Act 3 contract, votes stopping, the Objectives lines, a JSON round trip of the state, and Act 3 with the
## vote won (Wren's ask, the hand-over, Gary's run and the election don't play; the deputy and the desk
## do) against Act 3 without it (they do). Saves 99_townvote_count.png, 99_townvote_won.png and
## 99_townvote_panel.png. Leaves the game as it found it.

const TownVote = preload("res://scripts/town_vote.gd")
const Saga2 = preload("res://scripts/saga2.gd")
const Saga3 = preload("res://scripts/saga3.gd")
const Acts = preload("res://scripts/acts.gd")
const Story = preload("res://scripts/story.gd")

const VOTERS := ["rowan", "rosa", "giorgio", "sabrina", "steve", "barbara", "lars", "gary", "rebecca"]

var m: Node
var tv: Node
var stub: Node


func _until_free(limit: float) -> bool:
	var t := 0.0
	while m.story.is_playing() and t < limit:
		await m._wait(0.05)
		t += 0.05
	return not m.story.is_playing()


func _obj(id: String) -> Dictionary:
	for it in m.objectives.build_list():
		if str(it["id"]) == id:
			return it
	return {}


func _row(vid: String, id: String) -> Dictionary:
	for r in m._villager_actions(m._villager(vid)):
		if str(r.get("id", "")) == id:
			return r
	return {}


func _hearts(n: int, hearts: int) -> void:
	for i in VOTERS.size():
		Game.friend(VOTERS[i])["familiarity"] = hearts * 20 if i < n else 0


func _reset() -> void:
	for k in Game.flags.keys():
		var ks := str(k)
		if ks.begins_with("vote") or ks.begins_with("a3_") or ks.begins_with("seen_vote") or ks.begins_with("seen_a3_") or ks.begins_with("a2_") or ks.begins_with("seen_a2_") \
				or ks in ["saga3", "a2_truth_told", "first_snow_done", "town_mayor_day", "daily_scene_day", "partner", "deed_became_mayor"]:
			Game.flags.erase(k)
	Game.flags["act1_done"] = true
	Game.act = 2
	Game.hour = 10.0
	stub.set("n", 0)
	_hearts(0, 0)
	Game.flags.erase("workers")
	tv._pending = {}


func run(main: Node) -> void:
	m = main
	tv = m.town_vote
	if tv == null:
		m._check("the town_vote module is loaded", false)
		return
	var keep := {"flags": Game.flags.duplicate(true), "friends": Game.friends.duplicate(true), "day": Game.day, "hour": Game.hour,
		"clock": Game.time_running, "act": Game.act, "pos": m.player.position, "revival": m.get("revival"),
		"saga2": Saga2.on, "saga3": Saga3.on, "shift": Acts.extra_shift.duplicate()}
	var scr := GDScript.new()
	scr.source_code = "extends Node\nvar n := 0\nfunc count() -> int:\n\treturn n\nfunc active() -> bool:\n\treturn false\nfunc is_legacy() -> bool:\n\treturn false\n"
	scr.reload()
	stub = Node.new()
	stub.set_script(scr)
	m.set("revival", stub)
	Game.time_running = false
	Game.day = 30
	m.hud.hide_dialogue()
	m.story.auto = true
	m.story.auto_line = 0.01
	Story.load_all()
	var errs: Array = Story.errors.filter(func(e): return "vote.scene" in str(e)).duplicate()
	errs.append_array(Story.validate().filter(func(e): return "vote.scene" in str(e)))
	var ids: Array = Story.scenes().keys().filter(func(k): return str(Story.scenes()[k]["where"]).contains("vote.scene"))
	m._check("vote.scene parses cleanly: %d scenes, %s" % [ids.size(), str(errs)], errs.is_empty() and ids.size() == 2)
	m._check("the module is on for this check", TownVote.on)
	_reset()

	# --- the count's parts and their caps
	var p: Dictionary = tv.preview()
	m._check("preview keys and totals (%s)" % str(p), p.has("nora") and p.has("wren") and p.has("need") and p.has("total") and p.has("parts") \
		and int(p["total"]) == 25 and int(p["need"]) == 13 and int(p["nora"]) + int(p["wren"]) == 25 and (p["parts"] as Array).size() == 4)
	_hearts(5, 4)
	var friends: int = int(tv.preview()["parts"][0][1])
	m._check("friends: five voters at 4 hearts count 5 (%d)" % friends, friends == 5)
	_hearts(5, 3)
	m._check("friends: 3 hearts is not enough (%d)" % int(tv.preview()["parts"][0][1]), int(tv.preview()["parts"][0][1]) == 0)
	_hearts(9, 5)
	stub.set("n", 12)
	Game.flags["workers"] = {"grannies": [{}, {}, {}], "kids": [{}, {}, {}, {}]}
	p = tv.preview()
	var rep_level := int(p["parts"][2][1])
	m._check("caps: friends 9, restored 7 (of 12), helpers 4 (of 7) (%s)" % str(p["parts"]),
		int(p["parts"][0][1]) == 9 and int(p["parts"][1][1]) == 7 and int(p["parts"][3][1]) == 4 and rep_level >= 0 and rep_level <= 5)
	m._check("nora is the sum, at most 25 (%d), wren the rest (%d)" % [int(p["nora"]), int(p["wren"])],
		int(p["nora"]) == mini(25, 9 + 7 + rep_level + 4) and int(p["wren"]) == 25 - int(p["nora"]))
	_reset()

	# --- the schedule
	tv.update()
	m._check("no charter before first_snow_done: not called, no date", not TownVote.f("vote_called") and tv.next_day() == -1)
	Game.flags["first_snow_done"] = true
	var d0 := Game.day
	tv.update() # called now; the charter scene plays in the same tick (10:00, nothing else going on)
	m._check("the charter is called: first vote 7 days on (day %d), its scene plays" % tv.next_day(),
		TownVote.f("vote_called") and tv.next_day() == d0 + 7 and m.story.playing == "vote_charter")
	await _until_free(30.0)
	m._check("the charter scene ran once and is done", not TownVote.st().get("charter_due", false))
	m._check("the side line: town vote %s (the date chip shows the season's day, so no game day)" % tv.when_text(tv.next_day()), str(_obj("town_vote:next").get("text", "")).begins_with("Town vote %s" % tv.when_text(d0 + 7)) and tv.when_text(Game.day + 7) == "in 7 days" and tv.when_text(Game.day + 1) == "tomorrow")
	m._check("it points at Barbara", _obj("town_vote:next").get("target") == m._villager("barbara"))

	# a due vote waits for Wren's confession while Act 2's story is on
	Saga2.on = true
	Game.day = d0 + 8
	tv.update()
	m._check("due but a2_truth_told isn't set: waits (vote_day_due %s, not playing)" % str(Game.flags.get("vote_day_due")),
		Game.flags.get("vote_day_due") == false and not m.story.is_playing() and int(Game.flags.get("vote_n", 0)) == 0)
	Game.flags["a2_truth_told"] = true
	_hearts(2, 4) # 2 friends: a loss
	stub.set("n", 1)
	tv.update()
	m._check("the confession is told: the vote is due", Game.flags.get("vote_day_due") == true and m.story.playing == "vote_count")
	# let the count scene be seen: a slower scene, held on Barbara's tally
	m.story.auto_line = 0.01
	await _until_free(30.0)
	var p_lost: Dictionary = {"nora": int(Game.flags.get("vote_last_nora", -1)), "wren": int(Game.flags.get("vote_last_wren", -1))}
	var tally := "Nora: %d. Wren: %d." % [int(p_lost["nora"]), int(p_lost["wren"])]
	var lines: Array = m.story.shown.filter(func(s): return tally in str(s))
	m._check("a loss: %d to %d, no mayor, vote_n 1, the numbers read out in the scene (%s)" % [p_lost["nora"], p_lost["wren"], str(lines.size())],
		int(p_lost["nora"]) < 13 and int(p_lost["nora"]) + int(p_lost["wren"]) == 25 and not TownVote.f("vote_won") and not TownVote.f("a3_mayor")
		and int(Game.flags.get("vote_n", 0)) == 1 and lines.size() >= 1)
	m._check("a loss: the next vote is 28 days on (day %d)" % tv.next_day(), tv.next_day() == Game.day + 28)
	var obj: Dictionary = _obj("town_vote:next")
	m._check("the side line shows the count: %s" % str(obj.get("text", "")),
		str(obj.get("text", "")).contains("you'd get %d of 25 (13 to win)" % int(tv.preview()["nora"])) and str(obj.get("text", "")).contains(tv.when_text(tv.next_day())))

	# --- the act skip moves the date, once
	var next0: int = tv.next_day()
	var mine := 0
	for cb in Acts.extra_shift:
		if cb is Callable and (cb as Callable).get_object() == tv:
			mine += 1
	m._check("one shift callable registered for the module (%d)" % mine, mine == 1)
	m.act_frame._shift(28)
	m._check("the skip's shift moves the date by exactly 28 (%d -> %d)" % [next0, tv.next_day()], tv.next_day() == next0 + 28)
	Game.flags["vote"]["next"] = next0

	# --- the early vote
	var barb: Dictionary = _row("barbara", "town_vote_early")
	m._check("Barbara's early-vote row is there greyed with why (%s)" % str(barb.get("label", "")),
		not barb.is_empty() and barb.get("enabled", true) == false and str(barb["label"]).contains("you need 13"))
	m._check("and no 'call now' objective yet", _obj("town_vote:early").is_empty())
	_hearts(9, 4)
	stub.set("n", 5)
	barb = _row("barbara", "town_vote_early")
	m._check("count of %d: the row is live (%s)" % [int(tv.preview()["nora"]), str(barb.get("label", ""))],
		barb.get("enabled", false) == true and str(barb["label"]) == "Call a vote now (the charter allows it)")
	m._check("the Objectives line says to ask Barbara: %s" % str(_obj("town_vote:early").get("text", "")),
		str(_obj("town_vote:early").get("text", "")).begins_with("Call a vote now: ask Barbara") and _obj("town_vote:next").is_empty())
	Game.flags["vote"]["early_day"] = Game.day - 2
	var why: String = tv.early_why()
	m._check("an early vote two days ago: wait 5 more days (%s)" % why, why.contains("5 more days"))
	Game.flags["vote"]["early_day"] = Game.day - 7
	m._check("seven days on it can be called again", tv.early_why() == "")
	# the panel
	m._villager_action(m._villager("barbara"), "town_vote_panel")
	await m._wait(0.3)
	m._check("the breakdown panel opens, counts as an open panel, and Esc shuts it", tv.panel.visible and m.panel_open())
	await m._shot("99_townvote_panel.png")
	tv._key(KEY_ESCAPE, false)
	m._check("Esc closes it", not tv.panel.visible)

	# call it: the win
	Game.hour = 10.0
	m.story.pause_on = "Citizens! I have counted twice"
	m.story.auto_line = 0.1
	m._villager_action(m._villager("barbara"), "town_vote_early")
	var t := 0.0
	while not m.story.holding and t < 30.0:
		await m._wait(0.1)
		t += 0.1
	var shot_count: bool = m.story.holding
	await m._wait(0.3)
	await m._shot("99_townvote_count.png")
	m.story.pause_on = "Mayor Nora. Oh, that sounds right. Let me"
	m.story.holding = false
	t = 0.0
	while not m.story.holding and t < 30.0:
		await m._wait(0.1)
		t += 0.1
	await m._wait(0.3)
	await m._shot("99_townvote_won.png")
	m.story.pause_on = ""
	m.story.holding = false
	m.story.auto_line = 0.01
	await _until_free(30.0)
	m._check("the count was shot while the scene played", shot_count)
	m._check("a win: vote_won, a3_mayor, route elected, a3_win_any/good, a3_mayor_asked, a3_election_done, town_mayor_day",
		TownVote.f("vote_won") and TownVote.f("a3_mayor") and str(Game.flags.get("a3_mayor_route")) == "elected" and TownVote.f("a3_win_any")
		and TownVote.f("a3_win_good") and TownVote.f("a3_mayor_asked") and TownVote.f("a3_election_done") and int(Game.flags.get("town_mayor_day", 0)) == Game.day)
	m._check("the win is recorded: vote_n 2, last count %d to %d" % [int(Game.flags.get("vote_last_nora", 0)), int(Game.flags.get("vote_last_wren", 0))],
		int(Game.flags.get("vote_n", 0)) == 2 and int(Game.flags.get("vote_last_nora", 0)) >= 13)
	var nv: int = int(Game.flags["vote_n"])
	Game.day += 60
	Game.hour = 10.0
	tv.update()
	m._check("votes stop once she has won (no scene, no row, no objective, vote_n unchanged)",
		not m.story.is_playing() and int(Game.flags["vote_n"]) == nv and _row("barbara", "town_vote_early").is_empty()
		and _obj("town_vote:next").is_empty() and _obj("town_vote:early").is_empty() and Game.flags.get("vote_day_due") == false)

	# --- a JSON round trip of the state
	var snap: Dictionary = (Game.flags["vote"] as Dictionary).duplicate(true)
	var back: Variant = JSON.parse_string(JSON.stringify(Game.flags))
	Game.flags["vote"] = (back as Dictionary)["vote"]
	m._check("the state survives JSON: next %d == %d, held %d" % [tv.next_day(), int(snap["next"]), (TownVote.st()["held"] as Array).size()],
		tv.next_day() == int(snap["next"]) and (TownVote.st()["held"] as Array).size() == (snap["held"] as Array).size())
	tv.update()
	m._check("and after the round trip still nothing is held", not m.story.is_playing())

	# --- an old save: already mayor
	_reset()
	Game.flags["a3_mayor"] = true
	tv.update()
	m._check("an old save with a3_mayor: vote_won, votes over", TownVote.f("vote_won") and not m.story.is_playing())

	# --- not before Act 2, and no vote in Act 3
	_reset()
	Game.act = 1
	Game.flags["first_snow_done"] = true
	tv.update()
	m._check("Act 1: no charter", not TownVote.f("vote_called"))
	Game.act = 3
	tv.update()
	m._check("Act 3 with the snow done: charter flag set silently, no scene, no hold", TownVote.f("vote_called") and not m.story.is_playing() and Game.flags.get("vote_day_due") == false)

	# --- Act 3 with the vote won: no ask, hand-over, run or election; the deputy and desk come
	Saga3.on = true
	Saga2.on = false
	var sg: Node = m.saga3
	for pass_won in [true, false]:
		_reset()
		Game.flags["acts_log"] = {"3": {"day": Game.day, "secs": 0}}
		Game.act = 3
		Game.flags["a2_truth_told"] = true
		if pass_won:
			Game.flags["first_snow_done"] = true
			tv.call_charter()
			tv.finish({"nora": 15, "wren": 10, "need": 13}, true, false)
		sg.update()
		var won: bool = pass_won
		var tag := "vote won" if pass_won else "no vote"
		m._check("%s: Wren's ask %s" % [tag, "is closed" if won else "plays"], Story.can_play("a3_wren_asks") == (not won))
		m._check("%s: the hand-over, Gary's run and the election are %s" % [tag, "closed" if won else "not yet open (flags unset)"],
			not Story.can_play("a3_handover") and not Story.can_play("a3_gary_runs") and not Story.can_play("a3_election"))
		var ids3: Array = sg.objectives().map(func(o): return str(o["id"]))
		if won:
			m._check("%s: the objective is the deputy, not Wren's ask (%s)" % [tag, str(ids3)], ids3.has("saga3:deputy") and not ids3.has("saga3:wren_asks"))
		else:
			m._check("%s: the objective is Wren's ask (%s)" % [tag, str(ids3)], ids3.has("saga3:wren_asks"))
		if won:
			m._check("the vote win keeps its route and its flags into Act 3", str(Game.flags.get("a3_mayor_route")) == "elected" and TownVote.f("a3_mayor"))
			Game.day += 4
			sg.update()
			m.story.auto_choices = []
			m._check("day 4: Wren's deputy scene can play", Story.can_play("a3_wren_deputy"))
			Game.flags.erase("daily_scene_day")
			m._villager_action(m._villager("wren"), "talk")
			var sid: String = m.story.playing
			await _until_free(30.0)
			m.hud.hide_dialogue()
			sg.update()
			var rows: Array = m._villager_actions(m._villager("wren")).map(func(r): return str(r.get("id", "")))
			m._check("the deputy plays (%s): a3_desk_open and the mayor's business row (%s)" % [sid, str(rows)],
				sid == "a3_wren_deputy" and TownVote.f("a3_desk_open") and rows.has("saga3_desk"))
			m._villager_action(m._villager("wren"), "saga3_desk")
			await m._wait(0.3)
			m._check("the mayor's desk opens", sg.panel != null and sg.panel.visible)
			sg.close()
	# --- a reload makes a second module: its templates must not be the first one's filled-in ops
	_reset()
	p = tv.preview()
	tv.prime("vote_count", p)
	var fresh: Node = load("res://scripts/town_vote.gd").new()
	fresh.main = m
	fresh.data = tv.data
	var q: Dictionary = {"nora": 17, "wren": 8, "need": 13, "total": 25, "parts": []}
	fresh.prime("vote_count", q)
	var txt := ""
	for op in Story.scenes()["vote_count"]["ops"]:
		for key in ["text", "prompt"]:
			if (op as Dictionary).has(key):
				txt += str(op[key]) + "\n"
	m._check("a fresh TownVote primes again with the new numbers (Nora: 17. Wren: 8.)", "Nora: 17" in txt and "Wren: 8" in txt and not ("{votes_" in txt))
	fresh.free()
	tv.prime("vote_count", tv.preview())
	# Barbara's count row is hidden before the charter is called
	_reset()
	Game.flags.erase("vote_called")
	m._check("no 'Check the vote count' row before the charter", tv._rows(m._villager("barbara")).is_empty())
	Game.flags["vote_called"] = true
	m._check("the row shows once the charter is called", tv._rows(m._villager("barbara")).size() >= 1)
	_reset()

	# --- put everything back
	Saga2.on = keep["saga2"]
	Saga3.on = keep["saga3"]
	m.set("revival", keep["revival"])
	if is_instance_valid(stub):
		stub.free()
	Acts.extra_shift = keep["shift"]
	Game.flags = keep["flags"]
	Game.friends = keep["friends"]
	Game.day = keep["day"]
	Game.hour = keep["hour"]
	Game.act = keep["act"]
	Game.time_running = keep["clock"]
	m.player.position = keep["pos"]
	m.story.auto_choices = []
	m.story.pause_on = ""
	m.hud.hide_dialogue()
