extends Node
## Nora's own shop on the web (Alex, 2026-12-07: "instead of people requesting knits, I'm going to post
## whatever I knit to my website ... an option ... when you're looking at your sweaters in the wardrobe
## ... list on your website and when you list it, it will be on the homepage and you can see it on the
## computer like a[n online] storefront, you set the price yourself, and if no one buys it, you can
## lower the price ... then you ship it when they order from your mailbox"). It replaced the store of
## 2026-11-16, where customers posted requests for a fibre and she filled them.
##
## The computer is a catalogue piece ("computer" in data/furniture.json; Catalog._computer is its
## stand-in, and the view only needs a part named "screen"). Once one stands in her house:
##   - Listing. A sweater from her bag goes on the shop at a price she sets: from the finished-knit
##     reveal (knit_reveal.gd, "List it on Nora's Knits"), the wardrobe from her eyes (wardrobe_view.gd,
##     L), or the computer's own page ("From your wardrobe"). ask_list() opens the price picker; the
##     sweater leaves Game.sweaters for state()["listings"] (so nothing else can sell, post or ship it),
##     and comes back as itself if she takes it down. At most max_listings at once, by her rating.
##   - Buyers. Every whole game hour each listing has a few visitors (visitors_per_hour, by her rating),
##     each with a top price of top_price times the sweater's fair price (sweater_sale.gd fair(): its
##     stars and tier, capped at the tiers buyers ask for now); one whose top is at or above her price
##     buys it. So the dearer it is, the longer it waits, and lowering the price sells it sooner. The
##     rolls come from the save's salt, the sweater and the hour, so a reload or a relist can't reroll.
##   - Orders. A sold sweater waits in state()["sold"] until she posts it from her mailbox
##     (ship_orders(), the mailbox's "Post N online orders" row, mail.gd through main.ship_rows(); the
##     dawn auto-ship posts them too). Posted within the grace it scores five stars for her rating,
##     falling to one at ship_hours; left past ship_hours the buyer cancels, the sweater comes back and
##     it scores late_score. The coins come with the next morning post (_on_day_started), counted by
##     EmpireGoals.took("store", ...), so the grannies' shares and Thistle's curse see them.
##   - The rating, out of 5, is the average of the last `window` scores; it brings more visitors and
##     a bigger shop.
## The page: "Use the computer…" stands her at the desk in first person with the page over the
## screen: orders to post, her listings (Left and Right or - and + change the price, X takes it down)
## and her wardrobe (Enter lists one). Every number is in data/store_orders.json. State:
## Game.flags["store"] = {v, listings: [{id, design, stars, tier, fibre, price, listed, rolled,
## views}], sold: [{id, design, stars, tier, fibre, price, who, note, sold}], pending: [{id, coins,
## who}], scores, seq, salt, listed_n, sold_n, cancelled, earned, last_score}. Numbers come back from a
## save as floats: read them with int(). Every word on the page is a draft until Alex approves it.

const Sweaters = preload("res://scripts/sweaters.gd")
const Patterns = preload("res://scripts/patterns.gd")
const Data = preload("res://scripts/data.gd")
const FirstPerson = preload("res://scripts/first_person.gd")
const Catalog = preload("res://scripts/catalog.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")
const Tiers = preload("res://scripts/tiers.gd")
const Stars = preload("res://scripts/stars.gd")
const STAND := 0.28 # how far in front of the desk she stands
const STEP_BACK := 0.8 # where she stands when she leaves it: clear of the desk on the walking grid
const FOV := 50.0 # narrower than first person's own, so the screen fills most of the view
const SHOP_NAME := "Nora's Knits" # draft
const CROP := Rect2(176, 44, 204, 204) # the front of a sweater's colour map (lookbook.gd's)

var main: Node
var data: Dictionary = {}
var active := false
var selected := 0
var piece: Node3D
var on := true # the autotest turns the clock off while it sets things up itself
var force_top := -1.0 # >= 0: every visitor's top price is this share of fair (the check)
var _screen: Node3D
var _was_fps := false
var _flat := false # first person couldn't start: the page is shown on its own
var _cam := {}
var _fps_view := Vector2.ZERO
var _layer: CanvasLayer
var _page: PanelContainer
var _rating: Label
var _sub: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _foot: Label
var _rows: Array = [] # the selectable rows, in the page's order
var _sig := ""
var _thumbs := {}
# the price picker
var _pk_layer: CanvasLayer
var _pk: Control
var _pk_index := -1
var _pk_price := 0
var _pk_done := Callable()
var _pk_title: Label
var _pk_sub: Label
var _pk_price_l: Label
var _pk_odds: Label
var _pk_thumb: TextureRect
var _pk_list_btn: Button


func _ready() -> void:
	data = Data.load_json("store_orders")
	Game.day_started.connect(_on_day_started)
	_build_page()
	_build_picker()


# --- the numbers ------------------------------------------------------------------------------

