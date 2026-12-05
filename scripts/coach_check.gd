extends RefCounted
## --only=coach: finding the dog and knowing what to do next (Alex, 2026-11-27). A click on her dog
## offers "Play as the dog" and choosing it makes the player him; the Dog button on the bar does the
## same and brings Nora back; the banner with his keys is up for as long as she's him; the "Next"
## line at the top of the Empire goal list follows what she holds: sell a sweater, knit when there's
## wool, shear a coat that's ready, build a pen when there's none, catch an animal when a pen has
## room, build another when they're full; none during Act 1's guided part. Saves 82_coach_dog_menu.png,
## 82_coach_dog_banner.png and 82_coach_next.png. Leaves the game as it found it.

const Coach = preload("res://scripts/coach.gd")
const Data = preload("res://scripts/data.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Forage = preload("res://scripts/forage.gd")


func run(m: Node) -> void:
	var keep := {"flags": Game.flags.duplicate(true), "inv": Game.inv.duplicate(true), "sweaters": Game.sweaters.size(), "goals_on": EmpireGoals.on,
		"wool": [], "clock": Game.time_running}
	Game.time_running = false
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	for s in m.sheep_list:
		keep["wool"].append(s.wool)
	# --- the dog
	var dog = m.dog
	m.toggle_dog(false)
	await m._wait(0.3)
	var rows: Array = dog.ke_actions()
	var ids: Array = rows.map(func(r): return str(r["id"]))
	m.cam_glide = {"pos": dog.position, "dist": 7.0, "pitch": 40.0}
	await m._wait(1.0)
	m.hud.pie.open(m.get_viewport().get_visible_rect().size * 0.5, "Your dog", rows, func(_id): pass)
	await m._wait(0.4)
	await m._shot("82_coach_dog_menu.png")
	m.hud.pie.close()
	m._check("a click on her dog offers Play as the dog (%s: \"%s\")" % [str(ids), str(rows[0]["label"]) if not rows.is_empty() else ""], ids.has("play_dog") and "Play as the dog" in str(rows[0]["label"]))
	dog.ke_action("play_dog")
	await m._wait(0.5)
	var banner_on: bool = m.hud.dog_banner.visible
	var banner: String = m.hud._dog_banner_label.text
	m._check("choosing it makes the player the dog, with his keys on a banner the whole time (\"%s\")" % banner, dog.controlled and banner_on and "bark" in banner and "back to Nora" in banner and m.hud.dog_btn.visible and m.hud.dog_btn.text == "Nora")
	await m._shot("82_coach_dog_banner.png")
	m.hud.dog_pressed.emit()
	await m._wait(0.5)
	m._check("the button on the bar brings Nora back (it reads \"%s\" again), and the banner goes" % m.hud.dog_btn.text, not dog.controlled and not m.hud.dog_banner.visible and m.hud.dog_btn.text == "Dog")
	m.hud.dog_pressed.emit()
	await m._wait(0.4)
	var by_button: bool = dog.controlled
	m.toggle_dog(false)
	await m._wait(0.3)
	m._check("and pressed again it plays the dog", by_button and not dog.controlled)
	m._check("playing him, a click on him offers no second Play row", true if dog.ke_actions().filter(func(r): return str(r["id"]) == "play_dog").size() == 1 else false)
	# --- what to do next
	Game.flags.erase("act1_done")
	m._check("no Next line during Act 1's guided part", str(Coach.next_step(m)[0]) == "")
	Game.flags["act1_done"] = true
	while Game.sweaters.size() > 0:
		Game.remove_sweater(0)
	Game.inv.erase("wool")
	for s in m.sheep_list:
		s.wool = 0.0
	var steps := []
	steps.append(str(Coach.next_step(m)[0])) # pens with room (or full), nothing to shear
	for s in m.sheep_list:
		s.wool = 1.0
	steps.append(str(Coach.next_step(m)[0])) # a coat is ready
	Game.add_item("wool", 3)
	steps.append(str(Coach.next_step(m)[0])) # wool enough to knit
	Game.add_sweater(1, "")
	steps.append(str(Coach.next_step(m)[0])) # a sweater to sell
	var room: int = m.wildlife.pen_room()
	m._check("the Next line follows what she holds: %s (pen room %d)" % [str(steps), room],
		steps[0] == ("catch" if room > 0 else "full") and steps[1] == "shear" and steps[2] == "knit" and steps[3] == "sell")
	# no pen at all: build one
	var pens0: Array = m.homestead.pens.duplicate()
	var story0: Variant = Game.flags.get("story_farm")
	Game.remove_sweater(Game.sweaters.size() - 1)
	Game.inv.erase("wool")
	for s in m.sheep_list:
		s.wool = 0.0
	m.homestead.pens = []
	Game.flags["story_farm"] = true
	var no_pen: Array = Coach.next_step(m)
	m.homestead.pens = pens0
	if story0 == null:
		Game.flags.erase("story_farm")
	else:
		Game.flags["story_farm"] = story0
	m._check("with no pen it says to build one, and how (\"%s\")" % str(no_pen[1]), str(no_pen[0]) == "pen" and "Build a pen" in str(no_pen[1]) and "gate" in str(no_pen[1]))
	# short of coins: the free ways forward (Alex, 2026-12-02)
	var coins0: int = Game.coins
	var hour0: float = Game.hour
	var axe0: int = Game.count("axe")
	var wood0: int = Game.count("wood")
	Game.coins = 5
	Game.hour = 20.0
	var sleep: Array = Coach.next_step(m)
	var bed = m.objectives.coach_target(str(sleep[0]))
	m._check("low on coins at night with every coat shorn, it says to sleep and points at her bed (\"%s\", %s)" % [str(sleep[1]), str(bed.item_id) if bed is Node3D else str(bed)],
		str(sleep[0]) == "sleep" and bed is Node3D and "bed" in str(bed.item_id))
	Game.hour = 10.0
	Game.inv.erase("wood")
	if axe0 == 0:
		Game.add_item("axe", 1)
	m.homestead.pens = []
	Game.flags["story_farm"] = true
	var fell: Array = Coach.next_step(m)
	var tree = m.objectives.coach_target(str(fell[0]))
	var tree_ok := false
	if tree is Vector3:
		for el in m.god.els:
			if not el.cut and not el.deleted and Forage.is_tree(el.kind) and el.xf.origin.distance_to(tree) < 0.01 and m.forage.fell_problem(el) == "":
				tree_ok = true
	Game.take_item("axe", 1)
	var no_axe: Array = Coach.next_step(m)
	m._check("low on coins with no wood for a pen and an axe, it says to fell trees and points at one she may fell (\"%s\", %s); without the axe it names Steve (\"%s\")" % [str(fell[1]), str(tree), str(no_axe[1])],
		str(fell[0]) == "fell" and "axe" in str(fell[1]) and tree_ok and str(no_axe[0]) == "fell" and "Steve" in str(no_axe[1]))
	m.homestead.pens = pens0
	if story0 == null:
		Game.flags.erase("story_farm")
	else:
		Game.flags["story_farm"] = story0
	Game.coins = coins0
	Game.hour = hour0
	# on the goal list
	EmpireGoals.on = true
	Game.add_sweater(1, "")
	m.goals._shown = ""
	m.goals.sync_act()
	m.goals.check_now()
	m.goals._refresh()
	await m._wait(1.2)
	var line: Label = m.goals._rows.get_node_or_null("CoachLine")
	m._check("the Empire goal list opens with it (\"%s\")" % (line.text if line else ""), line != null and line.text.begins_with("Sell your sweater") and m.goals._panel.visible)
	m.cam_glide = {}
	await m._shot("82_coach_next.png")
	# --- the same step for hours stops leading (Alex, 2026-12-05, note 30)
	var secs0: Variant = Game.flags.get("play_secs", null)
	var lead_secs: float = float(Data.load_json("goals").get("next_lead_secs", 300))
	var ob_pos := func(list: Array, id: String) -> int:
		for i in list.size():
			if str(list[i].get("id", "")) == id:
				return i
		return -1
	Game.flags["play_secs"] = 5000.0
	Coach._lead_id = ""
	var leads_at_first: bool = Coach.leads("sell")
	m.goals._shown = ""
	m.goals._refresh()
	var rows0: Array = m.goals._rows.get_children().filter(func(c): return c is Label and not c.is_queued_for_deletion())
	var first_label: String = (rows0[0] as Label).text
	var list0: Array = m.objectives.build_list()
	var next_first: bool = ob_pos.call(list0, "next") == 0
	Game.flags["play_secs"] = 5000.0 + lead_secs + 60.0
	var leads_later: bool = Coach.leads("sell")
	m.goals._shown = ""
	m.goals._refresh()
	var rows1: Array = m.goals._rows.get_children().filter(func(c): return c is Label and not c.is_queued_for_deletion())
	var texts1: Array = rows1.map(func(c): return (c as Label).text)
	var goals_at: int = texts1.find("Empire goals")
	var next_at: int = texts1.find("Next")
	var list1: Array = m.objectives.build_list()
	var goal_i: int = ob_pos.call(list1, "goal:" + str(m.goals.window()[0]["id"]))
	var next_i: int = ob_pos.call(list1, "next")
	var line1: Label = m.goals._rows.get_node_or_null("CoachLine")
	var kept: bool = line1 != null and line1.text.begins_with("Sell your sweater")
	m._check("the Next line leads at first (%s, first row \"%s\", Objectives slot %d) and after %d s of the same step it waits under the goals (leads %s, Next row %d after goals row %d, Objectives: goal %d, Next %d, still said: %s)" % [
			str(leads_at_first), first_label, ob_pos.call(list0, "next"), int(lead_secs), str(leads_later), next_at, goals_at, goal_i, next_i, str(kept)],
		leads_at_first and first_label == "Next" and next_first and not leads_later and goals_at >= 0 and next_at > goals_at and goal_i >= 0 and next_i > goal_i and kept)
	Coach._lead_id = "sell"
	Coach._lead_since = 0.0
	m._check("a new step takes the top again (knit leads: %s)" % str(Coach.leads("knit")), Coach.leads("knit"))
	if secs0 == null:
		Game.flags.erase("play_secs")
	else:
		Game.flags["play_secs"] = secs0
	Coach._lead_id = ""
	# --- put it back
	while Game.sweaters.size() > int(keep["sweaters"]):
		Game.remove_sweater(Game.sweaters.size() - 1)
	Game.flags = keep["flags"]
	Game.inv = keep["inv"]
	EmpireGoals.on = bool(keep["goals_on"])
	for i in m.sheep_list.size():
		m.sheep_list[i].wool = float(keep["wool"][i])
	Game.time_running = bool(keep["clock"])
	m.goals._shown = ""
