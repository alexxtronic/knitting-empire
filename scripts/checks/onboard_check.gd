extends RefCounted
## --only=onboard: the step-by-step guide card (tutorial.gd's "guide" lessons, guide_card.gd, guide_ring.gd;
## docs/review_2026-12-09/onboarding.md, Alex 2026-12-09). With the tutorial on and each lesson's story
## window opened by its flag: the card shows the step with its guide, stays until the step is done by
## the action, ticks on to the next and closes with the lesson's words; one teacher at a time (no keycap
## hint or tip while it's up, Act 1's @tip toasts quiet); it sits down the left under the Objectives box,
## inside the screen, clear of the ringed button and the open panel; a save and load mid-step brings the
## same card back; a lesson ends silently when its story flag moves on; Skip leaves the story's goal
## alone; Settings' switch turns them off; an old save past Act 1 is never shown Act 1's lessons; after
## Act 1 the catching lesson is the first main objective. Saves 99_onboard_*.png.

const Tutorial = preload("res://scripts/tutorial.gd")

var m: Node
var tu


func _c(label: String, ok: bool) -> void:
	m._check("onboard: " + label, ok)


func _tick(secs := 0.35) -> void:
	var t := 0.0
	while m.story.is_playing() and t < 30.0: # a scene a flag set off: read through it as she would
		if t == 0.0:
			print("ONBOARD a scene played: %s" % m.story.playing)
		if m.hud.story_has_choices():
			m.hud.story_key_choice(1)
		else:
			m.hud.story_click()
		await m._wait(0.12)
		t += 0.12
	tu.tick()
	await m._wait(secs)


func _card_ok(what: String) -> void:
	var card = tu.card
	var view := Rect2(Vector2.ZERO, m.get_viewport().get_visible_rect().size)
	var cr: Rect2 = card.get_global_rect()
	var rr: Rect2 = tu.ring.rect()
	var clear := true
	var why := ""
	for pair in [["the ringed button", rr], ["the Objectives box", m.objectives.box.get_global_rect() if m.objectives.box.is_visible_in_tree() else Rect2()],
			["the need bars", m.hud.needs_panel.get_global_rect() if m.hud.needs_panel.is_visible_in_tree() else Rect2()],
			["the knit menu", m.knit_menu._panel.get_global_rect() if m.knit_menu.visible else Rect2()],
			["the shop", m.shop_menu.get_global_rect() if m.shop_menu.visible else Rect2()]]:
		var r: Rect2 = pair[1]
		if r.size != Vector2.ZERO and r.intersects(cr.grow(-2.0)):
			clear = false
			why += " overlaps %s %s" % [pair[0], str(r)]
	_c("%s: the card %s is inside the screen and clear of the HUD%s" % [what, str(cr), why], view.encloses(cr) and clear)
	_c("%s: one teacher (no keycap hint \"%s\", no tip)" % [what, m.hud.hint_text()], m.hud.hint_text() == "" and not m.hud.tip_panel.visible)