## The store's saved state, made on first use. A save from the request store (before 2026-12-07)
## keeps its rating and the coins still to come; its open requests are dropped.
func state() -> Dictionary:
	var s: Variant = Game.flags.get("store", null)
	if not s is Dictionary:
		s = {}
		Game.flags["store"] = s
	var d := s as Dictionary
	if int(d.get("v", 1)) < 2:
		for k in ["orders", "next_at", "filled", "expired"]:
			d.erase(k)
		d["v"] = 2
	return d


func started() -> bool:
	return state().has("salt")


## Game hours since the first morning: what listings and orders are stamped with.
static func now_h() -> float:
	return float(Game.day - 1) * 24.0 + Game.hour


## True while a computer stands among her furniture.
func owns() -> bool:
	if main == null:
		return false
	for f in main.furniture:
		if is_instance_valid(f) and str(f.item_id) == "computer":
			return true
	return false


func computer() -> Node3D:
	for f in main.furniture:
		if is_instance_valid(f) and str(f.item_id) == "computer":
			return f
	return null


func _arr(key: String) -> Array:
	var a: Variant = state().get(key, [])
	if not a is Array:
		a = []
		state()[key] = a
	return a


func listings() -> Array:
	return _arr("listings")


## Sold and waiting to be posted from her mailbox.
func sold() -> Array:
	return _arr("sold")


func pending() -> Array:
	return _arr("pending")


func scores() -> Array:
	var sc: Variant = state().get("scores", null)
	return sc if sc is Array else [float(data.get("start_rating", 4.0))]


## Her star rating, out of 5: the average of the last `window` scores.
func rating() -> float:
	var sc := scores()
	if sc.is_empty():
		return float(data.get("start_rating", 4.0))
	var total := 0.0
	for x in sc:
		total += float(x)
	return clampf(total / float(sc.size()), 1.0, 5.0)


func reviews() -> int:
	return int(state().get("sold_n", 0))


func _add_score(x: float) -> void:
	var sc := scores().duplicate()
	sc.append(clampf(x, 0.0, 5.0))
	var w := int(data.get("window", 12))
	while sc.size() > w:
		sc.remove_at(0)
	state()["scores"] = sc


## 0 at a 1-star rating, 1 at 5 stars.
func _t() -> float:
	return clampf((rating() - 1.0) / 4.0, 0.0, 1.0)


func _between(key: String, a0: float, a1: float) -> float:
	var a: Array = data.get(key, [a0, a1])
	return lerpf(float(a[0]), float(a[1]), _t())


## How many sweaters her shop can show at once, by her rating.
func max_listings() -> int:
	return maxi(1, int(round(_between("max_listings", 6.0, 20.0))))


## Visitors a listing gets in a game hour, on average, at her rating now.
func visitors() -> float:
	return maxf(0.01, _between("visitors_per_hour", 0.2, 0.6))


func step() -> int:
	return maxi(1, int(data.get("price_step", 5)))


## What a sweater like this fetches face to face: the middle of what online buyers will pay.
func value_of(stars: int, tier: String) -> int:
	var f := 90
	if main != null and main.sale != null:
		f = int(main.sale.fair(stars, tier))
	return maxi(step(), int(round(float(f) * float(data.get("value_mult", 1.0)))))


## The price the picker starts at: its value, on the step.
func suggested(stars: int, tier: String) -> int:
	return maxi(step(), int(round(float(value_of(stars, tier)) / step())) * step())


## The chance one visitor buys at `price` a sweater worth `value`: their tops are spread evenly
## over top_price of its value.
func buy_chance(price: int, value: int) -> float:
	if force_top >= 0.0:
		return 1.0 if float(price) <= force_top * value else 0.0
	var tp: Array = data.get("top_price", [0.6, 1.4])
	var lo := float(tp[0]) * value
	var hi := float(tp[1]) * value
	if price <= lo:
		return 1.0
	return clampf((hi - float(price)) / maxf(1.0, hi - lo), 0.0, 1.0)


## The game hours a listing at this price can expect to wait, or INF if nobody would pay it.
func expected_hours(price: int, stars: int, tier: String) -> float:
	var p := buy_chance(price, value_of(stars, tier))
	if p <= 0.0:
		return INF
	var per_h := 1.0 - exp(-visitors() * p)
	return 1.0 / maxf(0.0001, per_h)


## The page's words for that wait.
func odds_text(price: int, stars: int, tier: String) -> String:
	var h := expected_hours(price, stars, tier)
	if h == INF:
		return "Nobody will pay that much" # draft
	if h <= 3.0:
		return "Should sell within a few hours"
	if h <= 12.0:
		return "Likely to sell today"
	if h <= 30.0:
		return "Likely to sell within a day or so"
	if h <= 80.0:
		return "May take a few days"
	return "Slow at this price: lower it to sell sooner"


func coming() -> int:
	var n := 0
	for p in pending():
		n += int(p.get("coins", 0))
	return n


func ship_hours() -> float:
	return float(data.get("ship_hours", 48.0))


