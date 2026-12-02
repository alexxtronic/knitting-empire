extends Node
## Selling at the market stall (Alex, 2026-11-29: "until then you must either sell to people in town
## or sell at the market stall (pay small daily fee but npcs come to you with better offers, you
## stand behind stall in first person mode similar to what we did with the coffee shop job").
##
## The town's market stall (Town.built "market_stall", Rosa's in the mornings: data/villagers.json
## "stall") is Nora's to rent in the afternoon. A click on it offers "Rent the stall for today": the
## fee is paid once a day, and she stands behind the counter in first person, the view locked, as
## behind the café's counter (barista.gd). People from town come up one at a time. Each names what
## they'd give for one of her sweaters: more than their own top price face to face that day
## (SweaterSale.reserve(), which already knows the fibre they're after and pays less for another),
## by `premium`. She takes it, asks for more once (they may walk off), or says no. Left and Right
## show them another sweater. A sale goes through main.sell_sweater_to(), so they put it on, it is
## their one sweater for the day, and the ledger counts it under "stall". Esc packs up.
##
## The numbers are data/economy.json "stall" (its "_about" says what each does). State:
## Game.flags["stall"] = {"paid": the day the fee was last paid, "seen": {vid: the day they last
## came up}, "sold", "earned"}. Every line and number is a DRAFT until Alex approves it.

