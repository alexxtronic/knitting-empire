extends Node
## What she grows is what she eats, stores and sells (Alex, 2026-12-01: "right now we don't have
## much to do with the food we grow").
##
## - Ten crops (data/crops.json). The dearer ones have rarer seeds (Steve has them only some days:
##   "stock"), take longer, and give back more energy and hunger; the two rarest also keep her warm
##   or happy for days after one ("warm_days", "happy_days": Game.flags["food_buff"]).
## - Eating: the number key of the hotbar square a food is in, or a right-click on it in the bar or
##   the bag, eats one (hud.gd Slot.food; main.eat_item() comes here).
## - The storage crate stands outside her house by the door (CRATE_POS). It holds up to `cap`
##   pieces of food (Game.flags["crate"] = {id: n}). A click on it puts her food in or takes it out.
## - Selling: with food in the crate, anyone in town can be told to come and get some
##   ("Offer food from your crate" in their menu, once a day each). They say what they'll take and
##   pay "sell" coins apiece, left in the crate when they've collected it `pickup_hours` later
##   (Game.flags["crate_orders"], Game.flags["crate_asked"] = {vid: day}). Nobody is seen walking
##   over for it yet: the food goes and the coins come.
##
## Every name, line and number is a DRAFT until Alex approves it (turnips 5c and pumpkins 15c are his).