func hours_left(o: Dictionary) -> float:
	return float(o.get("sold", 0.0)) + ship_hours() - now_h()


## The score posting `o` now would give: 5 within its grace, then down in a line to 1 at ship_hours.
func score_for(o: Dictionary) -> float:
	var g := ship_hours() * float(data.get("grace", 0.25))
	var a := now_h() - float(o.get("sold", 0.0))
	if a <= g:
		return 5.0
	return 5.0 - 4.0 * clampf((a - g) / maxf(0.01, ship_hours() - g), 0.0, 1.0)


## What she has on the shop or sold and not yet posted, as {design, stars} records: still hers, which
## workers.gd counts so a granny's share waits for the payment.
func held() -> Array:
	return listings() + sold()


# --- listing ----------------------------------------------------------------------------------

## Why the i-th sweater in her bag can't be listed now, or "".
func list_problem(i: int) -> String:
	if not owns():
		return "You need a computer to sell online."
	if i < 0 or i >= Game.sweaters.size():
		return "That sweater isn't in your wardrobe."
	if listings().size() >= max_listings():
		return "Your shop is full (%d listed). Take one down, or a better rating makes room." % max_listings()
	return ""


## Puts the i-th sweater in her bag on the shop at `price`. True if it went up.
func list_sweater(i: int, price: int) -> bool:
	var why := list_problem(i)
	if why != "":
		if main != null:
			main.hud.show_toast(why)
		return false
	var s := state()
	if not s.has("salt"):
		s["salt"] = randi() % 1000000
	var was_worn := Game.worn_design
	var sw := Game.remove_sweater(i)
	var seq := int(s.get("seq", 0)) + 1
	s["seq"] = seq
	var now := now_h()
	var l := {"id": seq, "design": str(sw["design"]), "stars": int(sw["stars"]), "tier": str(sw["tier"]), "fibre": str(sw["fibre"]),
		"price": maxi(step(), price), "listed": now, "rolled": floorf(now), "views": 0}
	var list := listings().duplicate()
	list.append(l)
	s["listings"] = list
	s["listed_n"] = int(s.get("listed_n", 0)) + 1
	_sig = ""
	if main != null:
		main.hud.click("ui_open")
		var off := " She takes it off: it's in the shop now." if was_worn != "" and Game.worn_design == "" and was_worn == str(sw["design"]) else ""
		main.hud.show_toast("Listed on %s: %s for %dc.%s" % [SHOP_NAME, _name_of(l), int(l["price"]), off])
	return true


## Takes the k-th listing down and back into her wardrobe, as itself.
func unlist(k: int) -> bool:
	var list := listings()
	if k < 0 or k >= list.size():
		return false
	var l: Dictionary = list[k]
	_give_back(l)
	var keep := list.duplicate()
	keep.remove_at(k)
	state()["listings"] = keep
	_sig = ""
	if main != null:
		main.hud.click("ui_click")
		main.hud.show_toast("Taken down: %s is back in your wardrobe." % _name_of(l))
	return true


func _give_back(l: Dictionary) -> void:
	Game.add_sweater(int(l.get("stars", 1)), str(l.get("design", "")), str(l.get("tier", "common")))
	Game.sweater_fibres[Game.sweater_fibres.size() - 1] = str(l.get("fibre", ""))


## Moves the k-th listing's price by `by` coins (never under one step).
func reprice(k: int, by: int) -> void:
	var list := listings()
	if k < 0 or k >= list.size():
		return
	var l: Dictionary = list[k]
	l["price"] = clampi(int(l["price"]) + by, step(), value_of(int(l["stars"]), str(l["tier"])) * 4)
	_sig = ""


func _name_of(l: Dictionary) -> String:
	return "the %s (%s)" % [str(Sweaters.design(str(l.get("design", ""))).get("name", "sweater")), Tiers.label(str(l.get("tier", "common")), int(l.get("stars", 1)))]


# --- the clock --------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if main == null:
		return
	if on and not main.title_on:
		update()
	if active:
		if main.story.is_playing() or main.sleeping:
			close()
			return
		_steer()
		_refresh()
	if picker_open() and (main.story.is_playing() or main.sleeping):
		close_picker()


## Buyers come by the whole game hour; orders not posted in time are cancelled. Catches up after
## sleep (catch_up_hours at most).
func update() -> void:
	if not owns():
		return
	var now := now_h()
	var hour := floorf(now)
	var cap := float(data.get("catch_up_hours", 24.0))
	var s := state()
	var sold_now: Array = []
	var keep: Array = []
	for l in listings():
		var from := maxf(float(l.get("rolled", hour)), hour - cap)
		var gone := false
		var h := from + 1.0
		while h <= hour:
			var who := _visit(l, h)
			if who >= 0:
				gone = true
				sold_now.append([l, h, who])
				break
			h += 1.0
		l["rolled"] = hour
		if not gone:
			keep.append(l)
	if not sold_now.is_empty():
		s["listings"] = keep
		var out := sold().duplicate()
		for x in sold_now:
			out.append(_order(x[0], float(x[1]), int(x[2])))
		s["sold"] = out
		_sig = ""
		if main != null:
			main.audio.play("coins", -6.0)
			var first: Dictionary = out[out.size() - sold_now.size()]
			if sold_now.size() == 1:
				main.hud.show_toast("Sold on %s! %s bought %s for %dc. Post it from your mailbox." % [SHOP_NAME, first["who"], _name_of(first), int(first["price"])])
			else:
				main.hud.show_toast("Sold on %s: %d sweaters. Post them from your mailbox." % [SHOP_NAME, sold_now.size()])
	_cancel_late(now)