const Data = preload("res://scripts/data.gd")
const Town = preload("res://scripts/town.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Sweaters = preload("res://scripts/sweaters.gd")
const SweaterSale = preload("res://scripts/sweater_sale.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")

const KIND := "market_stall" # its kind in Town.built
# in the stall's own space, its front toward +z (Rosa's own spots in data/villagers.json "stall")
const STAND := Vector3(0.0, 0.0, -0.95) # behind the counter
const CUSTOMER := Vector3(0.0, 0.0, 1.05) # in front of it
const STEP_OUT := Vector3(-0.6, 0.0, 2.2) # where she stands once she packs up (the nearest open ground to it)
const EYE := 1.55
const LOOK := 0.0025 # radians a pixel of mouse, as in first_person.gd
const RARITY := ["Common", "Uncommon", "Rare", "Epic", "Legendary"]
const GOLD := Color(0.95, 0.80, 0.46)
const TEXT := Color(0.97, 0.93, 0.85)
const WAIT_SECS := 45.0 # a customer who hasn't reached the stall by then is given up on
const KEEN := ["I'm after a %s sweater, and that's just the one. %dc?", "A %s sweater! I've been looking all week. I'll give you %dc.", "That %s one's for me. %dc, here and now?"]
const OTHER := ["I was after a %s sweater, really. Still, I'd give you %dc for that one.", "Not the %s one I came for, but it's lovely. %dc?"]
const PLAIN := ["Oh, that's a lovely one. I'd give you %dc for it.", "I wasn't going to, but look at it. %dc?", "Go on then, you've tempted me. %dc?"]
const SOLD := ["Done! I'm putting it on right now.", "Lovely. Worth every coin.", "Thank you, Nora. It's beautiful."]
const MORE_YES := ["Oh, go on then. %dc, and not a coin more.", "You drive a hard bargain. %dc."]
const MORE_NO := ["No, that was my best. I'll leave it, thanks.", "Too dear for me, love. Another day."]
const BYE := ["No harm done. Another day, maybe.", "Fair enough. Good luck with the stall!"]

var main: Node
var active := false
var spot: Node3D # the click box on the stall (a StallSpot): the world editor moves it with the stall
var customer := {} # {"vid", "v", "home", "roam", "rest", "route", "tf", "state": "coming" | "waiting", "t"}
var offers: Array = [] # for the customer at the counter: [[index in Game.sweaters, rarity, design, fibre, coins]]
var pick := 0 # which of `offers` is on the counter
var raised := false # she has asked this customer for more
var next_customer_t := 3.0
var earned := 0 # this sitting
var sold := 0
var line := "" # what the customer said
var auto := true # customers come up by themselves (the check calls its own)
var force_roll := -1.0 # tests: the roll "ask for more" is judged by
var rng := RandomNumberGenerator.new()

var _was_fps := false
var _cam := {}
var _layer: CanvasLayer
var _say: Label
var _item: Label
var _offer: Label
var _status: Label
var _accept: Button
var _more: Button
var _no: Button
var _prev: Button
var _next: Button
var _t := 0.0
var look_yaw := 0.0 # radians the player has turned the view from the customer's spot (the mouse; + is to her left)
var look_pitch := 0.0 # and up (+) or down


## The click box on the stall: it lists the stall's row and walks her to its front.
class StallSpot extends Node3D:
	var stall: Node # market_stall.gd

	func display_name() -> String:
		return "Market stall"

	func ke_actions() -> Array: # a copy the world editor made of the stall carries the box without its stall
		return stall.rows() if stall != null else []

	func ke_action(id: String) -> void:
		if id == "stall_open" and stall != null:
			stall.open()

	func stand_point() -> Vector3:
		if stall == null:
			var p := to_global(STEP_OUT)
			return Vector3(p.x, 0.0, p.z)
		return stall.open_ground(STEP_OUT)


# --- the rules -----------------------------------------------------------------------------------

static func cfg(key: String, default: Variant) -> Variant:
	return (Data.economy().get("stall", {}) as Dictionary).get(key, default)


static func fee() -> int:
	return int(cfg("fee", 12))


static func hours() -> Array:
	return cfg("hours", [12, 18])


static func state() -> Dictionary:
	var s: Variant = Game.flags.get("stall", null)
	if not s is Dictionary:
		s = {"paid": -1, "seen": {}, "sold": 0, "earned": 0}
		Game.flags["stall"] = s
	var d: Dictionary = s
	if not d.get("seen") is Dictionary:
		d["seen"] = {}
	return d


static func paid_today() -> bool:
	return int(state().get("paid", -1)) == Game.day


## Whether `vid` has been up to her stall today already (bought, turned down or walked off).
static func seen_today(vid: String) -> bool:
	return int((state()["seen"] as Dictionary).get(vid, -1)) == Game.day


## The stall's node in the town, wherever the world editor has put it (null if it's gone).
func node() -> Node3D:
	for b in Town.built:
		if str(b[1]) == KIND and is_instance_valid(b[0]) and (b[0] as Node3D).visible:
			return b[0]
	return null


func _w(p: Vector3) -> Vector3:
	var n := node()
	var q: Vector3 = n.global_transform * p if n else p
	return Vector3(q.x, 0.0, q.z)


## The open ground nearest stall-space point `p` (a stall the world editor has turned blocks the box
## round it on the walking grid, wider than the stall itself).
func open_ground(p: Vector3) -> Vector3:
	var q := _w(p)
	var c: Variant = main._nearest_walkable(main._cell(q), q)
	if c == null:
		return q
	var at: Vector3 = main._cell_center(c)
	return Vector3(at.x, 0.0, at.z)


## Puts the click box on the stall (again, if the town was built afresh).
func build() -> void:
	var n := node()
	if n == null or (is_instance_valid(spot) and spot.get_parent() == n):
		return
	var s := StallSpot.new()
	s.name = "StallSpot"
	s.stall = self
	n.add_child(s)
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(3.0, 1.1, 1.3)
	cs.shape = bs
	cs.position.y = 0.55
	body.add_child(cs)
	body.set_meta("target", s)
	s.add_child(body)
	spot = s


## Whether the story has got as far as the stall: on the story farm, once Rosa's market morning has
## played (`needs`, a flag); any other game, always.
func unlocked() -> bool:
	var need := str(cfg("needs", "act1_market"))
	return need == "" or Game.flag("story_farm") != true or Game.flag(need) == true or Game.flag("act1_done") == true


## "" when she can stand behind it now, or why not.
func why_not() -> String:
	var h := hours()
	if node() == null:
		return "There's no market stall in town."
	if Game.hour < float(h[0]):
		return "Rosa has the stall until %s." % _clock(float(h[0]))
	if Game.hour >= float(h[1]):
		return "The market's shut for today. It's yours from %s to %s." % [_clock(float(h[0])), _clock(float(h[1]))]
	if Game.count("sweater") == 0:
		return "You've no sweaters to sell."
	if not paid_today() and Game.coins < fee():
		return "The pitch is %dc for the day, and you haven't got it." % fee()
	if main.fp_blocked() and not main.fps.active:
		return "Not just now."
	return ""


static func _clock(h: float) -> String:
	var hh := int(h)
	if hh == 12:
		return "noon"
	return "%d %s" % [hh if hh <= 12 else hh - 12, "in the morning" if hh < 12 else ("in the evening" if hh >= 17 else "in the afternoon")]


## The stall's menu row.
func rows() -> Array:
	if not unlocked():
		return [{"id": "noop", "label": "Rosa's market stall", "enabled": false}]
	var why := why_not()
	var label := "Back behind the stall" if paid_today() else "Rent the stall for today"
	var row := {"id": "stall_open", "label": label, "enabled": why == ""}
	if why != "":
		row["hint"] = why
	else: # the pie menu's second line
		row["hint"] = "Paid for today" if paid_today() else "%dc · buyers come to you and offer more" % fee()
	return [row]


## What `vid` would give at the stall for her i-th sweater: `premium` over their top price for it face
## to face today (SweaterSale.reserve: the fibre they want at full price, another for less), rounded
## up to the price step, and always over that top price.
func offer_for(vid: String, i: int) -> int:
	var rarity := int(Game.sweaters[i])
	var fib := SweaterSale.fibre_of(i)
	var res: int = main.sale.reserve(vid, rarity, fib)
	var step := maxi(1, int(SweaterSale.cfg("step", 5)))
	var p := int(ceil(float(res) * float(cfg("premium", 1.12)) / step)) * step
	return maxi(p, res + step)


## Whether `vid` might come up to the stall today: they'd look at a sweater at all (not days after
## buying one, not after a sore man's itch), haven't bought one today, haven't walked away from her
## haggling today, and haven't been up already.
func would_come(vid: String) -> bool:
	if vid == "rosa": # she buys at her own price, in her shop
		return false
	if seen_today(vid) or SweaterSale.bought_today(vid) or not SweaterSale.considers(vid):
		return false
	var a := SweaterSale.asked(vid)
	if not a.is_empty() and (not bool(a.get("yes", false)) or int(a.get("tries", 0)) >= int(SweaterSale.cfg("tries", 3))):
		return false
	return true


## Who could walk up now: the town's people out of doors and free, and the townsfolk about, nearest
## first, those looking for a sweater today ahead of the rest.
func pool() -> Array:
	var at := _w(CUSTOMER)
	var reach := float(cfg("reach", 70.0))
	var out: Array = []
	for v in main.villagers:
		if not is_instance_valid(v) or not v.visible or v.anim_override != "" or not would_come(str(v.vid)):
			continue
		if main.cafe_visits.visits.has(str(v.vid)) or Game.flag("home_" + str(v.vid), null) != null:
			continue
		if main.events != null and main.events.holds(str(v.vid)): # at a town party (town_events.gd)
			continue
		if Interiors.inside_of(v.position) != "" or main.suburb.asleep(str(v.vid)): # behind their own counter, or in bed
			continue
		if v.position.distance_to(at) <= reach:
			out.append(v)
	if main.townsfolk != null and main.townsfolk.built:
		for p in main.townsfolk.people:
			if is_instance_valid(p) and p.visible and str(p.state) in ["walking", "idle"] and would_come(str(p.vid)) and p.position.distance_to(at) <= reach:
				out.append(p)
	out.sort_custom(func(a, b):
		var la := SweaterSale.looking(str(a.vid))
		var lb := SweaterSale.looking(str(b.vid))
		if la != lb:
			return la
		return a.position.distance_to(at) < b.position.distance_to(at))
	return out


# --- behind the stall ----------------------------------------------------------------------------

## Behind the stall, from its row: the day's fee is paid the first time.
func open() -> bool:
	if active or not unlocked() or why_not() != "":
		if not active and unlocked() and why_not() != "":
			main.hud.show_toast(why_not())
		return false
	if main.story.is_playing() or main.sleeping:
		return false
	var p: Node3D = main.player
	p.cancel_activity()
	p.path.clear()
	p._on_arrive = Callable()
	main.hud.hide_menu()
	_was_fps = main.fps.active
	_cam = {"yaw": main.cam_yaw, "goal": main.cam_yaw_goal, "target": main.cam_target, "dist": main.cam_dist, "pos": p.position}
	if not _was_fps:
		main.fps.enter()
	if not main.fps.active:
		return false # first person can't start now (main.fp_blocked())
	if not paid_today():
		Game.coins -= fee()
		state()["paid"] = Game.day
		main.hud.show_toast("%dc for the pitch. The stall's yours until %s." % [fee(), _clock(float(hours()[1]))])
	var at := _w(STAND)
	p.position = Vector3(at.x, p.position.y, at.z)
	main.fps.locked = true
	look_yaw = deg_to_rad(float(cfg("start_turn", 22.0)))
	look_pitch = deg_to_rad(float(cfg("start_up", 6.0)))
	_face(_w(CUSTOMER) + Vector3(0, 1.3, 0), true)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	active = true
	earned = 0
	sold = 0
	line = ""
	offers.clear()
	pick = 0
	raised = false
	next_customer_t = float(cfg("first", 3.0))
	_layer.visible = true
	main.hud.click("ui_open")
	_refresh()
	return true


## Esc: she packs up; whoever was coming or waiting goes back to their day.
func close(why := "") -> void:
	if not active:
		return
	active = false
	_layer.visible = false
	if not customer.is_empty():
		_send_home(customer)
		customer = {}
	offers.clear()
	main.fps.locked = false
	if not _was_fps:
		main.fps.leave()
		main.cam_yaw = float(_cam.get("yaw", main.cam_yaw))
		main.cam_yaw_goal = float(_cam.get("goal", main.cam_yaw_goal))
		main.cam_dist = float(_cam.get("dist", main.cam_dist))
	var out := open_ground(STEP_OUT)
	main.player.position = Vector3(out.x, main.player.position.y, out.z)
	if not _was_fps:
		main.cam_target = main.player.position
		main._update_camera(1.0)
	var said := why
	if sold > 0:
		said = "%s%d sold at the stall for %dc." % [(why + " ") if why != "" else "", sold, earned]
	if said != "":
		main.hud.show_toast(said)


func handle_key(kc: Key) -> bool:
	if not active:
		return false
	match kc:
		KEY_ESCAPE:
			close()
		KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			accept()
		KEY_R:
			ask_more()
		KEY_Q, KEY_X:
			decline()
		KEY_LEFT, KEY_A:
			show_other(-1)
		KEY_RIGHT, KEY_D:
			show_other(1)
		_:
			return kc in [KEY_W, KEY_S, KEY_V, KEY_P, KEY_TAB, KEY_B, KEY_F, KEY_G, KEY_I, KEY_O]
	return true


## Clicks on the world do nothing while she's behind the stall (the panel's buttons take theirs), but
## dragging with a button held, or two fingers on a trackpad, looks round.
func handle_mouse(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			look((e as InputEventMouseMotion).relative)
	elif e is InputEventPanGesture:
		look((e as InputEventPanGesture).delta * 8.0)


## Turns her view by a mouse movement in pixels, within the stall's limits.
func look(rel: Vector2) -> void:
	var turn := deg_to_rad(float(cfg("look_turn", 120.0)))
	look_yaw = clampf(look_yaw - rel.x * LOOK, -turn, turn)
	look_pitch = clampf(look_pitch - rel.y * LOOK, -deg_to_rad(float(cfg("look_down", 45.0))), deg_to_rad(float(cfg("look_up", 35.0))))


func waiting() -> bool:
	return not customer.is_empty() and str(customer["state"]) == "waiting" and not offers.is_empty()


## The offer on the counter: [index, rarity, design, fibre, coins], or [] with nobody waiting.
func current() -> Array:
	return offers[clampi(pick, 0, offers.size() - 1)] if waiting() else []


## Left and Right: she shows them another of her sweaters, and they say what they'd give for it.
func show_other(dir: int) -> void:
	if not waiting() or offers.size() < 2:
		return
	pick = posmod(pick + dir, offers.size())
	var o := current()
	_speak(_offer_line(str(customer["vid"]), o))
	main.hud.click("ui_click")
	_refresh()


## She takes their offer: the sale, and they go off wearing it.
func accept() -> bool:
	var o := current()
	if o.is_empty():
		return false
	var v = customer["v"]
	var price := int(o[4])
	if not main.sell_sweater_to(v, int(o[0]), price, "stall"):
		return false
	earned += price
	sold += 1
	var st := state()
	st["sold"] = int(st.get("sold", 0)) + 1
	st["earned"] = int(st.get("earned", 0)) + price
	_speak(str(SOLD[(Game.day + sold) % SOLD.size()]))
	v.talk(1.5)
	_done_with_customer()
	return true


## She asks for a little more, once: they pay `more` times their offer, or walk off for the day.
func ask_more() -> String:
	if not waiting() or raised:
		return ""
	raised = true
	var v = customer["v"]
	var vid := str(customer["vid"])
	var roll := force_roll if force_roll >= 0.0 else rng.randf()
	if roll < float(cfg("more_chance", 0.5)):
		var step := maxi(1, int(SweaterSale.cfg("step", 5)))
		for o in offers:
			o[4] = int(ceil(float(o[4]) * float(cfg("more", 1.1)) / step)) * step
		_speak(str(MORE_YES[(Game.day + vid.length()) % MORE_YES.size()]) % int(current()[4]))
		v.talk(1.5)
		_refresh()
		return "yes"
	# they walk off, and won't haggle in the street today either (as after a third refusal there)
	SweaterSale._note(vid, {"yes": true, "tries": int(SweaterSale.cfg("tries", 3))})
	_speak(str(MORE_NO[(Game.day + vid.length()) % MORE_NO.size()]))
	_done_with_customer()
	return "gone"


## She says no: they go back to their day (and can still be offered one in the street).
func decline() -> void:
	if not waiting():
		return
	_speak(str(BYE[(Game.day + str(customer["vid"]).length()) % BYE.size()]))
	_done_with_customer()


func _done_with_customer() -> void:
	(state()["seen"] as Dictionary)[str(customer["vid"])] = Game.day
	_send_home(customer)
	customer = {}
	offers.clear()
	pick = 0
	raised = false
	next_customer_t = float(cfg("pause", 8.0))
	_refresh()


func _offer_line(vid: String, o: Array) -> String:
	var want := SweaterSale.wanted_fibre(vid)
	var k: int = Game.day + vid.length()
	if SweaterSale.looking(vid) and want != "":
		if SweaterSale.keen(vid, str(o[3])):
			return str(KEEN[k % KEEN.size()]) % [SweaterSale.fibre_name(want), int(o[4])]
		return str(OTHER[k % OTHER.size()]) % [SweaterSale.fibre_name(want), int(o[4])]
	return str(PLAIN[k % PLAIN.size()]) % int(o[4])


func _speak(text: String) -> void:
	var v = customer.get("v")
	line = "%s: \"%s\"" % [v.title if v else "", text]
	if v and main.hud.voice.is_valid():
		main.hud.voice.call(str(v.vid), text)


## Someone comes up to the stall: `vid`, or the first of pool().
func call_customer(vid := "") -> bool:
	if not customer.is_empty():
		return false
	var v = null
	if vid != "":
		v = main._villager(vid)
	else:
		var free := pool()
		if not free.is_empty():
			v = free[0]
	if v == null or not is_instance_valid(v):
		return false
	var tf: bool = "state" in v and "town" in v # one of the townsfolk (townsperson.gd): out of its own routine meanwhile
	customer = {"vid": str(v.vid), "v": v, "home": v.home, "roam": v.roam, "rest": v.rest_yaw, "route": v.route.duplicate(),
		"tf": tf, "state": "coming", "t": 0.0}
	if tf:
		v.state = "stall"
	v.rest_yaw = null
	var at := _w(CUSTOMER)
	v.walk_to(at, main._find_path(v.position, at))
	line = ""
	return true


func _send_home(c: Dictionary) -> void:
	var v = c["v"]
	if not is_instance_valid(v):
		return
	if bool(c.get("tf", false)): # back to wandering (townsfolk.gd picks it up from "idle")
		if str(v.state) == "stall":
			v.state = "idle"
			v.until = 0.0
		return
	v.walk_to(c["home"], main._find_path(v.position, c["home"]))
	v.roam = c["roam"]
	v.rest_yaw = c["rest"]
	v.route = c["route"]


func _update_customer(delta: float) -> void:
	if customer.is_empty():
		if not auto:
			return
		next_customer_t -= delta
		if next_customer_t <= 0.0 and not call_customer():
			next_customer_t = 4.0 # nobody free: look again in a bit
		return
	var v = customer["v"]
	if not is_instance_valid(v) or not v.visible or (bool(customer["tf"]) and str(v.state) != "stall"):
		customer = {} # gone off (a jump of the clock put the townsfolk elsewhere)
		offers.clear()
		next_customer_t = 4.0
		return
	if str(customer["state"]) != "coming":
		return
	customer["t"] = float(customer["t"]) + delta
	var at := _w(CUSTOMER)
	if Vector2(v.position.x - at.x, v.position.z - at.z).length() < 0.3:
		_arrive()
	elif float(customer["t"]) > WAIT_SECS:
		_send_home(customer)
		customer = {}
		next_customer_t = 2.0


## They're at the counter: what they'd give for each of her sweaters, the one they're after first.
func _arrive() -> void:
	var v = customer["v"]
	var vid := str(customer["vid"])
	offers.clear()
	for e in SweaterSale.choices_for(vid):
		offers.append([int(e[0]), int(e[1]), str(e[2]), str(e[3]), offer_for(vid, int(e[0]))])
	pick = 0
	raised = false
	if offers.is_empty():
		_send_home(customer)
		customer = {}
		return
	customer["state"] = "waiting"
	v.face_point(main.player.global_position + Vector3(0, 1.4, 0), 600.0)
	v.talk(2.5)
	_speak(_offer_line(vid, offers[0]))
	main.hud.click("ui_click")
	_refresh()


func _process(delta: float) -> void:
	if not active:
		_t -= delta
		if _t <= 0.0: # the click box, should the town have been built again
			_t = 2.0
			if main != null and not is_instance_valid(spot):
				build()
		return
	if main.story.is_playing() or main.sleeping or not main.fps.active:
		close()
		return
	if Game.count("sweater") == 0 and customer.is_empty():
		close("Sold out!")
		return
	if Game.hour >= float(hours()[1]) or Game.hour < float(hours()[0]):
		if customer.is_empty() or str(customer["state"]) == "coming":
			close("The market's shutting for the day.")
			return
	var p: Node3D = main.player
	var to := _w(STAND)
	p.position = Vector3(to.x, p.position.y, to.z)
	_face(_w(CUSTOMER) + Vector3(0, 1.4, 0), false, delta)
	_update_customer(delta)
	for v in main.villagers: # no name tags from behind the counter: this close they fill the view (the panel says who it is)
		if is_instance_valid(v) and v.tag != null:
			v.tag.modulate.a = 0.0
			v.tag.outline_modulate.a = 0.0
	_refresh()


## Turns her view (and her body) to look at world point `at`.
func _face(at: Vector3, snap: bool, delta := 0.0) -> void:
	var p: Node3D = main.player
	var eye: Vector3 = p.global_position + Vector3(0, EYE, 0)
	var d := at - eye
	if d.length() < 0.01:
		return
	var yaw := atan2(-d.x, -d.z) + look_yaw
	var pitch := clampf(asin(clampf(d.normalized().y, -1.0, 1.0)) + look_pitch, deg_to_rad(-70.0), deg_to_rad(60.0))
	var k := 1.0 if snap else 1.0 - exp(-6.0 * delta)
	main.fps.yaw = lerp_angle(main.fps.yaw, yaw, k)
	main.fps.pitch = lerpf(main.fps.pitch, pitch, k)
	p.rotation.y = lerp_angle(p.rotation.y, atan2(d.x, d.z), k)


# --- the panel -----------------------------------------------------------------------------------

func _ready() -> void:
	name = "MarketStall"
	rng.randomize()
	_layer = CanvasLayer.new()
	_layer.layer = 6
	_layer.visible = false
	add_child(_layer)
	var panel := PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = -290
	panel.offset_right = 290
	panel.offset_top = -292
	panel.offset_bottom = -96
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.12, 0.09, 0.88)
	sb.border_color = Color(0.86, 0.68, 0.42)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	_layer.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 5)
	panel.add_child(col)
	var title := _label(col, 15, Color(0.98, 0.84, 0.6))
	title.text = "Behind the market stall"
	_say = _label(col, 15, TEXT)
	_say.custom_minimum_size = Vector2(540, 0)
	var pr := HBoxContainer.new()
	pr.alignment = BoxContainer.ALIGNMENT_CENTER
	pr.add_theme_constant_override("separation", 8)
	col.add_child(pr)
	_prev = _button(pr, "◀", func(): show_other(-1))
	_item = _label(pr, 15, GOLD)
	_item.custom_minimum_size = Vector2(380, 0)
	_next = _button(pr, "▶", func(): show_other(1))
	_offer = _label(col, 22, Color(1.0, 0.95, 0.85))
	var bb := HBoxContainer.new()
	bb.alignment = BoxContainer.ALIGNMENT_CENTER
	bb.add_theme_constant_override("separation", 8)
	col.add_child(bb)
	_accept = _button(bb, "Take it  [E]", func(): accept())
	_more = _button(bb, "Ask for more  [R]", func(): ask_more())
	_no = _button(bb, "No thanks  [Q]", func(): decline())
	_status = _label(col, 13, Color(0.9, 0.82, 0.7))