const Data = preload("res://scripts/data.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Hud = preload("res://scripts/hud.gd")
const EmpireGoals = preload("res://scripts/empire_goals.gd")

const MODEL := "res://assets/props/storage_crate.glb"
const CRATE_POS := Vector3(8.56, 0.0, 4.32) # against the house's east wall, just past the front door (the other side has the sunflowers and a lamp post)
const CRATE_YAW := PI * 0.5 # its front to the yard
const CRATE_SIZE := Vector2(0.8, 1.22) # on the ground, x by z, as it stands
const HINT := "press its number, or right-click it, to eat one"

static var CROPS: Dictionary = Data.crops()
static var CFG: Dictionary = Data.load_json("crops").get("crate", {})

var main: Node
var crate: Crate
var _t := 0.0


## The crate by her door: a click lists what food.gd offers.
class Crate extends Node3D:
	var food: Node

	func display_name() -> String:
		return "Storage crate"

	func ke_actions() -> Array:
		return food.crate_rows()

	func ke_action(id: String) -> void:
		food.crate_action(id)

	func stand_point() -> Vector3:
		return global_position + Vector3(0.95, 0.0, 0.0)


# --- the foods -----------------------------------------------------------------------------------

static func is_food(item: String) -> bool:
	return CROPS.has(item) and (CROPS[item] as Dictionary).has("food")


static func info(item: String) -> Dictionary:
	return CROPS.get(item, {})


static func one(item: String) -> String:
	return str(info(item).get("one", item.capitalize()))


static func price(item: String) -> int:
	return int(info(item).get("sell", 0))


static func cfg(key: String, fallback: Variant) -> Variant:
	return CFG.get(key, fallback)


## What eating one gives, in words: "+4 energy, +8 hunger".
static func gives(item: String) -> String:
	var d := info(item)
	var parts: Array = ["+%d energy" % int(d.get("energy", 0)), "+%d hunger" % int(d.get("food", 0))]
	if int(d.get("happiness", 0)) > 0:
		parts.append("+%d happiness" % int(d["happiness"]))
	if float(d.get("warm_days", 0)) > 0.0:
		parts.append("warm for %s" % _days(float(d["warm_days"])))
	if float(d.get("happy_days", 0)) > 0.0:
		parts.append("happy for %s" % _days(float(d["happy_days"])))
	return ", ".join(parts)


static func _days(n: float) -> String:
	return "a day" if is_equal_approx(n, 1.0) else "%d days" % int(round(n))


## Tells the bag and the hotbar what the foods are called and that they're eaten from the hand.
static func register() -> void:
	for id in CROPS:
		var d: Dictionary = CROPS[id]
		var c: Array = d.get("color", [0.8, 0.7, 0.5])
		var col := Color(float(c[0]), float(c[1]), float(c[2]))
		if not Hud.Slot.ITEM_INFO.has(id):
			Hud.Slot.extra[id] = [one(str(id)), col]
		if not Hud.Slot.ITEM_INFO.has(str(id) + "_seeds"):
			Hud.Slot.extra[str(id) + "_seeds"] = ["%s seeds" % one(str(id)), col.lerp(Color(0.95, 0.9, 0.8), 0.45)]
		if is_food(str(id)):
			Hud.Slot.food[id] = "%s (%s)" % [HINT, gives(str(id))]
	Hud.Slot.food["pastry"] = HINT
	Hud.Slot.food["coffee"] = "press its number, or right-click it, to drink it (+40 energy, +40 hunger, warmth)"


func now() -> float:
	return Game.day * 24.0 + Game.hour


# --- eating --------------------------------------------------------------------------------------

## She eats one from her bag. False if she can't or needn't just now.
func eat(item: String) -> bool:
	if not is_food(item) or not Game.has_item(item):
		return false
	if main != null and (main.player.busy or main.story.is_playing() or main.sleeping):
		return false
	var d := info(item)
	var lasting := float(d.get("warm_days", 0)) > 0.0 or float(d.get("happy_days", 0)) > 0.0
	if Game.energy >= 99.5 and Game.fullness >= 99.5 and not lasting:
		_toast("She isn't hungry or tired just now.")
		return false
	if not Game.take_item(item):
		return false
	Game.add_need("energy", float(d.get("energy", 0)))
	Game.add_need("fullness", float(d.get("food", 0)))
	Game.add_need("happiness", float(d.get("happiness", 0)) + 1.0)
	var buff: Dictionary = Game.flag("food_buff", {}).duplicate()
	for pair in [["warm_days", "warm"], ["happy_days", "happy"]]:
		var days := float(d.get(pair[0], 0))
		if days > 0.0:
			buff[pair[1]] = maxf(float(buff.get(pair[1], 0.0)), now() + days * 24.0)
	if not buff.is_empty():
		Game.set_flag("food_buff", buff)
	if main != null:
		main.hud.click("ui_open")
	_toast("Ate %s %s. (%s)" % [_a(one(item)), one(item).to_lower(), gives(item)])
	return true


static func _a(word: String) -> String:
	return "an" if word.left(1).to_lower() in ["a", "e", "i", "o", "u"] else "a"


func _toast(text: String) -> void:
	if main != null:
		main.hud.show_toast(text)


## Hours left of a lasting food's warmth or happiness ("warm" | "happy"), 0 when it has worn off.
func buff_left(kind: String) -> float:
	return maxf(0.0, float(Game.flag("food_buff", {}).get(kind, 0.0)) - now())


## main.warmth_target() passes its answer through here: an ember pepper keeps her warm anywhere.
func warm(target: float) -> float:
	return maxf(target, float(cfg("warm_floor", 78))) if buff_left("warm") > 0.0 else target


# --- seeds ---------------------------------------------------------------------------------------

## Whether Steve has this crop's seeds today: the rare ones only some days (the same all day).
static func in_stock(crop: String, day := -1) -> bool:
	var chance := float(info(crop).get("stock", 1.0))
	if chance >= 1.0:
		return true
	var d := Game.day if day < 0 else day
	return float(hash("%s/%d" % [crop, d]) % 1000) / 1000.0 < chance


## The rows a bare bed offers: every crop she has seeds for (turnips and pumpkins always, so she's
## told where seeds come from).
func plant_rows() -> Array:
	var rows: Array = []
	for crop in CROPS:
		if Game.count(str(crop) + "_seeds") > 0 or crop in ["turnip", "pumpkin"]:
			rows.append(main._plant_row(str(crop)))
	if rows.size() > 4:
		for r in rows:
			r["group"] = "Plant"
	return rows


# --- the crate -----------------------------------------------------------------------------------

## The vegetables heaped in the crate's model (its "food" part) show only while it holds food
## (Alex, 2026-12-02); empty, the open crate shows its bare floor.
func _show_food() -> void:
	if crate == null:
		return
	var heap := crate.find_child("food", true, false) as Node3D
	if heap != null:
		heap.visible = stored_n() > 0


func build(root: Node3D) -> Rect2:
	crate = Crate.new()
	crate.food = self
	crate.name = "StorageCrate"
	crate.position = CRATE_POS
	crate.rotation.y = CRATE_YAW
	root.add_child(crate)
	if Catalog.model(MODEL, crate) == null: # not built or imported yet: a plain box stands in
		Catalog.box(crate, Vector3(1.0, 0.6, 0.7), Vector3(0, 0.3, 0), Color(0.62, 0.44, 0.26))
		Catalog.box(crate, Vector3(1.06, 0.06, 0.76), Vector3(0, 0.63, 0), Color(0.5, 0.34, 0.2))
	_show_food()
	var body := StaticBody3D.new()
	body.collision_layer = 2
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.16, 0.8, 0.72)
	cs.shape = bs
	cs.position.y = 0.45
	body.add_child(cs)
	body.set_meta("target", crate)
	crate.add_child(body)
	return Rect2(CRATE_POS.x - CRATE_SIZE.x * 0.5, CRATE_POS.z - CRATE_SIZE.y * 0.5, CRATE_SIZE.x, CRATE_SIZE.y)


