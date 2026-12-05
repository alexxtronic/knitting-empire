extends Node
## The witch of Hexwood Hollow's errands and her potion (2026-12-01, data/witch.json). She is Thistle,
## the hamlet's keeper (hamlets.gd, "witch": true in data/hamlets.json), in Alex's Hyper3D witch model.
##
## - One errand at a time into Maple Grove (a pastry from Giorgio, wool from Rosa...): her menu's
##   "Ask if she needs anything" sets it, "Give her ..." hands it over and she gives a witch_potion.
## - The potion goes in the bag; a second click on it in her hand drinks it (main.eat_item() ->
##   drink()), and all six needs stay full for potion_days game days (`active()`, kept up in _process).
## - So it can't be farmed: no errands before from_flag, none while she carries a potion or one is
##   working, the next waits rest_days after the last potion was handed over, and a potion is never
##   drunk on top of another.
## - State: Game.flags["witch"] ({"errand": index or -1, "next": the index after, "given_at": game
##   hour, "potions": count}) and Game.flags["potion_until"] (game hour, OnlineStore.now_h()). Saves
##   bring numbers back as floats: read them with int() and float().

const Data = preload("res://scripts/data.gd")
const OnlineStore = preload("res://scripts/online_store.gd")
const Hud = preload("res://scripts/hud.gd")
const POTION := "witch_potion"
const WinterSpirit = preload("res://scripts/winter_spirit.gd")

var main
var data := {}
var _was_on := false


func _ready() -> void:
	name = "Witch"
	data = Data.load_json("witch")


static func now_h() -> float:
	return OnlineStore.now_h()


static func st() -> Dictionary:
	var s = Game.flags.get("witch", {})
	if not (s is Dictionary):
		s = {}
	return s


static func _save(s: Dictionary) -> void:
	Game.flags["witch"] = s


func errands() -> Array:
	return data.get("errands", [])


## The errand she has set Nora now, or {}.
func current() -> Dictionary:
	var i := int(st().get("errand", -1))
	var e := errands()
	return e[i] if i >= 0 and i < e.size() else {}


## While a potion of hers is working.
static func active() -> bool:
	return float(Game.flags.get("potion_until", -1.0)) > now_h()


## Game days left on the potion (0 when none is working).
static func days_left() -> float:
	return maxf(0.0, (float(Game.flags.get("potion_until", -1.0)) - now_h()) / 24.0)


func _line(key: String) -> String:
	return str(data.get("lines", {}).get(key, ""))


## "" if she'll set an errand now, else her reason (a line from the data).
func why_not() -> String:
	var f := str(data.get("from_flag", ""))
	if f != "" and Game.flag(f) != true:
		return _line("not_yet")
	if WinterSpirit.cursed(): # her cauldron is in Rimefall: no errands until Nora pays for a new one
		return _line("cursing")
	if Game.count(POTION) > 0:
		return _line("holding")
	if active():
		return _line("working")
	var s := st()
	if s.has("given_at") and now_h() < float(s["given_at"]) + float(data.get("rest_days", 9)) * 24.0:
		return _line("resting")
	return ""


## What an errand takes, in the order she'd hand it over: its item, then (with "bakery": true) any of
## Giorgio's goods, so a cinnamon roll does for "a pastry" (Alex, 2026-12-05).
func accepted(e: Dictionary) -> Array:
	var out: Array = [str(e.get("item", ""))]
	if bool(e.get("bakery", false)) and main != null:
		for id in main.bakery_goods():
			if not out.has(str(id)):
				out.append(str(id))
	return out


## How many of what it takes she carries, all kinds together.
func have_n(e: Dictionary) -> int:
	var n := 0
	for id in accepted(e):
		n += Game.count(str(id))
	return n


## The kind she'd hand over: the first she carries, else the errand's own item.
func held_item(e: Dictionary) -> String:
	for id in accepted(e):
		if Game.count(str(id)) > 0:
			return str(id)
	return str(e.get("item", ""))


func what(e: Dictionary) -> String:
	var n := int(e.get("n", 1))
	var item_name: String = Hud.Slot.item_name(held_item(e))
	return ("a " + item_name.to_lower()) if n == 1 else "%d %s" % [n, item_name.to_lower()]


## Takes the errand's n from her bag (the kinds in order). False, taking nothing, if she's short.
func take_for(e: Dictionary) -> bool:
	var need := int(e.get("n", 1))
	if have_n(e) < need:
		return false
	for id in accepted(e):
		var k := mini(Game.count(str(id)), need)
		if k > 0 and Game.take_item(str(id), k):
			need -= k
		if need <= 0:
			break
	return true


