extends RefCounted
## What to do next, in one line, from what she has right now (Alex, 2026-11-27: "Make more prompts
## for what to do next, make it clear they should build a pen to store the animals in it. Chapter
## one is all about setting up the foundations, getting the pen built, getting animals in the pen
## and selling sweaters."). The loop read backwards from the money: a sweater in her bag is sold
## first, then wool enough is knitted, then a coat that's ready is shorn or combed, then an animal
## is caught for a pen with room, and before any of that a pen is built.
## Shown as the first line of the Empire goal list (empire_goals.gd), once Act 1's guided part is
## done (the story's own goal line leads until then). Every line is a draft.

const Keys = preload("res://scripts/keybinds.gd")
const Data = preload("res://scripts/data.gd")


## Alex, 2026-12-05 (note 30): after hours of "Sell your sweater" the Next line hogged the first slot
## of the goals box. It leads only while the same step has been showing for under `next_lead_secs`
## of play (data/goals.json, 300); after that it waits under the goals, and comes back to the top
## the moment the step changes. Tracked in play seconds (Game.flags["play_secs"]), per session.
static var _lead_id := ""
static var _lead_since := 0.0


## True while the step `id` should lead the list. Call it from whatever draws the list (idempotent).
static func leads(id: String) -> bool:
	if id == "":
		return false
	var now := float(Game.flags.get("play_secs", 0.0))
	if id != _lead_id or now < _lead_since:
		_lead_id = id
		_lead_since = now
	return now - _lead_since < float(Data.load_json("goals").get("next_lead_secs", 300))


## [id, text]: the id is what the checks read; "" when there's nothing to say.
static func next_step(main: Node) -> Array:
	if main == null or Game.flag("act1_done") != true or Game.flag("a4_ended") == true:
		return ["", ""]
	var wl = main.wildlife
	var dog_key: String = Keys.key_name(Keys.bound("dog"))
	if Game.count("sweater") > 0:
		return ["sell", "Sell your sweater. Offer it to anyone in town: a red pin over someone's head means they want one today and will pay well, everyone else pays a little less. Or rent the market stall in the square after noon: buyers come to you there and offer more."]
	if Game.has_item("wool", 3):
		return ["knit", "Knit a sweater: click the rocking chair. (Wild fibre knits a rarer one.)"]
	# name the ones that are ready, so she clicks the right one and not a shorn penmate (Alex, 2026-12-02:
	# "Told me to comb animal but it was already naked")
	var names: Array = []
	for s in main.sheep_list:
		if is_instance_valid(s) and s.has_method("is_woolly") and s.is_woolly():
			names.append("sheep")
	if wl:
		for a in wl.penned():
			if a.has_method("has_fur") and a.has_fur():
				names.append(str((a.info as Dictionary).get("name", a.species)).to_lower())
	if not names.is_empty():
		var more := "" if names.size() == 1 else " and %d more" % (names.size() - 1)
		return ["shear", "Shear your %s%s: the coat has grown back. Click it in the pen and choose Shear." % [names[0], more]]
	if wl == null:
		return ["", ""]
	# short of coins: the free ways forward (Alex, 2026-12-02: "encourage chopping wood or sleeping so
	# animals get more fur when coin is low"). Numbers in data/economy.json "coach".
	var c: Dictionary = Data.load_json("economy").get("coach", {})
	if Game.coins < int(c.get("low_coins", 60)):
		var animals: int = main.sheep_list.filter(func(s): return is_instance_valid(s)).size() + wl.penned().size()
		if animals > 0 and Game.hour >= float(c.get("sleep_from", 17)):
			return ["sleep", "Sleep till morning: their coats grow back overnight, and shorn lamb wool is free. Click your bed."]
		if (wl.pens().is_empty() or wl.pen_room() <= 0) and Game.count("wood") < int(c.get("pen_wood", 9)):
			if Game.count("axe") > 0:
				return ["fell", "Fell trees for wood (free with your axe) to build another pen: click a tree's trunk with the axe in hand. More pens, more animals, more lamb wool."]
			return ["fell", "Fell trees for wood to build another pen: Steve sells an axe, and every tree outside town is then free wood."]
	if wl.pens().is_empty():
		return ["pen", "Build a pen to keep animals in: get wood (Steve sells it, or fell a tree), open Build (B), press F and click to lay fence round a patch of your farm, then set a gate in it (T, or the Gate button)."]
	if wl.pen_room() > 0:
		if not wl.following().is_empty():
			return ["lead", "Lead it home: walk the dog back to your pen and in through the gate."]
		if wl.catch_full_text() != "":
			return ["caught_enough", "That's enough catching for today (%d of %d caught). Shear and knit what you have: more can be caught tomorrow." % [wl.caught_today(), wl.catch_limit()]]
		return ["catch", "Catch an animal for your pen: click the dog and choose Play as the dog (or press %s), go up to a wild animal, and bark (right-click) until its Fright bar fills. Then lead it home.  (%d of %d caught today)" % [dog_key, wl.caught_today(), wl.catch_limit()]]
	return ["full", "Your pens are full and the coats are growing back. Build another pen (Build, then F) for more animals, or buy lamb wool from Rosa while you wait."]
