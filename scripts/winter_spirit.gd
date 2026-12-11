extends Node
## The Spirit of Winter's questline (2026-12-01, data/winter_spirit.json). He is Rimefall's keeper
## (hamlets.gd, "spirit": true in data/hamlets.json), in Alex's Hyper3D model, seated on his throne
## (assets/props/winter_throne.glb, art/world_assets/winter_throne). Alex: "He makes the winter storms
## happen in the city."
##
## - The first snowstorm of Act 2 (Game.flags["weather"] == "snow") sets winter_storm_seen, and the
##   town asks Nora to go and talk him round (data/scenes/winter.scene: Wren, Rosa or Giorgio wear the
##   gold star; whichever she talks to first sets winter_asked).
## - He'll ease his storms for Thistle's cauldron. She takes it from Hexwood Hollow (a click on it),
##   carries it to Rimefall and hands it over: Game.flags["winter_eased"] lowers the snow's chance
##   (data/weather.json "eased_chance", weather.gd spells()), and the cauldron stands by his throne.
## - Then Thistle curses her: `cut` of every sweater payment goes back (EmpireGoals.cut_took, which
##   every sale path passes through) until she has paid `price` for a new cauldron from Thistle's menu,
##   in instalments if she likes. While she's cursing Thistle sets no errands (witch.gd).
## - State: Game.flags["winter_quest"] ({"stage": "asked" | "steal" | "carrying" | "done", and the day
##   of each}), Game.flags["winter_eased"], Game.flags["witch_curse"] ({"owed", "paid", "day"}).
##   Saves bring numbers back as floats: read them with int().
## - `on` (the storm that starts it) is off in the autotest but for --only=spirit; the curse's cut is
##   always on, since it only acts on a save with a curse.

const Data = preload("res://scripts/data.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")

static var on := true

var main
var hamlets # hamlets.gd
var data := {}
var _t := 0.0
var _hex_cauldron: Node3D # Thistle's, in Hexwood Hollow
var _box: StaticBody3D # its click box
var _by_throne: Node3D # the one by his throne, once he has it


func _ready() -> void:
	name = "WinterSpirit"
	data = Data.load_json("winter_spirit")
	EmpireGoals.cut_took = _cut


func line(key: String) -> String:
	return str(data.get("lines", {}).get(key, ""))


static func st() -> Dictionary:
	var s = Game.flags.get("winter_quest", {})
	return s if s is Dictionary else {}


static func stage() -> String:
	return str(st().get("stage", ""))


func _set_stage(s: String) -> void:
	var q := st().duplicate()
	q["stage"] = s
	q[s + "_day"] = Game.day
	Game.flags["winter_quest"] = q


static func curse() -> Dictionary:
	var c = Game.flags.get("witch_curse", {})
	return c if c is Dictionary else {}


## While Thistle's curse is on her.
static func cursed() -> bool:
	var c := curse()
	return not c.is_empty() and int(c.get("paid", 0)) < int(c.get("owed", 0))


static func owing() -> int:
	var c := curse()
	return maxi(0, int(c.get("owed", 0)) - int(c.get("paid", 0)))


func cut_share() -> float:
	return float(data.get("curse", {}).get("cut", 0.2))


## EmpireGoals.cut_took: a sweater payment came in; while she's cursed a fifth of it goes back.
## Returns the coins taken.
func _cut(_channel: String, coins: int) -> int:
	if not cursed() or coins <= 0:
		return 0
	var cut := mini(coins, int(round(coins * cut_share())))
	Game.coins -= cut
	var c := curse().duplicate()
	c["taken"] = int(c.get("taken", 0)) + cut
	Game.flags["witch_curse"] = c
	if main and main.hud and cut > 0:
		main.hud.show_toast(line("cut_toast") % cut)
	return cut


# --- the world: Thistle's cauldron, and his once he has it ---------------------------------------------

## After hamlets.build(): finds Thistle's cauldron and puts a click box on it.
func setup() -> void:
	for h in hamlets.hamlets:
		if not h["cfg"].get("keeper", {}).get("witch", false):
			continue
		for p in h.get("props", []):
			if str(p[0]) == "cauldron":
				_hex_cauldron = p[1]
	if _hex_cauldron == null:
		return
	var spot := CauldronSpot.new()
	spot.name = "CauldronSpot"
	spot.spirit = self
	_hex_cauldron.add_child(spot)
	_box = StaticBody3D.new()
	_box.collision_layer = 2
	_box.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.3, 1.1, 1.3)
	cs.shape = bs
	cs.position.y = 0.55
	_box.add_child(cs)
	_box.set_meta("target", spot)
	spot.add_child(_box)
	refresh()