func run(main_node: Node) -> void:
	m = main_node
	tu = m.tutorial
	var keep_flags: Dictionary = Game.flags.duplicate(true)
	var keep_inv: Dictionary = Game.inv.duplicate(true)
	var keep_slots: Array = Game.slots.duplicate()
	var keep_hour: float = Game.hour
	var keep_coins: int = Game.coins
	var keep_hints: bool = m.hints_enabled
	var keep_pos: Vector3 = m.player.position
	var away := Vector3(30, 0, -3) # between the farm and the town, in none of the story's areas
	m.player.position = away
	Tutorial.on = true
	Game.flags.erase("tutorial")
	for k in Game.flags.keys():
		if str(k).begins_with("act1_") or str(k).begins_with("met_") or str(k).begins_with("seen_act1") or str(k) in ["pen_done", "hint_walk", "hint_camera", "hint_run"]:
			Game.flags.erase(k)
	Game.hour = 10.0
	Game.inv.erase("pastry")
	m.hints_enabled = true
	m.set_mode(0)
	tu.st()["done"] = ["a_eat", "a_bed", "a_hello"]
	await m._wait(0.3)

	# --- nothing before the town tour; the first lesson once Wren leaves her free
	await _tick()
	_c("no lesson before act1_toured (lesson '%s')" % str(tu.st().get("lesson")), str(tu.st().get("lesson")) == "" and not tu.card.visible)
	Game.set_flag("act1_arrived")
	Game.set_flag("act1_toured")
	await _tick(0.5)
	_c("Finding your feet starts with Wren (lesson '%s')" % str(tu.st().get("lesson")), str(tu.st().get("lesson")) == "a_feet")
	_c("the card shows step 1 of 3 with Wren's face: \"%s\"" % tu.card.text(),
		tu.card.visible and "Click the ground" in tu.card.text() and tu.card._name.text == "Wren" and tu.card._face.texture != null and "Step 1 of 3" in tu.card._step.text)
	_c("it is not an objective in Act 1 (the story's goal leads)", tu.objective().is_empty())
	await m._wait(0.3)
	_card_ok("walk")
	await m._shot("99_onboard_feet.png")
	# a click in the world doesn't close it (hide_dialogue is the dialogue box's, not the card's)
	m.hud.hide_dialogue()
	await m._wait(5.0)
	_c("it is still up 5 s later and after the dialogue box is hidden", tu.card.visible and "Click the ground" in tu.card.text())
	# walking
	for i in 14:
		m.player.position.x += 0.8
		await m.get_tree().process_frame
	await _tick(0.4)
	_c("walking 8 m ticks it on to running (\"%s\")" % tu.card.text(), tu.card.visible and "hurry" in tu.card.text() and "Step 2 of 3" in tu.card._step.text)
	m.player.position = away

	# --- a save and load mid-step brings the same card back
	var saved: Variant = JSON.parse_string(JSON.stringify(Game.flags["tutorial"]))
	tu.card.hide_card()
	Game.flags["tutorial"] = saved
	await m._wait(0.3)
	_c("after a save and load mid-step the same card is back (\"%s\")" % tu.card.text(), tu.card.visible and "hurry" in tu.card.text())
	m.player.running = true
	m.player.path = [m.player.position + Vector3(3, 0, 0)]
	await _tick(0.3)
	m.player.running = false
	m.player.path = []
	_c("running ticks it on to the camera (\"%s\")" % tu.card.text(), "camera" in tu.card.text())
	m.cam_yaw_goal += 0.6
	await _tick(0.4)
	_c("turning the camera ends the lesson with Wren's closing words (\"%s\", done %s)" % [tu.card.text(), str(tu.st().get("done"))],
		tu.is_done("a_feet") and tu.card.visible and "Gran's house" in tu.card.text() and tu.card._tick.visible)
	await m._shot("99_onboard_feet_done.png")
	await m._wait(12.5)
	_c("the closing card goes by itself", not tu.card.visible)

	# --- the first knit: the ring on the knit menu's button
	Game.set_flag("act1_note")
	Game.inv["wool"] = 3
	m.knit_menu_in_tests = true
	await _tick(0.5)
	_c("Your first sweater starts at Gran's note, as Gran's note with no face (\"%s\")" % tu.card.text(),
		str(tu.st().get("lesson")) == "a_knit" and "rocking chair" in tu.card.text() and not tu.card._face_frame.visible)
	var chair = m.objectives._chair()
	m._perform(chair, "knit")
	await m._wait(0.5)
	await _tick(0.5)
	_c("opening the knit menu ticks it on, and the ring goes round Autopilot (%s)" % str(tu.ring.rect()),
		"Autopilot" in tu.card.text() and tu.ring.rect().size != Vector2.ZERO and tu.ring.rect().intersects(m.knit_menu._auto_btn.get_global_rect()))
	_card_ok("knit menu")
	await m._shot("99_onboard_knit_ring.png")
	m.knit_menu.close_menu()
	m.knit_menu_in_tests = false
	await m._wait(0.2)
	Game.set_flag("act1_knit")
	await _tick(0.4)
	_c("the lesson ends silently when its story flag moves on (lesson '%s', done %s)" % [str(tu.st().get("lesson")), str(tu.st().get("done"))],
		tu.is_done("a_knit") and not tu.card.visible and not (tu.st().get("seen", []) as Array).has("a_knit"))
	_c("covers_story_tips() while the tutorial is on", tu.covers_story_tips())

	# --- shopping: the ring on the shop's Seeds tab
	Game.set_flag("act1_sold")
	Game.coins = 500
	await _tick(0.5)
	_c("Shopping starts with Steve (\"%s\")" % tu.card.text(), str(tu.st().get("lesson")) == "a_shop" and tu.card._name.text == "Steve" and "Buy from Steve" in tu.card.text())
	var steve = m._villager("steve")
	m.player.position = steve.global_position + Vector3(0, 0, 1.5)
	m.shop_menu.open(steve)
	await m._wait(0.4)
	await _tick(0.4)
	var seeds_tab: Control = tu.point_control("ui:shop_tab:Seeds")
	_c("opening Steve's shop ticks it on and rings the Seeds tab (%s)" % str(tu.ring.rect()),
		"Seeds tab" in tu.card.text() and seeds_tab != null and tu.ring.rect().intersects(seeds_tab.get_global_rect()))
	_card_ok("shop")
	await m._shot("99_onboard_shop_ring.png")
	m._villager_action(steve, "buy_seeds_turnip")
	await _tick(0.4)
	_c("buying seeds ticks it on to the bag (\"%s\")" % tu.card.text(), "bag" in tu.card.text())
	m.shop_menu.close()
	m.hud.toggle_bag()
	await _tick(0.4)
	_c("opening the bag ends Shopping with Steve's words", tu.is_done("a_shop") and (tu.st().get("seen", []) as Array).has("a_shop"))
	m.hud.toggle_bag()
	m.player.position = away
	await m._wait(0.3)

	# --- reading a lesson again (the Objectives panel's Lessons row calls replay())
	await _tick() # read through the seeds scene buying them played
	tu.card.hide_card()
	tu._done_t = 0.0
	tu.replay("a_shop")
	await m._wait(0.3)
	_c("replay shows the lesson's first step with Back and Next (\"%s\")" % tu.card.text(),
		tu.card.visible and "Buy from Steve" in tu.card.text() and tu.card._replay.visible and tu.card._prev.disabled)
	tu.card.replay_step.emit(1)
	await m._wait(0.3)
	_c("Next goes on to step 2 (\"%s\")" % tu.card.text(), "Seeds tab" in tu.card.text())
	await m._shot("99_onboard_replay.png")
	tu.card.replay_step.emit(0)
	await m._wait(0.3)
	_c("Close puts it away", not tu.card.visible and tu.replaying.is_empty())
	_c("the title screen has the new-game switch (%s), on by default" % str(tu._title_check != null), tu._title_check != null and tu._title_check.text.begins_with("Tutorial popups"))

	# --- the pen: the ring on Build, then on Fences; the gate key is T
	tu.card.hide_card()
	tu._done_t = 0.0
	tu.gap = 0.0
	for k in ["act1_seeds", "act1_planted", "act1_knit2", "act1_strays"]:
		Game.set_flag(k)
	Game.inv["wood"] = 12
	await _tick(0.5)
	_c("A pen starts with Rowan, and having wood ticks it to Build (\"%s\")" % tu.card.text(),
		str(tu.st().get("lesson")) == "a_pen" and "for Fences" in tu.card.text() and tu.card._name.text == "Shepherd Rowan")
	await m._wait(0.2)
	_c("the ring is round the Build button (%s against %s)" % [str(tu.ring.rect()), str(m.hud.build_btn.get_global_rect())],
		tu.ring.rect().intersects(m.hud.build_btn.get_global_rect()))
	m.set_mode(1)
	await m._wait(0.5)
	_c("in Build & Buy it moves to Fences (%s)" % str(tu.ring.rect()), m.hud.fence_btn != null and tu.ring.rect().intersects(m.hud.fence_btn.get_global_rect()))
	_card_ok("build")
	await m._shot("99_onboard_build_ring.png")
	m.set_mode(0)
	Game.set_flag("pen_done")
	await _tick(0.4)
	_c("pen_done ends A pen", tu.is_done("a_pen"))

	# --- the dog: the ring on the Dog button, Tab plays him
	tu.gap = 0.0
	await _tick(0.5)
	_c("Working the dog starts (\"%s\") with the ring on the Dog button" % tu.card.text(),
		str(tu.st().get("lesson")) == "a_dog" and tu.ring.rect().intersects(m.hud.dog_btn.get_global_rect()))
	await m._shot("99_onboard_dog_ring.png")
	m.toggle_dog(true)
	await _tick(0.4)
	_c("playing the dog ticks it on (\"%s\")" % tu.card.text(), "behind a stray" in tu.card.text())
	m.toggle_dog(false)

	# --- Skip leaves the story's goal alone
	Game.flags["goal"] = "Rowan 2/4. Herd the two strays into your pen"
	tu.card.skip_lesson.emit()
	await _tick(0.3)
	_c("Skip ends the lesson and leaves the story's goal (\"%s\")" % str(Game.flags.get("goal")),
		tu.is_done("a_dog") and str(Game.flags.get("goal")).begins_with("Rowan 2/4") and not tu.card.visible)

	# --- Settings' switch turns them off for this save
	Game.set_flag("act1_flock_in")
	tu.gap = 0.0
	await _tick(0.4)
	var was_on: bool = tu.card.visible
	m.hud.settings_panel.visible = true
	await m._wait(0.2)
	var sw: CheckButton = tu._settings_check
	_c("Settings has a Tutorial popups switch, on", sw != null and sw.button_pressed)
	if sw != null:
		sw.button_pressed = false
	await _tick(0.3)
	_c("turning it off hides the card (was up: %s) and no lesson runs" % str(was_on), was_on and not tu.card.visible and not tu.active())
	if sw != null:
		sw.button_pressed = true
	m.hud.settings_panel.visible = false
	await m._wait(0.2)

	# --- an old save past Act 1: Act 1's lessons are done unseen, catching leads
	Game.flags["tutorial"] = {"done": [], "lesson": "", "step": 0, "base": {}, "told": []}
	Game.set_flag("act1_done")
	await _tick(0.4)
	var unseen := true
	for l in tu.lessons():
		var id := str(l.get("id"))
		if id.begins_with("a_") and l.get("any_act", false) != true and not tu.is_done(id):
			unseen = false
	_c("an old save past Act 1 marks Act 1's lessons done unseen, and Finding your way comes first unless she has tracked an objective (lesson now '%s')" % str(tu.st().get("lesson")),
		unseen and (tu.st().get("seen", []) as Array).is_empty())
	_c("the crops lesson isn't skipped for a player who never saw the planting card", not tu.is_done("crops") or str(tu.st().get("lesson")) == "crops")
	var room: int = m.wildlife.pen_room() if m.wildlife != null else 0
	if room > 0:
		tu.st()["lesson"] = ""
		tu.st()["done"] = (tu.st()["done"] as Array).filter(func(x): return x != "b_catch") + ["b_way"]
		await _tick(0.4)
		var ob: Dictionary = tu.objective()
		_c("with room in a pen, catching is the first main objective (\"%s\")" % str(ob.get("text", "")),
			str(tu.st().get("lesson")) == "b_catch" and "Catching" in str(ob.get("text", "")) and tu.card.visible)
		await m._shot("99_onboard_catch.png")
	else:
		print("ONBOARD no pen room on this farm: the catching lesson's start isn't checked here")

	# put it all back
	tu.card.hide_card()
	Tutorial.on = false
	Game.flags = keep_flags
	Game.inv = keep_inv
	Game.slots = keep_slots
	Game.hour = keep_hour
	Game.coins = keep_coins
	m.hints_enabled = keep_hints
	m.player.position = keep_pos
	m.set_mode(0)
	await m._wait(0.3)