## Her rows, after the keeper's own (hamlets.actions()).
func rows(_k) -> Array:
	if WinterSpirit.cursed(): # she only takes payment for a new cauldron (winter_spirit.gd witch_rows)
		return []
	var e := current()
	if not e.is_empty():
		var n := int(e.get("n", 1))
		var have := have_n(e)
		return [{"id": "witch_give", "label": "Give her %s  (you have %d)" % [what(e), have], "enabled": have >= n}]
	var why := why_not()
	if why == "":
		return [{"id": "witch_ask", "label": "Ask if she needs anything", "enabled": true}]
	if active():
		return [{"id": "noop", "label": "Her potion is working: %.1f days left" % days_left(), "enabled": false}]
	return []


## A row of hers was picked. Returns the line she says, or "".
func action(k, id: String) -> String:
	match id:
		"witch_ask":
			var why := why_not()
			if why != "":
				return why
			var s := st()
			var e := errands()
			if e.is_empty():
				return ""
			var i := int(s.get("next", 0)) % e.size()
			s["errand"] = i
			s["next"] = (i + 1) % e.size()
			s["asked_day"] = Game.day
			_save(s)
			main.hud.click("journal")
			return str(e[i].get("ask", ""))
		"witch_give":
			var e := current()
			if e.is_empty():
				return ""
			if not take_for(e):
				return _line("waiting").format({"what": what(e), "where": str(e.get("where", "town"))})
			Game.add_item(POTION)
			var s := st()
			s["errand"] = -1
			s["given_at"] = now_h()
			s["potions"] = int(s.get("potions", 0)) + 1
			_save(s)
			main.hud.click("journal")
			main.hud.show_toast("Thistle's potion is in your bag. Click it in your hand to drink it: every need stays full for %d days." % int(data.get("potion_days", 7)))
			return str(e.get("thanks", ""))
	return ""


## The talk line while an errand is open (hamlets.action "talk").
func talk_extra() -> String:
	var e := current()
	if WinterSpirit.cursed():
		return ""
	if e.is_empty():
		return ""
	return "  " + _line("waiting").format({"what": what(e), "where": str(e.get("where", "town"))})


## Drinks the potion in her hand (main.eat_item). Returns whether she drank it.
func drink() -> bool:
	if not Game.has_item(POTION):
		return false
	if active():
		main.hud.show_toast("Thistle's brew is still working (%.1f days left). Save this one for later." % days_left())
		return false
	Game.take_item(POTION)
	Game.flags["potion_until"] = now_h() + float(data.get("potion_days", 7)) * 24.0
	_fill()
	main.hud.click("ui_open")
	main.hud.show_toast("You drink Thistle's potion. It tastes of nettles and moonlight. Every need stays full for %d days." % int(data.get("potion_days", 7)))
	return true


static func _fill() -> void:
	for need in Game.NEEDS:
		Game.set(need, 100.0)


func _process(_delta: float) -> void:
	var on := active()
	if on:
		_fill()
	elif _was_on and main and main.hud:
		main.hud.show_toast("Thistle's potion has worn off.")
	_was_on = on


## For the Objectives list: {text, target} while an errand is open, else {}.
func objective() -> Dictionary:
	var e := current()
	if e.is_empty() or WinterSpirit.cursed():
		return {}
	var short := have_n(e) < int(e.get("n", 1))
	var t: Variant = null
	if short and main:
		t = main._villager(str(e.get("from", "")))
	if t == null and main and main.hamlets:
		for h in main.hamlets.hamlets:
			if h.get("keeper") != null and is_instance_valid(h["keeper"]) and h["cfg"].get("keeper", {}).get("witch", false) == true:
				t = h["keeper"]
	var text := ("Bring Thistle %s from %s" % [what(e), str(e.get("where", "town"))]) if short else ("Take %s to Thistle in Hexwood Hollow" % what(e))
	return {"id": "witch:" + str(e.get("id", "")), "text": text, "target": t}


## Dresses her model: the purple gems on her robe and hat glow (assets/textures/characters/witch_emissive.png).
static func dress(body: Node) -> void:
	var tex_path := "res://assets/textures/characters/witch_emissive.png"
	if body == null or not ResourceLoader.exists(tex_path):
		return
	var tex: Texture2D = load(tex_path)
	for mi in body.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for si in m3.mesh.get_surface_count():
			var mat := m3.get_active_material(si) as StandardMaterial3D
			if mat == null or mat.albedo_texture == null or mat.albedo_texture.get_width() < 1024:
				continue # her body's material only, not the eyes or lids
			var m2 := mat.duplicate() as StandardMaterial3D
			m2.emission_enabled = true
			m2.emission = Color(0, 0, 0) # the operator adds the colour to the map: black, so only the gems glow
			m2.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
			m2.emission_texture = tex
			m2.emission_energy_multiplier = 1.6
			m3.set_surface_override_material(si, m2)