## One hour of visitors to listing `l`: how many come, and whether one buys. Returns the buyer's
## number, or -1. Seeded by the save's salt, the sweater and the hour, so the same hour always rolls
## the same (a reload or a relist can't roll again).
func _visit(l: Dictionary, h: float) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("ke-shop-%d-%s-%d-%d-%d" % [int(state().get("salt", 0)), str(l.get("design", "")), int(l.get("stars", 1)), int(l.get("price", 0)), int(h)])
	var n := _poisson(rng, visitors())
	l["views"] = int(l.get("views", 0)) + n
	var p := buy_chance(int(l["price"]), value_of(int(l["stars"]), str(l["tier"])))
	for i in n:
		if rng.randf() < p:
			return rng.randi()
	return -1


static func _poisson(rng: RandomNumberGenerator, lam: float) -> int:
	var limit := exp(-lam)
	var k := 0
	var prod := rng.randf()
	while prod > limit and k < 20:
		k += 1
		prod *= rng.randf()
	return k


func _order(l: Dictionary, h: float, who: int) -> Dictionary:
	var names: Array = data.get("customers", ["A customer"])
	var notes: Array = data.get("notes", [""])
	var s := state()
	s["sold_n"] = int(s.get("sold_n", 0)) + 1
	var o := l.duplicate()
	o.erase("rolled")
	o.erase("listed")
	o["sold"] = h
	o["who"] = str(names[absi(who) % names.size()])
	o["note"] = str(notes[absi(who / 7) % notes.size()])
	return o


func _cancel_late(now: float) -> void:
	var keep: Array = []
	var gone: Array = []
	for o in sold():
		if float(o.get("sold", 0.0)) + ship_hours() <= now:
			gone.append(o)
		else:
			keep.append(o)
	if gone.is_empty():
		return
	var s := state()
	s["sold"] = keep
	s["cancelled"] = int(s.get("cancelled", 0)) + gone.size()
	for o in gone:
		_give_back(o)
		_add_score(float(data.get("late_score", 1.0)))
	_sig = ""
	if main != null:
		main.hud.show_toast("%s cancelled: you didn't post %s in time. %s back in your wardrobe; your rating is %.1f." % [
			"An online order was" if gone.size() == 1 else "%d online orders were" % gone.size(), "it" if gone.size() == 1 else "them",
			"It's" if gone.size() == 1 else "They're", rating()])


## Posts every sold sweater (the mailbox). Each scores by how long it waited; the coins come with the
## next morning post. Returns how many went.
func ship_orders(quiet := false) -> int:
	var list := sold()
	if list.is_empty():
		return 0
	var s := state()
	var pend := pending().duplicate()
	var total := 0
	var worst := 5.0
	for o in list:
		var sc := score_for(o)
		worst = minf(worst, sc)
		_add_score(sc)
		pend.append({"id": int(o.get("id", 0)), "coins": int(o.get("price", 0)), "who": str(o.get("who", ""))})
		total += int(o.get("price", 0))
	s["last_score"] = worst
	s["pending"] = pend
	s["sold"] = []
	_sig = ""
	if main != null and not quiet:
		main.hud.click("ui_open")
		main.hud.show_toast("Posted %d online order%s: %dc comes with the morning post. (%s)" % [list.size(), "" if list.size() == 1 else "s", total, _stars_text(worst)])
	return list.size()


## The morning post brings what the parcels she posted fetched.
func _on_day_started(_day: int) -> void:
	var total := coming()
	if total <= 0:
		return
	var n := pending().size()
	var s := state()
	Game.coins += total
	EmpireGoals.took("store", total) # the morning it arrives
	s["earned"] = int(s.get("earned", 0)) + total
	s["pending"] = []
	if main != null:
		main.audio.play("coins", -4.0)
		main.hud.show_toast("The morning post: %dc from %s for %d sweater%s." % [total, SHOP_NAME, n, "" if n == 1 else "s"])


# --- the price picker ---------------------------------------------------------------------------

func picker_open() -> bool:
	return _pk != null and _pk.visible