func stored() -> Dictionary:
	return Game.flag("crate", {})


func stored_n(item := "") -> int:
	var d := stored()
	if item != "":
		return int(d.get(item, 0))
	var n := 0
	for k in d:
		n += int(d[k])
	return n


func cap() -> int:
	return int(cfg("cap", 100))


func worth() -> int:
	var d := stored()
	var c := 0
	for k in d:
		c += int(d[k]) * price(str(k))
	return c


## How many pieces of food she's carrying.
func carried() -> int:
	var n := 0
	for id in CROPS:
		if is_food(str(id)):
			n += Game.count(str(id))
	return n


## Puts food from her bag in the crate, the dearest first, until it's full. Returns how many went in.
func put_all() -> int:
	var d: Dictionary = stored().duplicate()
	var room := cap() - stored_n()
	var ids: Array = CROPS.keys().filter(func(id): return is_food(str(id)) and Game.count(str(id)) > 0)
	ids.sort_custom(func(a, b): return price(str(a)) > price(str(b)))
	var went := 0
	for id in ids:
		var n := mini(Game.count(str(id)), room - went)
		if n <= 0:
			break
		if Game.take_item(str(id), n):
			d[id] = int(d.get(id, 0)) + n
			went += n
	if went > 0:
		Game.set_flag("crate", d)
	return went


## Takes every one of `item` (or at most `most`) she's free to take back out (what's been promised to someone stays).
func take_out(item: String, most := 0) -> int:
	var d: Dictionary = stored().duplicate()
	var n := int(d.get(item, 0)) - promised(item)
	if most > 0:
		n = mini(n, most)
	if n <= 0:
		return 0
	d[item] = int(d.get(item, 0)) - n
	if int(d[item]) <= 0:
		d.erase(item)
	Game.set_flag("crate", d)
	Game.add_item(item, n)
	return n


func crate_rows() -> Array:
	var rows: Array = []
	var held := stored_n()
	var have := carried()
	var room := cap() - held
	var put := {"id": "crate_put", "label": "Put your food in  (%d to store)" % mini(have, room), "enabled": have > 0 and room > 0}
	if have == 0:
		put["label"] = "Put your food in  (you're carrying none)"
	elif room <= 0:
		put["label"] = "Put your food in  (the crate is full)"
	rows.append(put)
	if held > 0: # one row opens the cards (shop_menu.gd), not one row a kind (Alex, 2026-12-05)
		rows.append({"id": "crate_menu", "label": "Take out food…  (%d inside)" % held, "enabled": true})
	else:
		rows.append({"id": "noop", "label": "Take out food…  (nothing inside)", "enabled": false})
	for o in orders():
		rows.append({"id": "noop", "label": "%s is coming for %d %s  (%dc)" % [str(o["name"]), int(o["n"]), _some(str(o["item"]), int(o["n"])), int(o["pay"])], "enabled": false})
	rows.append({"id": "noop", "label": "Holds %d of %d  (worth %dc in town)" % [held, cap(), worth()] if held > 0 else "Empty. Holds %d pieces of food to sell in town." % cap(), "enabled": false})
	return rows


## The cards of the "Take out food…" panel: a card a kind inside, with its picture and count.
func shop_rows() -> Array:
	var rows: Array = []
	var d := stored()
	for id in CROPS:
		var n := int(d.get(id, 0))
		if n <= 0:
			continue
		var free := n - promised(str(id))
		var extra := "%d inside · %dc each" % [n, price(str(id))]
		if free < n:
			extra += " · %d promised" % (n - free)
		rows.append({"id": "crate_take:" + str(id), "label": "%s  (%s)" % [str(CROPS[id]["name"]), extra], "enabled": free > 0,
			"shop": "Food", "item": str(id), "price": -1})
	return rows


## One piece out of the crate for the panel's click. Returns how many came out.
func shop_take(id: String) -> int:
	var item := id.trim_prefix("crate_take:")
	var n := take_out(item, 1)
	if n > 0:
		main.hud.click("ui_open")
	return n


func crate_action(id: String) -> void:
	if id == "crate_menu":
		main.shop_menu.open_provider(self, crate, "Take out food")
		return
	if id == "crate_put":
		var n := put_all()
		if n > 0:
			main.hud.click("ui_open")
			_toast("%d into the crate (%d of %d). Tell someone in town to come and buy some." % [n, stored_n(), cap()])
	elif id.begins_with("crate_take:"):
		var item := id.trim_prefix("crate_take:")
		var n := take_out(item)
		if n > 0:
			main.hud.click("ui_open")
			_toast("Took out %d %s." % [n, _some(item, n)])