## Shows each cauldron where it is now: Thistle's is gone from the day it's taken until she has a new
## one (the curse paid off); his stands by the throne once he has it.
func refresh() -> void:
	var s := stage()
	var gone := s == "carrying" or (s == "done" and cursed())
	if _hex_cauldron != null and is_instance_valid(_hex_cauldron):
		for c in _hex_cauldron.get_children():
			if c is Node3D and c.name != "CauldronSpot":
				(c as Node3D).visible = not gone
			if c is AudioStreamPlayer3D:
				(c as AudioStreamPlayer3D).stream_paused = gone
		if _box:
			_box.collision_layer = 2 if s == "steal" else 0
	if s == "done" and _by_throne == null:
		var rime: Node3D = hamlets.node_of(spirit_hamlet())
		if rime != null:
			_by_throne = Node3D.new()
			_by_throne.name = "StolenCauldron"
			var at: Array = data.get("cauldron_by_throne", [1.6, 0.4])
			var th := throne()
			var base: Transform3D = th.transform if th != null else Transform3D.IDENTITY
			_by_throne.position = base * Vector3(float(at[0]), 0.0, float(at[1]))
			rime.add_child(_by_throne)
			hamlets._prop(_by_throne, "cauldron", hamlets.cfg_of("hexwood"))
	elif s != "done" and _by_throne != null:
		_by_throne.queue_free()
		_by_throne = null


func spirit_hamlet() -> String:
	for h in hamlets.hamlets:
		if h["cfg"].get("keeper", {}).get("spirit", false):
			return str(h["cfg"]["id"])
	return "rimefall"


func throne() -> Node3D:
	for h in hamlets.hamlets:
		if str(h["cfg"]["id"]) == spirit_hamlet():
			for p in h.get("props", []):
				if str(p[0]) == "throne":
					return p[1]
	return null


func keeper():
	for k in hamlets.keepers:
		if is_instance_valid(k) and k.hamlet_id == spirit_hamlet():
			return k
	return null


func witch_keeper():
	for k in hamlets.keepers:
		if is_instance_valid(k) and hamlets.is_witch(k):
			return k
	return null


# --- the storm that starts it ---------------------------------------------------------------------

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or main == null:
		return
	_t = 1.0
	if on and Game.act >= int(data.get("from_act", 2)) and not Game.flags.has("winter_storm_seen") and not _waits_for_first_snow() \
			and str(Game.flag("weather", "clear")) == "snow" and not main.title_on:
		storm_seen()
	if Game.flag("winter_asked") == true and stage() == "":
		_set_stage("asked") # the town has asked her (winter.scene)
	refresh()


## The town revival (first_snow.gd) plays Act 2's first snow as a cutscene and sets winter_storm_seen itself
## when everyone is out of the café: until then the first storm waits.
func _waits_for_first_snow() -> bool:
	return main != null and bool(main.module_on.get("first_snow", false)) and Game.act == 2 and Game.flag("first_snow_done") != true


## The first storm of the act: the town will ask her to talk to him (winter.scene).
func storm_seen() -> void:
	Game.flags["winter_storm_seen"] = Game.day
	if main and main.hud:
		main.hud.show_toast(line("storm_toast"))


# --- his menu and Thistle's ---------------------------------------------------------------------------

## His rows, after the keeper's own (hamlets.actions()).
func rows(_k) -> Array:
	match stage():
		"asked":
			return [{"id": "spirit_ask", "label": line("ask_row"), "enabled": true}]
		"carrying":
			return [{"id": "spirit_give", "label": line("give_row"), "enabled": true}]
	return []


## A row of his was picked. Returns what he says, or "".
func action(_k, id: String) -> String:
	match id:
		"spirit_ask":
			if stage() != "asked":
				return ""
			_set_stage("steal")
			main.hud.click("journal")
			refresh()
			return line("ask")
		"spirit_give":
			if stage() != "carrying":
				return ""
			give()
			return line("give")
	return ""


## The cauldron handed over: his storms ease and Thistle's curse starts.
func give() -> void:
	_set_stage("done")
	Game.flags["winter_eased"] = true
	var price := int(data.get("curse", {}).get("price", 5000))
	Game.flags["witch_curse"] = {"owed": price, "paid": 0, "day": Game.day, "taken": 0}
	main.hud.click("journal")
	main.hud.show_toast(line("curse_toast"))
	refresh()