## Opens the price picker for the i-th sweater in her bag; `done` is called once it's listed or not
## (with true if it was).
func ask_list(i: int, done := Callable()) -> bool:
	var why := list_problem(i)
	if why != "":
		if main != null:
			main.hud.show_toast(why)
		if done.is_valid():
			done.call(false)
		return false
	_pk_index = i
	_pk_done = done
	var st := int(Game.sweaters[i])
	var t := Game.tier_of(i)
	_pk_price = suggested(st, t)
	var d := str(Game.sweater_designs[i])
	_pk_title.text = "List it on %s" % SHOP_NAME
	_pk_sub.text = "%s  ·  %s\nOne like it sells for about %dc face to face." % [str(Sweaters.design(d).get("name", "Sweater")), Tiers.label(t, st), value_of(st, t)]
	_pk_thumb.texture = thumb(d)
	_pk.visible = true
	_pk_show()
	if main != null:
		main.hud.click("ui_open")
		if main.fps.active:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return true


func _pk_show() -> void:
	if _pk_index < 0 or _pk_index >= Game.sweaters.size():
		return
	_pk_price_l.text = "%dc" % _pk_price
	_pk_odds.text = odds_text(_pk_price, int(Game.sweaters[_pk_index]), Game.tier_of(_pk_index))


func picker_nudge(by: int) -> void:
	_pk_price = maxi(step(), _pk_price + by)
	_pk_show()


func picker_confirm() -> bool:
	var ok := list_sweater(_pk_index, _pk_price)
	_end_picker(ok)
	return ok


func close_picker() -> void:
	_end_picker(false)


func _end_picker(ok: bool) -> void:
	if not picker_open():
		return
	_pk.visible = false
	var d := _pk_done
	_pk_done = Callable()
	_pk_index = -1
	if d.is_valid():
		d.call(ok)


## The picker's keys (main.gd hands them here first while it's open).
func picker_key(kc: Key, shift: bool) -> void:
	var big := step() * 5
	match kc:
		KEY_ESCAPE:
			close_picker()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E:
			picker_confirm()
		KEY_LEFT, KEY_A, KEY_MINUS, KEY_KP_SUBTRACT:
			picker_nudge(-(big if shift else step()))
		KEY_RIGHT, KEY_D, KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			picker_nudge(big if shift else step())