func _label(parent: Node, size: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l


func _button(parent: Node, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 34)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _refresh() -> void:
	if _layer == null or not _layer.visible:
		return
	var o := current()
	var on := not o.is_empty()
	_say.text = line
	_say.visible = line != ""
	_accept.visible = on
	_more.visible = on
	_no.visible = on
	_prev.visible = on and offers.size() > 1
	_next.visible = _prev.visible
	_item.visible = on
	if on:
		var d := Sweaters.design(str(o[2]))
		_item.text = "%s  ·  %s  ·  %s%s" % [str(d.get("name", "Sweater")), RARITY[clampi(int(o[1]), 1, 5) - 1], SweaterSale.fibre_name(str(o[3])),
			"   (%d of %d)" % [pick + 1, offers.size()] if offers.size() > 1 else ""]
		_offer.text = "They offer %dc" % int(o[4])
		_accept.text = "Take %dc  [E]" % int(o[4])
		_more.disabled = raised
		_more.text = "Asked already" if raised else "Ask for more  [R]"
	elif customer.is_empty():
		_offer.text = "Waiting for a customer…"
	else:
		_offer.text = "%s is coming over…" % str(customer["v"].title)
	_status.text = "%d %s in your bag   ·   Sold %d for %dc   ·   Esc to pack up" % [Game.count("sweater"), "sweater" if Game.count("sweater") == 1 else "sweaters", sold, earned]