## His talk line, for the stage she's at ("" leaves the keeper's own).
func talk_line() -> String:
	match stage():
		"steal":
			return line("steal_wait")
		"done":
			var a: Array = data.get("lines", {}).get("after", [])
			return str(a[Game.day % maxi(1, a.size())]) if not a.is_empty() else ""
	return ""


## Thistle's rows while she's cursing: pay toward a new cauldron (her own errands wait, witch.gd).
func witch_rows(_k) -> Array:
	if not cursed():
		return []
	var out := []
	var left := owing()
	for n in data.get("curse", {}).get("instalments", [250, 1000]):
		var amt := int(n)
		if amt < left:
			out.append({"id": "curse_pay_%d" % amt, "label": "Pay %dc toward a new cauldron  (%dc owed)" % [amt, left], "enabled": Game.coins >= amt})
	out.append({"id": "curse_pay_all", "label": "Pay the rest for a new cauldron  (%dc)" % left, "enabled": Game.coins >= left})
	return out


## Pays Thistle (a row of witch_rows). Returns what she says.
func witch_action(_k, id: String) -> String:
	if not cursed() or not id.begins_with("curse_pay_"):
		return ""
	var amt := owing() if id == "curse_pay_all" else mini(int(id.trim_prefix("curse_pay_")), owing())
	if Game.coins < amt or amt <= 0:
		return ""
	Game.coins -= amt
	var c := curse().duplicate()
	c["paid"] = int(c.get("paid", 0)) + amt
	Game.flags["witch_curse"] = c
	main.hud.click("journal")
	if not cursed():
		main.hud.show_toast(line("lifted_toast"))
		refresh()
		return line("witch_lifted")
	return line("witch_paid") % [amt, owing()]


## Thistle's talk line while she's cursing.
func witch_talk() -> String:
	return line("witch_talk") if cursed() else ""


## Takes the cauldron from Hexwood Hollow (a click on it).
func take() -> void:
	if stage() != "steal":
		return
	_set_stage("carrying")
	main.hud.click("journal")
	main.hud.show_toast(line("take_toast"))
	refresh()


# --- the Objectives list ----------------------------------------------------------------------------

## Side quests: [{id, text, target}].
func objectives() -> Array:
	var out := []
	match stage():
		"asked":
			out.append({"id": "spirit:ask", "text": "Find the Spirit of Winter in Rimefall and ask him to ease the storms", "target": _toward(spirit_hamlet(), keeper())})
		"steal":
			out.append({"id": "spirit:steal", "text": "Take Thistle's cauldron from Hexwood Hollow", "target": _toward("hexwood", _hex_cauldron)})
		"carrying":
			out.append({"id": "spirit:give", "text": "Take Thistle's cauldron to the Spirit of Winter in Rimefall", "target": _toward(spirit_hamlet(), keeper())})
	if cursed():
		out.append({"id": "spirit:curse", "text": "Pay Thistle for a new cauldron to lift her curse (%dc of %dc)" % [int(curse().get("paid", 0)), int(curse().get("owed", 0))], "target": _toward("hexwood", witch_keeper())})
	return out


## The thing to point at, or, while its hamlet is still hidden, a spot short of it (hidden hamlets are
## never pointed at, objectives.gd): the town told her roughly where.
func _toward(hid: String, thing) -> Variant:
	if hamlets.is_found(hid) and thing != null and is_instance_valid(thing):
		return thing
	var n: Node3D = hamlets.node_of(hid)
	if n == null:
		return null
	var from: Vector3 = main.player.position if main.player else Vector3.ZERO
	var d := Vector3(from.x - n.global_position.x, 0, from.z - n.global_position.z)
	return n.global_position + (d.normalized() * minf(30.0, d.length()) if d.length() > 0.1 else Vector3.ZERO)


## The click box on Thistle's cauldron.
class CauldronSpot extends Node3D:
	var spirit # winter_spirit.gd

	func display_name() -> String:
		return spirit.line("cauldron_name") if spirit else "Cauldron"

	func ke_actions() -> Array:
		if spirit == null or spirit.stage() != "steal":
			return []
		return [{"id": "spirit_take", "label": spirit.line("take_row"), "enabled": true}]

	func ke_action(id: String) -> void:
		if id == "spirit_take" and spirit:
			spirit.take()

	func stand_point() -> Vector3:
		var p := to_global(Vector3(0, 0, 1.3))
		return Vector3(p.x, 0.0, p.z)
