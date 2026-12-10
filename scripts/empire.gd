extends Node
## The knitting empire's own systems (Alex, 2026-11-15, docs/DIRECTION.md): the things her money
## buys to make better knits and go further, and the locals' requests that send her out for rare
## animals.
##
## Needles (data/economy.json "gear", sold by Rosa): each better pair sets the least a sweater she
## knits can be (`floor`, 1 Common .. 5 Legendary on the knitting game's scale). Her pair is
## Game.flags["needles"]; she starts with Gran's bamboo ones.
##
## The lantern (sold by Steve): once she has one she carries it in her left hand whenever it's dark
## out, and it lights her way.
##
## Requests (data/requests.json): one local at a time wants a sweater knitted from a wild animal's
## fibre. Asked, they say what they want and a goal sends her to find the animal; the sweater she
## then knits with that fibre is put by for them, and handing it over pays far more than Rosa
## would. The state is Game.flags["request"] ({"i", "who", "fibre", "pay", "made", "design"}),
## "requests_done" (how many she has filled) and "request_day" (the day the next one may come).

const Data = preload("res://scripts/data.gd")
const KnitGame = preload("res://scripts/knit_game.gd")
const Sweaters = preload("res://scripts/sweaters.gd")
const Hud = preload("res://scripts/hud.gd")
const Catalog = preload("res://scripts/catalog.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Explore = preload("res://scripts/explore.gd")
const QuestNeedles = preload("res://scripts/quests.gd") # the story needles and the bone needles (2026-12-08)
const SweaterSale = preload("res://scripts/sweater_sale.gd")
const Stars = preload("res://scripts/stars.gd")
const Tiers = preload("res://scripts/tiers.gd")
const Buyback = preload("res://scripts/buyback.gd")
const LANTERN_MODEL := "res://assets/props/lantern.glb" # art/world_assets/lantern/build.py; its origin is the ring's top
const GLOBE_DROP := 0.175 # metres from the ring's top down to the flame
const LIGHT_OUT := 0.14 # how far out from her side the light sits, so it doesn't burn a patch on her sweater

var main: Node # main.gd
var _gear := {}
var _req := {}
var _lamp: OmniLight3D
var _lantern: Node3D # the lantern model, hung from her left fist after dark
var _swing := Vector3.ZERO # where her hand was a moment ago: the lantern lags behind it
var _swinging := false # _swing has been set since the lantern came out
var _hand_sk: Skeleton3D # the skeleton whose skeleton_updated hangs the lantern (her body is rebuilt on the act skip)


func _ready() -> void:
	name = "Empire"
	_gear = Data.load_json("economy").get("gear", {})
	_req = Data.load_json("requests")


# --- needles -----------------------------------------------------------------------------------

func needle_defs() -> Array:
	return _gear.get("needles", [])


func needle_def(id: String) -> Dictionary:
	for d in needle_defs():
		if str(d.get("id", "")) == id:
			return d
	return {}


## Her pair's place in the list (-1: Gran's bamboo ones).
func needle_rank() -> int:
	var mine := str(Game.flag("needles", ""))
	var defs := needle_defs()
	for i in defs.size():
		if str(defs[i].get("id", "")) == mine:
			return i
	return -1


func needle_name() -> String:
	var r := needle_rank()
	var bought := clampi(int(needle_defs()[r].get("floor", 1)), 1, 5) if r >= 0 else 1
	if QuestNeedles.story_floor() > maxi(bought, Explore.found_floor()): # a story pair or the bone needles (quests.gd)
		return QuestNeedles.story_name()
	if Explore.found_floor() > bought:
		return Explore.found_name()
	return str(needle_defs()[r].get("name", "")) if r >= 0 else str(_gear.get("first_needles", "Gran's bamboo needles"))


## Her needles' step (1 Gran's .. 5 the golden ones): each step above Gran's makes the knitting game
## a level easier (knit_craft.gd level(), data/knit.json "difficulty"; Alex, 2026-12-03). It no longer
## sets any grade: the "floor" in the data is this step.
func needle_floor() -> int:
	var r := needle_rank()
	var bought := clampi(int(needle_defs()[r].get("floor", 1)), 1, 5) if r >= 0 else 1
	# or a pair she found out in the world (explore.gd), or one of the story's or the bone needles (quests.gd, 6 to 8)
	return clampi(maxi(maxi(bought, Explore.found_floor()), QuestNeedles.story_floor()), 1, 8)


## Rosa's rows: every pair in order (Alex, 2026-12-05: at least four at rising prices). What she
## has is greyed "you have them", the next pair up is the one to buy ("buy_needles"), and the ones
## after it wait greyed until the one before is hers.
func needle_rows() -> Array:
	var defs := needle_defs()
	var rank := needle_rank()
	var rows: Array = []
	for i in defs.size():
		var d: Dictionary = defs[i]
		var nm := str(d.get("name", "needles"))
		var price := int(d.get("price", 0))
		if i <= rank:
			rows.append(main._act("noop", "%s  (you have them)" % nm, false))
		elif i == rank + 1:
			rows.append(main._act("buy_needles", "%s  (%dc · game %s)" % [nm, price, KnitCraft.ease_text(int(d.get("floor", 1)))], Game.coins >= price))
		else:
			rows.append(main._act("noop", "%s  (after the %s)" % [nm, str(defs[i - 1].get("name", "last pair")).to_lower()], false))
	if rank + 1 >= defs.size():
		rows.append(main._act("noop", "%s  (the best there are)" % needle_name(), false))
	return rows


func buy_needles(v) -> bool:
	var defs := needle_defs()
	var next := needle_rank() + 1
	if next >= defs.size():
		return false
	var d: Dictionary = defs[next]
	if not Game.spend(int(d.get("price", 0))):
		return false
	Game.set_flag("needles", str(d["id"]))
	main._say(v, str(d.get("line", "Good needles make good knitting, love.")))
	main.hud.show_toast("New needles: %s. The knitting game is %s now." % [str(d["name"]), KnitCraft.ease_text(needle_floor())])
	return true


# --- the lantern -------------------------------------------------------------------------------

func lantern_price() -> int:
	return int(_gear.get("lantern", 45))


func has_lantern() -> bool:
	return Game.has_item("lantern")


func lantern_rows() -> Array:
	if has_lantern():
		return [main._act("noop", "Lantern  (you have one)", false)]
	return [main._act("buy_lantern", "Buy a lantern  (%dc · lights your way at night)" % lantern_price(), Game.coins >= lantern_price())]


func buy_lantern(v) -> bool:
	if has_lantern() or not Game.spend(lantern_price()):
		return false
	Game.add_item("lantern", 1)
	main._say(v, "Storm lantern. Burns all night. Don't leave it in the barn.")
	main.hud.show_toast("New: a lantern. It lights itself whenever it's dark out.")
	return true


## How brightly it burns now (0 = out): only when it's dark, and only if she has one.
func lantern_level() -> float:
	if not has_lantern() or main.sleeping or main.title_on:
		return 0.0
	return 1.0 - smoothstep(0.25, 0.6, Game.daylight())


func lantern_lit() -> bool:
	return _lamp != null and _lamp.visible


## True while the lantern hangs from her left hand (for the autotest).
func lantern_in_hand() -> bool:
	return _lantern != null and _lantern.visible


## Every frame from main._process: after dark the lantern hangs from her left fist, upright
## whatever her arm does, swinging a little as she walks, and its warm light goes with it. Put
## away by day, in a story scene, and while she sits or lies down.
func update(delta: float) -> void:
	var level := lantern_level()
	var pl = main.player
	var out: bool = level > 0.01 and int(main.mode) == 0 and not main.story.is_playing() and not pl.is_sitting() and not pl.is_lying()
	if pl.body:
		pl.body.hold_left = out
	if not out:
		if _lamp:
			_lamp.visible = false
		if _lantern:
			_lantern.visible = false
		_swinging = false
		return
	if _lamp == null:
		_lamp = OmniLight3D.new()
		_lamp.name = "LanternLight"
		_lamp.light_color = Color(1.0, 0.78, 0.48)
		_lamp.omni_range = 16.0
		_lamp.omni_attenuation = 0.9
		_lamp.shadow_enabled = false
		main.add_child(_lamp)
	if _lantern == null and ResourceLoader.exists(LANTERN_MODEL):
		_lantern = Node3D.new()
		_lantern.name = "Lantern"
		main.add_child(_lantern)
		Catalog.model(LANTERN_MODEL, _lantern)
	_lamp.visible = true
	_lamp.light_energy = 3.2 * level
	var sk: Skeleton3D = pl.body.skeleton if pl.body else null
	if sk == null or sk.find_bone("LeftHand") < 0 or _lantern == null:
		_lamp.position = pl.position + Vector3(0.0, 1.1, 0.0)
		return
	# hung from her hand once the skeleton has posed this frame: from here (main._process, before she
	# has moved and before the loop has stepped) the lantern hung where her hand was a frame ago, 7 cm
	# behind her fist at a walk and floating beside it in first person (Alex, 2026-12-01)
	if _hand_sk != sk:
		if is_instance_valid(_hand_sk) and _hand_sk.skeleton_updated.is_connected(_follow_hand):
			_hand_sk.skeleton_updated.disconnect(_follow_hand)
		_hand_sk = sk
		sk.skeleton_updated.connect(_follow_hand)
		_follow_hand()
	_lantern.visible = true


## Called by her skeleton each time it has been posed (after the loop and the finger turns): the
## lantern's ring sits in her left fist, upright whatever her arm does, lagging a little for a swing.
func _follow_hand() -> void:
	if _lantern == null or not is_instance_valid(_hand_sk):
		return
	var pl = main.player
	var sk := _hand_sk
	if pl.body == null or pl.body.skeleton != sk or not pl.body.hold_left:
		return
	var bone := sk.find_bone("LeftHand")
	# her left fist (body.fist_c_l: the old Nora's main.FIST_C mirrored, or her model's own)
	var fist: Vector3 = sk.get_bone_global_rest(bone).affine_inverse() * (pl.body.fist_c_l as Vector3)
	var hand: Vector3 = sk.global_transform * (sk.get_bone_global_pose(bone) * fist)
	var dt := maxf(main.get_process_delta_time(), 0.001)
	# it hangs straight down from the ring and lags a little behind her hand: a gentle swing
	_swing = _swing.lerp(hand, 1.0 - exp(-dt * 14.0)) if _swinging else hand
	_swinging = true
	var lag := _swing - hand
	_lantern.global_position = hand
	_lantern.global_rotation = Vector3(clampf(lag.z * 2.5, -0.35, 0.35), pl.rotation.y, clampf(-lag.x * 2.5, -0.35, 0.35))
	# the light sits at the flame, nudged out away from her side: right beside the sweater it
	# burned a white patch on the knit (60_lantern_hand.png, 2026-11-15)
	var out_dir := Vector3(hand.x - pl.position.x, 0.0, hand.z - pl.position.z)
	_lamp.position = hand + Vector3(0.0, -GLOBE_DROP, 0.0) + (out_dir.normalized() * LIGHT_OUT if out_dir.length() > 0.01 else Vector3.ZERO)


# --- requests ----------------------------------------------------------------------------------

func request_defs() -> Array:
	return _req.get("requests", [])


## The request she has taken ({} if none).
func request() -> Dictionary:
	var r: Variant = Game.flag("request", {})
	return r if r is Dictionary else {}


func requests_done() -> int:
	return int(Game.flag("requests_done", 0))


## The ids of the requests she has filled. A save from before they had ids (and before they waited
## on hearts) kept only a count: the first that many fibre requests, in the list's order.
func filled() -> Array:
	var f: Variant = Game.flag("requests_filled", null)
	if f is Array:
		return f
	var out := []
	for d in request_defs():
		if out.size() >= requests_done():
			break
		if d.has("fibre"):
			out.append(str(d.get("id", "")))
	return out


## The plainest sweater in her bag with at least `stars` stars (its index in Game.sweaters), or -1.
func sweater_for(stars: int) -> int:
	var best := -1
	for i in Game.sweaters.size():
		if int(Game.sweaters[i]) >= stars and (best < 0 or Game.plainness(i) < Game.plainness(best)):
			best = i
	return best


## The stars of the sweater she'd hand over (0: none yet): the one put by for a fibre request, or
## the plainest in her bag that will do for a stars one.
func _made(r: Dictionary) -> int:
	if not r.has("fibre"):
		var i := sweater_for(int(r.get("stars", 1)))
		return int(Game.sweaters[i]) if i >= 0 else 0
	return int(r.get("made", 0))


## True once the story lets locals ask: Act 1 is behind her (or the farm never had it).
func open() -> bool:
	return Game.flag("act1_done") == true or Game.flag("story_farm") != true


## The request waiting to be asked for ({} if none is due): the first in the list not yet filled
## whose villager likes her enough (its "hearts"), once the last one is filled and a day or two
## has passed (Alex, 2026-11-15: a good relationship brings requests, and a request pays a bonus).
##
## From Act 3 (data/requests.json "repeat_from_act"), when no new request can be asked for now, a local
## asks again for one she has filled, the one asked again least first (review 2026-12-09: there were
## 13 requests and none repeated, so a player who filled ten early could never finish Act 3's "three").
func due() -> Dictionary:
	if not open() or not request().is_empty() or Game.day < int(Game.flag("request_day", 0)):
		return {}
	var done := filled()
	var again: Dictionary = {}
	var again_n := 1 << 30
	var reps: Dictionary = Game.flag("request_repeats", {}) if Game.flag("request_repeats", {}) is Dictionary else {}
	var repeats_on: bool = Game.act >= int(_req.get("repeat_from_act", 3))
	for d in request_defs():
		var id := str(d.get("id", ""))
		if Game.hearts(str(d["who"])) < int(d.get("hearts", 0)):
			continue
		if SweaterSale.fibre_on and d.has("fibre") and not SweaterSale.fibre_open(str(d["fibre"])):
			continue # a fibre she can't get yet (sweater_sale.gd open_tiers()): it waits
		if not done.has(id):
			return d
		if repeats_on and int(reps.get(id, 0)) < again_n:
			again_n = int(reps.get(id, 0))
			again = d
	return again


## Whether `vid` has something to say about a request: they want to ask, or she has their sweater.
func wants(vid: String) -> bool:
	var r := request()
	if not r.is_empty():
		return str(r.get("who", "")) == vid and _made(r) > 0
	return str(due().get("who", "")) == vid


func _fibre_name(id: String) -> String:
	return str(main.wildlife.item_name(id))


func _animal_of(fibre: String) -> String:
	var species: Dictionary = main.wildlife.data.get("animals", {})
	for id in species:
		if str(species[id].get("fibre", "")) == fibre:
			return str(species[id].get("name", id)).to_lower()
	return "animal"


## The villager's menu rows: ask what they want, or hand over their sweater.
func rows_for(v) -> Array:
	var r := request()
	var rows := []
	if r.is_empty():
		var d := due()
		if str(d.get("who", "")) == v.vid:
			rows.append(_row("request_ask", "Ask what %s wanted" % v.title)) # the red pin over them is this request
			rows[-1]["hint"] = "A request: the red pin is for this"
	elif str(r.get("who", "")) == v.vid:
		if _made(r) > 0:
			rows.append(_row("request_give", "Give %s the sweater  (+%dc)" % [v.title, payout()]))
		elif not r.has("fibre"):
			rows.append(_row("noop", "A %s sweater or better  (+%dc)" % [Stars.text(int(r.get("stars", 1))), int(r["pay"])], false))
		else:
			rows.append(_row("noop", "A sweater of %s  (find a %s, shear it, knit with its fibre)" % [_fibre_name(str(r["fibre"])).to_lower(), _animal_of(str(r["fibre"]))], false))
	return rows


func _row(id: String, label: String, enabled := true) -> Dictionary:
	return {"id": id, "label": label, "enabled": enabled, "group": "Request"}


## They say what they want, and it becomes her goal.
func ask(v) -> void:
	var d := due()
	if str(d.get("who", "")) != v.vid:
		return
	var r := {"id": str(d.get("id", "")), "who": v.vid, "pay": int(d.get("pay", 200)), "made": 0, "design": ""}
	r["stars"] = clampi(int(d.get("stars", 1)), 1, 5)
	if d.has("fibre"):
		r["fibre"] = str(d["fibre"])
	Game.set_flag("request", r)
	main._say(v, str(d.get("ask", "Could you knit me something special?")))
	_show_goal()
	main.hud.show_toast("New request: %s for %s.  (%dc)" % [_what(r), v.title, int(d.get("pay", 200))])


## What a request asks for, in words: "a fox fluff sweater", "a ★★★ sweater or better".
func _what(r: Dictionary) -> String:
	if not r.has("fibre"):
		return "a %s sweater or better" % Stars.text(int(r.get("stars", 1)))
	return "a %s sweater" % _fibre_name(str(r["fibre"])).to_lower()


## What handing it over pays: the price agreed, and a tenth more for each star above the least
## asked for.
func payout() -> int:
	var r := request()
	if r.is_empty():
		return 0
	var least := int(r.get("stars", 1))
	var extra := maxi(0, _made(r) - least)
	return int(round(int(r["pay"]) * (1.0 + 0.1 * extra)))


## Called when a sweater is knitted with `fibre`: if that's the one asked for, it is taken out of
## her bag and put by for them. True if it was.
func knitted(fibre: String, rarity: int) -> bool:
	var r := request()
	if r.is_empty() or not r.has("fibre") or str(r.get("fibre", "")) != fibre or int(r.get("made", 0)) > 0 or Game.sweaters.is_empty() or rarity < int(r.get("stars", 1)):
		return false
	var sw: Dictionary = Game.remove_sweater(Game.sweaters.size() - 1)
	r = r.duplicate()
	r["made"] = clampi(rarity, 1, 5)
	r["design"] = str(sw.get("design", ""))
	Game.set_flag("request", r)
	_show_goal()
	return true


## She hands it over: the coins, their thanks, and they put it on.
func give(v) -> bool:
	var r := request()
	if r.is_empty() or str(r.get("who", "")) != v.vid or _made(r) <= 0:
		return false
	var coins := payout()
	var design := str(r.get("design", ""))
	var held := {"design": design, "stars": _made(r), "tier": Tiers.of_fibre(str(r.get("fibre", ""))), "fibre": str(r.get("fibre", ""))} # for buying it back (buyback.gd)
	if not r.has("fibre"): # the plainest sweater in her bag that will do
		held = Game.remove_sweater(sweater_for(int(r.get("stars", 1))))
		design = str(held.get("design", ""))
	Buyback.note(v.vid, held, coins)
	Game.coins += coins
	EmpireGoals.took("request", coins)
	if Sweaters.fits(v.vid) and not Sweaters.design(design).is_empty():
		var worn: Dictionary = (Game.flag("npc_sweaters", {}) as Dictionary).duplicate()
		worn[v.vid] = design
		Game.set_flag("npc_sweaters", worn)
	Game.add_friendship(v.vid, 20)
	Game.add_need("happiness", 12.0)
	var d: Dictionary = {}
	for e in request_defs():
		if str(e.get("id", "")) == str(r.get("id", "")):
			d = e
		elif not r.has("id") and str(e.get("who", "")) == str(r.get("who", "")) and str(e.get("fibre", "")) == str(r.get("fibre", "-")):
			d = e # taken before requests had ids
	var done := filled().duplicate()
	var rid := str(d.get("id", r.get("id", "")))
	if done.has(rid): # asked again (due(), from Act 3): counted apart, so the next repeat goes round
		var reps: Dictionary = (Game.flag("request_repeats", {}) as Dictionary).duplicate() if Game.flag("request_repeats", {}) is Dictionary else {}
		reps[rid] = int(reps.get(rid, 0)) + 1
		Game.set_flag("request_repeats", reps)
	else:
		done.append(rid)
	Game.set_flag("requests_filled", done)
	Game.flags.erase("request")
	Game.set_flag("requests_done", requests_done() + 1)
	Game.set_flag("request_day", Game.day + int(_req.get("every_days", 2)))
	main.set_goal("")
	main._say(v, str(d.get("thanks", "It's perfect. Thank you!")))
	main.hud.show_toast("%s paid %dc for %s." % [v.title, coins, _what(r).replace(" or better", "")])
	main.story.trigger("event", "request_done")
	return true


## The goal line for the request she has: find the animal, or take them the sweater.
func _show_goal() -> void:
	var r := request()
	if r.is_empty():
		return
	var v = main._villager(str(r["who"]))
	var who: String = v.title if v else str(r["who"]).capitalize()
	if _made(r) > 0:
		main.set_goal("Take %s %s" % [who, _what(r).replace(" or better", "")], Vector2(v.position.x, v.position.z) if v else null)
	elif not r.has("fibre"):
		main.set_goal("Knit %s %s" % [who, _what(r)])
	else:
		main.set_goal("Find a %s and knit %s a sweater with its %s" % [_animal_of(str(r["fibre"])), who, _fibre_name(str(r["fibre"])).to_lower()])