func _build_picker() -> void:
	_pk_layer = CanvasLayer.new()
	_pk_layer.layer = 9 # over the reveal, the wardrobe's words and the store's page
	add_child(_pk_layer)
	_pk = Control.new()
	_pk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pk.mouse_filter = Control.MOUSE_FILTER_STOP # nothing behind it takes a click
	_pk.visible = false
	_pk_layer.add_child(_pk)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.4)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pk.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pk.add_child(centre)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _paper_box(3, 16))
	centre.add_child(panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	panel.add_child(h)
	_pk_thumb = TextureRect.new()
	_pk_thumb.custom_minimum_size = Vector2(150, 150)
	_pk_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pk_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(_pk_thumb)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(360, 0)
	col.add_theme_constant_override("separation", 8)
	h.add_child(col)
	_pk_title = _label(col, 22, ACCENT)
	_pk_sub = _label(col, 14, SOFT)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	row.add_child(_pk_button("−25", func(): picker_nudge(-step() * 5)))
	row.add_child(_pk_button("−5", func(): picker_nudge(-step())))
	_pk_price_l = _label(row, 30, INK)
	_pk_price_l.autowrap_mode = TextServer.AUTOWRAP_OFF
	_pk_price_l.custom_minimum_size = Vector2(110, 0)
	_pk_price_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_pk_button("+5", func(): picker_nudge(step())))
	row.add_child(_pk_button("+25", func(): picker_nudge(step() * 5)))
	_pk_odds = _label(col, 14, GOOD)
	_pk_odds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 10)
	col.add_child(btns)
	btns.add_child(_pk_button("Suggested price", func():
		if _pk_index >= 0 and _pk_index < Game.sweaters.size():
			_pk_price = suggested(int(Game.sweaters[_pk_index]), Game.tier_of(_pk_index))
			_pk_show()))
	_pk_list_btn = _pk_button("List it", picker_confirm)
	btns.add_child(_pk_list_btn)
	btns.add_child(_pk_button("Cancel", close_picker))
	var hint := _label(col, 12, SOFT)
	hint.text = "←  →  price (Shift: by 25)   ·   Enter list   ·   Esc cancel"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _pk_button(t: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	return b


## A small picture of a design's front: the colour map's front of the torso, or one of her own patterns'.
func thumb(design: String) -> Texture2D:
	if design == "":
		return null
	if not _thumbs.has(design):
		var t: Texture2D = null
		if Patterns.is_custom(design):
			t = Patterns.texture(design)
		else:
			var path := Sweaters.TEX + (Sweaters.KEEPSAKE_MAP if design == Sweaters.KEEPSAKE else design) + ".png"
			t = load(path) if ResourceLoader.exists(path) else null
		if t != null:
			var a := AtlasTexture.new()
			a.atlas = t
			a.region = CROP if t.get_width() >= 1024 else Rect2(Vector2.ZERO, t.get_size())
			_thumbs[design] = a
		else:
			_thumbs[design] = null
	return _thumbs[design]


# --- the screen --------------------------------------------------------------------------------

## "Use the computer…": stands her at the desk in first person, looking at the screen, with the page on it.
func open(at: Node3D) -> void:
	if active or at == null:
		return
	piece = at
	update()
	_screen = at.find_child("screen", true, false) as Node3D
	_was_fps = main.fps.active
	_flat = _screen == null or (not _was_fps and not main.fps.can_enter())
	_cam = {"yaw": main.cam_yaw, "goal": main.cam_yaw_goal, "target": main.cam_target, "dist": main.cam_dist}
	_fps_view = Vector2(main.fps.yaw, main.fps.pitch)
	var p: Node3D = main.player
	p.cancel_activity()
	p.path.clear()
	p._on_arrive = Callable()
	main.hud.hide_menu()
	if not _flat:
		var size: Vector2 = Catalog.ITEMS.get("computer", {}).get("size", Vector2(1.3, 0.7)) # Data.furniture() makes it a Vector2
		var depth := size.y
		var spot: Vector3 = at.to_global(Vector3(0, 0, depth * 0.5 + STAND))
		p.position = Vector3(spot.x, p.position.y, spot.z)
		var front: Vector3 = at.global_transform.basis * Vector3.BACK
		front.y = 0.0
		var face: float = atan2(front.x, front.z) if front.length() > 0.001 else at.global_rotation.y
		p.rotation.y = face + PI
		if not _was_fps:
			main.fps.enter()
		main.fps.locked = true
		main.fps.yaw = face
		main.fps.pitch = deg_to_rad(-20.0)
		main.cam.fov = FOV
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	active = true
	selected = 0
	_sig = ""
	_layer.visible = true
	_refresh()
	main.hud.click("ui_open")


func close() -> void:
	if not active:
		return
	close_picker()
	active = false
	_layer.visible = false
	if _flat:
		return
	if is_instance_valid(piece): # a step back from the desk, where she can walk again
		var size: Vector2 = Catalog.ITEMS.get("computer", {}).get("size", Vector2(1.3, 0.7))
		var out: Vector3 = piece.to_global(Vector3(0, 0, size.y * 0.5 + STEP_BACK))
		main.player.position = Vector3(out.x, main.player.position.y, out.z)
	main.fps.locked = false
	main.cam.fov = FirstPerson.FOV
	if not _was_fps:
		main.fps.leave()
		main.cam_yaw = float(_cam["yaw"])
		main.cam_yaw_goal = float(_cam["goal"])
		main.cam_target = _cam["target"]
		main.cam_dist = float(_cam["dist"])
		main._update_camera(1.0)
	else:
		main.fps.yaw = _fps_view.x
		main.fps.pitch = _fps_view.y
		if main._autotest_dir == "":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


## Keeps her eyes on the middle of the screen (the camera is at her eyes; the view is ours while locked).
func _steer() -> void:
	if _flat or not is_instance_valid(_screen) or not main.fps.active:
		return
	var eye: Vector3 = main.cam.global_position
	var to: Vector3 = screen_centre() - eye
	var flat := Vector2(to.x, to.z).length()
	if flat < 0.05:
		return
	main.fps.yaw = atan2(-to.x, -to.z)
	main.fps.pitch = atan2(to.y, flat)


## The middle of the screen's glass in the world: its mesh's bounds, since a model's "screen" node
## may have its origin anywhere (the Tripo computer's sits at the model's foot).
func screen_centre() -> Vector3:
	var mi := _screen_mesh()
	if mi == null:
		return _screen.global_position
	return mi.global_transform * mi.get_aabb().get_center()


func _screen_mesh() -> MeshInstance3D:
	if not is_instance_valid(_screen):
		return null
	if _screen is MeshInstance3D:
		return _screen as MeshInstance3D
	return _screen.find_child("*", true, false) as MeshInstance3D


## Where the screen is in the view, or a centred page if it isn't (or is too small to read).
func screen_rect() -> Rect2:
	var vp := get_viewport().get_visible_rect().size
	# the HUD's free middle: clear of the need bars, the minimap, the toasts and the hotbar
	var free := Rect2(vp * Vector2(0.135, 0.14), vp * Vector2(0.72, 0.775)) # fractions: the window may be scaled
	var fallback := free
	var mi: MeshInstance3D = null if _flat else _screen_mesh()
	if mi == null:
		return fallback
	var box := mi.get_aabb()
	var r := Rect2()
	var first := true
	for i in 8:
		var w: Vector3 = mi.global_transform * box.get_endpoint(i)
		if main.cam.is_position_behind(w):
			return fallback
		var sp: Vector2 = main.cam.unproject_position(w)
		if first:
			r = Rect2(sp, Vector2.ZERO)
			first = false
		else:
			r = r.expand(sp)
	r = r.intersection(free)
	if r.size.x < 480.0 or r.size.y < 300.0:
		return fallback
	return r.grow(-6.0)


## The page's selectable rows: her listings, then the sweaters in her wardrobe.
## Each is ["listing", k] or ["bag", i].
func items() -> Array:
	var out: Array = []
	for k in listings().size():
		out.append(["listing", k])
	for i in Game.sweaters.size():
		out.append(["bag", i])
	return out


func current() -> Array:
	var it := items()
	return it[selected] if selected >= 0 and selected < it.size() else []


func handle_key(kc: Key) -> bool:
	if not active:
		return false
	var shift := Input.is_key_pressed(KEY_SHIFT)
	var cur := current()
	var big := step() * 5
	match kc:
		KEY_ESCAPE:
			close()
		KEY_UP, KEY_W:
			select(selected - 1)
		KEY_DOWN, KEY_S:
			select(selected + 1)
		KEY_PAGEUP:
			select(selected - 4)
		KEY_PAGEDOWN:
			select(selected + 4)
		KEY_LEFT, KEY_A, KEY_MINUS, KEY_KP_SUBTRACT:
			if not cur.is_empty() and cur[0] == "listing":
				reprice(int(cur[1]), -(big if shift else step()))
		KEY_RIGHT, KEY_D, KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
			if not cur.is_empty() and cur[0] == "listing":
				reprice(int(cur[1]), big if shift else step())
		KEY_X, KEY_DELETE, KEY_BACKSPACE:
			if not cur.is_empty() and cur[0] == "listing":
				unlist(int(cur[1]))
				select(selected)
		KEY_ENTER, KEY_KP_ENTER, KEY_E, KEY_SPACE:
			if not cur.is_empty() and cur[0] == "bag":
				ask_list(int(cur[1]), _relisted)
		_:
			return kc in [KEY_V, KEY_P, KEY_TAB, KEY_B, KEY_I]
	return true


func handle_mouse(e: InputEvent) -> void:
	if picker_open():
		return
	if e is InputEventMouseButton and e.pressed:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			select(selected - 1)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			select(selected + 1)


func select(i: int) -> void:
	var n := items().size()
	selected = clampi(i, 0, maxi(0, n - 1))
	_sig = ""
	_refresh()


# --- the page ----------------------------------------------------------------------------------

const PAPER := Color(0.99, 0.97, 0.93)
const INK := Color(0.2, 0.15, 0.12)
const SOFT := Color(0.45, 0.38, 0.33)
const ACCENT := Color(0.89, 0.45, 0.2)
const GOOD := Color(0.24, 0.55, 0.3)
const WARN := Color(0.75, 0.25, 0.18)


func _paper_box(border: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = PAPER
	sb.border_color = Color(0.25, 0.22, 0.2)
	sb.set_border_width_all(border)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin * 0.7
	sb.content_margin_bottom = margin * 0.6
	return sb


func _build_page() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 6
	_layer.visible = false
	add_child(_layer)
	_page = PanelContainer.new()
	_page.add_theme_stylebox_override("panel", _paper_box(3, 14))
	_layer.add_child(_page)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_page.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label(head, 22, ACCENT)
	title.text = SHOP_NAME
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rating = _label(head, 17, INK)
	_rating.autowrap_mode = TextServer.AUTOWRAP_OFF
	_rating.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sub = _label(col, 13, SOFT)
	var line := ColorRect.new()
	line.color = Color(0.89, 0.45, 0.2, 0.5)
	line.custom_minimum_size = Vector2(0, 2)
	col.add_child(line)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 5)
	_scroll.add_child(_list)
	_foot = _label(col, 12, SOFT)
	_foot.text = "↑ ↓ choose   ·   ← → price (Shift: by 25)   ·   X take it down   ·   Enter list a sweater   ·   Esc leave" # draft


func _label(parent: Node, size: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


static func _stars_text(r: float) -> String:
	var n := clampi(int(round(r)), 0, 5)
	return "★".repeat(n) + "☆".repeat(5 - n)


static func _hours_text(h: float) -> String:
	if h < 1.0:
		return "just now" if h >= 0.0 else "now"
	if h < 24.0:
		return "%d h" % int(h)
	return "%d d %d h" % [int(h / 24.0), int(fmod(h, 24.0))]


func _refresh() -> void:
	var r := screen_rect()
	_page.position = r.position
	_page.size = r.size
	var ls := listings()
	var sig := "%s|%s|%d|%d|%d" % [str(ls.map(func(l): return [l["id"], l["price"], l.get("views", 0)])), str(sold().map(func(o): return o["id"])), selected, int(now_h() * 2.0), Game.sweaters.size()]
	if sig == _sig:
		return
	_sig = sig
	_rating.text = "%s  %.1f  (%d sale%s)" % [_stars_text(rating()), rating(), reviews(), "" if reviews() == 1 else "s"]
	var sub := "Listed: %d of %d" % [ls.size(), max_listings()]
	if not sold().is_empty():
		sub += "  ·  to post: %d" % sold().size()
	if coming() > 0:
		sub += "  ·  coming in the morning post: %dc" % coming()
	_sub.text = sub
	for c in _list.get_children():
		c.queue_free()
	_rows.clear()
	if not sold().is_empty():
		_heading("Sold: post these from your mailbox")
		for o in sold():
			_order_row(o)
	_heading("Your shop")
	if ls.is_empty():
		var l := _label(_list, 14, SOFT)
		l.text = "Nothing listed yet. Pick a sweater below and set your price."
	var sel := 0
	for k in ls.size():
		_rows.append(_listing_row(k, ls[k], sel == selected))
		sel += 1
	_heading("From your wardrobe")
	if Game.sweaters.is_empty():
		var l2 := _label(_list, 14, SOFT)
		l2.text = "No sweaters in your wardrobe. Knit some at the rocking chair."
	for i in Game.sweaters.size():
		_rows.append(_bag_row(i, sel == selected))
		sel += 1
	if selected < _rows.size():
		_scroll.ensure_control_visible.call_deferred(_rows[selected])


func _heading(t: String) -> void:
	var l := _label(_list, 15, ACCENT)
	l.text = t


func _box(on_it: bool) -> PanelContainer:
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.92, 0.82) if on_it else Color(0.96, 0.93, 0.88)
	sb.border_color = ACCENT if on_it else Color(0.85, 0.8, 0.74)
	sb.set_border_width_all(2 if on_it else 1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	box.add_theme_stylebox_override("panel", sb)
	_list.add_child(box)
	return box


func _pic(parent: Node, design: String) -> void:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(52, 52)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture = thumb(design)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(tr)


func _small(t: String, f: Callable, disabled := false) -> Button:
	var b := Button.new()
	b.text = t
	b.disabled = disabled
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(f)
	return b


func _order_row(o: Dictionary) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_box(false).add_child(h)
	_pic(h, str(o.get("design", "")))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(col)
	var a := _label(col, 15, INK)
	a.text = "%s bought %s" % [o.get("who", ""), _name_of(o)]
	var left := hours_left(o)
	var b := _label(col, 12, SOFT if left > ship_hours() * 0.25 else WARN)
	b.text = "\"%s\"  ·  post within %s  ·  posting now scores %s" % [o.get("note", ""), _hours_text(maxf(0.0, left)), _stars_text(score_for(o))]
	var p := _label(h, 18, GOOD)
	p.text = "%dc" % int(o.get("price", 0))


func _listing_row(k: int, l: Dictionary, on_it: bool) -> Control:
	var box := _box(on_it)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	box.add_child(h)
	_pic(h, str(l.get("design", "")))
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 1)
	h.add_child(col)
	var st := int(l.get("stars", 1))
	var t := str(l.get("tier", "common"))
	var a := _label(col, 15, INK)
	a.text = "%s  ·  %s" % [str(Sweaters.design(str(l.get("design", ""))).get("name", "Sweater")), Tiers.label(t, st)]
	var b := _label(col, 12, SOFT)
	b.text = "Listed %s ago  ·  %d view%s  ·  worth about %dc" % [_hours_text(now_h() - float(l.get("listed", now_h()))), int(l.get("views", 0)), "" if int(l.get("views", 0)) == 1 else "s", value_of(st, t)]
	var c := _label(col, 12, GOOD if expected_hours(int(l["price"]), st, t) <= 30.0 else WARN)
	c.text = odds_text(int(l["price"]), st, t)
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	h.add_child(right)
	right.add_child(_small("−", func():
		selected = k
		reprice(k, -step())))
	var p := _label(right, 18, ACCENT)
	p.autowrap_mode = TextServer.AUTOWRAP_OFF
	p.custom_minimum_size = Vector2(64, 0)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.text = "%dc" % int(l["price"])
	right.add_child(_small("+", func():
		selected = k
		reprice(k, step())))
	right.add_child(_small("Take down", func():
		unlist(k)
		select(selected)))
	return box


func _bag_row(i: int, on_it: bool) -> Control:
	var box := _box(on_it)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	box.add_child(h)
	var d := str(Game.sweater_designs[i]) if i < Game.sweater_designs.size() else ""
	_pic(h, d)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(col)
	var a := _label(col, 15, INK)
	a.text = "%s  ·  %s" % [str(Sweaters.design(d).get("name", "Sweater")), Game.sweater_label(i)]
	var b := _label(col, 12, SOFT)
	b.text = "Worth about %dc%s" % [value_of(int(Game.sweaters[i]), Game.tier_of(i)), "  ·  you're wearing it" if d == Game.worn_design else ""]
	var why := list_problem(i)
	h.add_child(_small("List…", _list_row.bind(i), why != ""))
	return box


func _list_row(i: int) -> void:
	selected = listings().size() + i
	ask_list(i, _relisted)


func _relisted(_ok: bool) -> void:
	_sig = ""