static func _some(item: String, n: int) -> String:
	return one(item).to_lower() if n == 1 else str(info(item).get("name", item)).to_lower()


# --- selling from the crate ----------------------------------------------------------------------

func orders() -> Array:
	return Game.flag("crate_orders", [])


## How many of `item` in the crate are already spoken for.
func promised(item: String) -> int:
	var n := 0
	for o in orders():
		if str(o["item"]) == item:
			n += int(o["n"])
	return n


func asked_today(vid: String) -> bool:
	return int(Game.flag("crate_asked", {}).get(vid, -1)) == Game.day


## What `vid` would take from the crate today: {"item", "n", "pay"}, or {} with nothing free in it.
## Each person has their own taste for the day, and takes up to `max_take` of one thing.
func wants(vid: String) -> Dictionary:
	var free: Array = []
	var d := stored()
	for id in CROPS:
		if int(d.get(id, 0)) - promised(str(id)) > 0:
			free.append(str(id))
	if free.is_empty():
		return {}
	var roll := absi(hash("%s/%d/crate" % [vid, Game.day]))
	var item: String = free[roll % free.size()]
	var n := mini(1 + (roll / 7) % int(cfg("max_take", 3)), int(d.get(item, 0)) - promised(item))
	return {"item": item, "n": n, "pay": n * price(item)}


## The row in a townsperson's menu.
func rows_for(v) -> Array:
	if v == null or str(v.get("vid")) == "" or stored_n() == 0:
		return []
	var vid := str(v.vid)
	if asked_today(vid):
		return [{"id": "noop", "label": "Offer food from your crate  (asked today)", "enabled": false}]
	var w := wants(vid)
	if w.is_empty():
		return [{"id": "noop", "label": "Offer food from your crate  (it's all spoken for)", "enabled": false}]
	return [{"id": "crate_offer", "label": "Offer food from your crate  (%d %s · %dc)" % [int(w["n"]), _some(str(w["item"]), int(w["n"])), int(w["pay"])], "enabled": true}]


## She tells them to come and get it. Returns what they said ("" if nothing came of it).
func offer(v) -> String:
	var vid := str(v.vid)
	if asked_today(vid):
		return ""
	var w := wants(vid)
	if w.is_empty():
		return ""
	var list: Array = orders().duplicate()
	list.append({"vid": vid, "name": str(v.title), "item": w["item"], "n": w["n"], "pay": w["pay"], "at": now() + float(cfg("pickup_hours", 2.0))})
	Game.set_flag("crate_orders", list)
	var asked: Dictionary = Game.flag("crate_asked", {}).duplicate()
	asked[vid] = Game.day
	Game.set_flag("crate_asked", asked)
	var some := _some(str(w["item"]), int(w["n"]))
	var lines := ["%d %s? I'll come by your crate for them. %dc, left in the crate.", "Fresh from your garden? Put me down for %d %s. I'll leave %dc.", "I'll walk out for %d %s later. %dc, fair's fair."]
	return str(lines[absi(hash(vid)) % lines.size()]) % [int(w["n"]), some, int(w["pay"])]


## They've been: the food is gone from the crate and their coins are in it. Called for each order
## whose hour has come (and for all of them on a new day, so none is left hanging over a sleep).
func _collect(o: Dictionary) -> void:
	var d: Dictionary = stored().duplicate()
	var item := str(o["item"])
	var n := mini(int(o["n"]), int(d.get(item, 0)))
	if n <= 0:
		return
	d[item] = int(d[item]) - n
	if int(d[item]) <= 0:
		d.erase(item)
	Game.set_flag("crate", d)
	var pay := n * price(item)
	Game.coins += pay
	EmpireGoals.took("crate", pay)
	Game.add_stat(str(o["vid"]), "familiarity", int(cfg("friendship", 2)))
	if main != null:
		main.hud.coin_pop(pay)
		_toast("%s came for %d %s from your crate. (+%dc)" % [str(o["name"]), n, _some(item, n), pay])


func collect_due(all := false) -> int:
	var due: Array = []
	var keep: Array = []
	for o in orders():
		if all or now() >= float(o["at"]):
			due.append(o)
		else:
			keep.append(o)
	if due.is_empty():
		return 0
	Game.set_flag("crate_orders", keep)
	for o in due:
		_collect(o)
	return due.size()


func _process(delta: float) -> void:
	_t += delta
	if _t < 1.0:
		return
	_t = 0.0
	_show_food()
	if main != null and (main.story.is_playing() or main.sleeping):
		return
	collect_due()
	if buff_left("happy") > 0.0: # a honey melon's glow: her happiness doesn't sink under the floor
		Game.happiness = maxf(Game.happiness, float(cfg("happy_floor", 80)))
