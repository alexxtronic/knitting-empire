## "Buy from <Name>…" (Alex, 2026-12-02: "For any purchase I want it to be more like a menu. So users
## click on the person selling, it says (buy from NAME) when clicked it brings up a menu similar to
## build mode where we can see all available items for purchase ... Organize items by type").
##
## A seller's buying rows are still made by main._villager_actions(), each marked by main._shop() with
## its tab, the item its picture comes from and its price. The ring folds them into one row
## (collapse()); this panel shows them as Build & Buy's cards, a tab a kind, and a click on a card runs
## the row through main._villager_action(seller, id), so prices, daily limits, stock and the story's
## events (seeds_bought, yarn_bought, wood_bought) are exactly as they were. Shift-click buys up to
## SHIFT_BUY at once while the row stays open. Esc, the Close button, walking off or a story scene
## closes it. Every tab name is a draft.
class_name ShopMenu
extends PanelContainer

const Data = preload("res://scripts/data.gd")
const SHIFT_BUY := 5
const NAME_SIZE := 15 # card text, in canvas units (0.8 on screen at 1280 x 800); every line is at least the 13 the price lines need
const REACH := 6.0 # metres from the seller before it closes by itself

var hud
var main
var seller = null # the villager whose rows these are
var provider = null # not a seller: something with shop_rows() and shop_take(id) (the food crate's "Take out food…", food.gd)
var front = null # who she's buying from (a company's keeper sells their villager's goods), or the seller
var exclude: Array = [] # row ids or tabs left out (a keeper never sells a sheep)
var tab := ""
var _title: Label
var _tabs: HFlowContainer
var _grid: GridContainer
var _note: Label
var _sig := ""
var _tick := 0.0


func setup(h, m) -> void:
	hud = h
	main = m
	visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	_title = hud._label("", 20, hud.GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(hud._button("Close", close))
	vb.add_child(head)
	_tabs = HFlowContainer.new()
	_tabs.add_theme_constant_override("h_separation", 4)
	_tabs.add_theme_constant_override("v_separation", 4)
	_tabs.custom_minimum_size = Vector2(424, 0)
	vb.add_child(_tabs)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(424, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid = GridContainer.new()
	_grid.columns = 2
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_grid)
	vb.add_child(scroll)
	_note = hud._label("Click to buy one · Shift-click buys up to %d · Esc closes" % SHIFT_BUY, 11, Color(0.85, 0.8, 0.7))
	vb.add_child(_note)
	add_child(vb)
	hud._place(self, 1.0, 1.0, Vector2(16, 96)) # where Build & Buy's panel stands


## The ring's rows: every row main._shop() marked goes, and one "Buy from <Name>…" stands in its
## place (where the first of them was).
static func collapse(rows: Array, v, id := "shop_open") -> Array:
	var out: Array = []
	var done := false
	for a in rows:
		if (a as Dictionary).has("shop"):
			if not done:
				done = true
				out.append({"id": id, "label": "Buy from %s…" % seller_name(v), "enabled": true})
		else:
			out.append(a)
	return out


static func seller_name(v) -> String:
	if v == null:
		return "them"
	var t = v.get("title")
	return str(t) if t != null and str(t) != "" else str(v.display_name())


func open(v, who = null, leave_out: Array = []) -> void:
	seller = v
	provider = null
	_note.text = "Click to buy one · Shift-click buys up to %d · Esc closes" % SHIFT_BUY
	front = who if who != null else v
	exclude = leave_out
	var tabs := _tab_names()
	if tabs.is_empty():
		return
	if not tabs.has(tab):
		tab = tabs[0]
	_title.text = "Buy from %s" % seller_name(front)
	_sig = ""
	visible = true
	_refresh()
	hud.click("ui_open")


## The food crate's panel (food.gd): the same cards, one tab of what's inside, a click takes one piece out.
func open_provider(p, at, title: String) -> void:
	provider = p
	seller = null
	_note.text = "Click to take one out · Shift-click takes up to %d · Esc closes" % SHIFT_BUY
	front = at
	exclude = []
	tab = ""
	var tabs := _tab_names()
	if tabs.is_empty():
		provider = null
		return
	tab = tabs[0]
	_title.text = title
	_sig = ""
	visible = true
	_refresh()
	hud.click("ui_open")


func close() -> void:
	visible = false
	seller = null
	provider = null
	front = null


## The seller's marked rows, today's, less the ones left out.
func rows() -> Array:
	if provider != null:
		return provider.shop_rows()
	if seller == null:
		return []
	var out: Array = main._villager_actions(seller).filter(func(a): return (a as Dictionary).has("shop") and not exclude.has(str(a["id"])) and not exclude.has(str(a["shop"])))
	if main.land != null and not main.land.rows_for(seller).is_empty() and not exclude.has("land_buy") and not exclude.has("Land"):
		var lc: Dictionary = Data.economy().get("land_sales", {})
		out.append({"id": "land_buy", "shop": "Land", "item": "", "price": -1, "enabled": true,
			"label": "Buy land  (opens the map · %sc + %sc a m²)" % [str(lc.get("fee", 40)), str(lc.get("per_m2", 1.5))]})
	return out


func _tab_names() -> Array:
	var out: Array = []
	for a in rows():
		if not out.has(str(a["shop"])):
			out.append(str(a["shop"]))
	return out


func tab_names() -> Array:
	return _tab_names()


func show_tab(t: String) -> void:
	tab = t
	_sig = ""
	_refresh()


## Buys a row the way the ring would have: the seller's own purchase code. `times` > 1 repeats it
## while the row stays open (shift-click).
func buy(id: String, times := 1) -> void:
	if provider != null: # a crate: one piece a click, five on shift, until it runs out
		for i in times:
			if provider.shop_take(id) <= 0:
				break
		_sig = ""
		_refresh()
		return
	if id == "land_buy": # one click: the shop shuts and the map opens in land mode (land.gd)
		var gary = seller
		close()
		main._villager_action(gary, "land_buy")
		return
	var snap: Dictionary = preload("res://scripts/item_reveal.gd").snap() # one screen for the whole click, shift-buy included
	for i in times:
		var row: Dictionary = {}
		for a in rows():
			if str(a["id"]) == id:
				row = a
		if row.is_empty() or not bool(row.get("enabled", true)) or id == "noop":
			break
		var c0: int = Game.coins
		main._villager_action(seller, id)
		if Game.coins == c0:
			break # it didn't go through (a limit the row didn't show)
		if not visible:
			break # the purchase started a scene or took her elsewhere
	preload("res://scripts/item_reveal.gd").grant(snap, "shop")
	_sig = ""
	_refresh()


## Why a card is greyed, in a few words: the row's own reason, or how many coins she's short.
static func why(a: Dictionary) -> String:
	if bool(a.get("enabled", true)) and str(a["id"]) != "noop":
		return ""
	var p := int(a.get("price", -1))
	if p <= 0 and str(a["id"]) != "noop": # a row sold without its price: read it from the label ("(500c · ...")
		var rx := RegEx.new()
		rx.compile("\\(([0-9,]+)c")
		var mt := rx.search(str(a.get("label", "")))
		if mt != null:
			p = int(mt.get_string(1).replace(",", ""))
	if p > 0 and Game.coins < p:
		return "Need %dc more" % (p - Game.coins)
	var l := str(a.get("label", ""))
	if l.contains("promised") and str(a["id"]).begins_with("crate_take:"):
		return "All promised"
	var i := l.find("(")
	return l.substr(i + 1).trim_suffix(")") if i >= 0 and str(a["id"]) == "noop" else ("Not enough coins" if p > 0 or l.contains("c)") else "Not now")


## A card's name and its price line, from the row's own label ("Buy 3 lamb wool  (20c · 2 left today)").
static func card_text(a: Dictionary) -> Array:
	var l := str(a.get("label", ""))
	var i := l.find("  (")
	var name := (l.substr(0, i) if i >= 0 else l).trim_prefix("Buy ")
	for art in ["a ", "an "]: # "Buy a axe" reads as "A axe" on a card: the card names the thing alone
		if name.begins_with(art):
			name = name.trim_prefix(art)
	var rest := l.substr(i + 3).trim_suffix(")") if i >= 0 else ""
	if str(a["id"]) == "noop":
		rest = ""
	return [name.left(1).to_upper() + name.substr(1), rest]


func _process(dt: float) -> void:
	if not visible:
		return
	if (provider == null and (seller == null or not is_instance_valid(seller))) or main.story.is_playing() or main.sleeping \
			or (front != null and is_instance_valid(front) and main.player.position.distance_to(front.global_position) > REACH):
		close()
		return
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.25
		_refresh()


func _refresh() -> void:
	var all := rows()
	var tabs := _tab_names()
	if tabs.is_empty():
		close()
		return
	if not tabs.has(tab):
		tab = tabs[0]
	var sig := "%s|%d|" % [tab, Game.coins]
	for a in all:
		sig += "%s%s%s;" % [a["id"], a["label"], a["enabled"]]
	if sig == _sig:
		return
	_sig = sig
	for c in _tabs.get_children():
		c.queue_free()
	var group := ButtonGroup.new()
	for t in tabs:
		var b: Button = hud._button(t, show_tab.bind(t))
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = t == tab
		_tabs.add_child(b)
	for c in _grid.get_children():
		c.queue_free()
	for a in all:
		if str(a["shop"]) != tab:
			continue
		_grid.add_child(_card(a))


func _card(a: Dictionary) -> Button:
	var txt := card_text(a)
	var reason := why(a)
	var lines: Array = [txt[0]]
	for part in str(txt[1]).split(" · "): # one short line each, so a long card wraps inside its box
		if part != "":
			lines.append(part)
	if reason != "" and not str(txt[1]).contains(reason):
		lines.append(reason)
	var id := str(a["id"])
	var b := Button.new()
	b.text = "\n".join(lines)
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(206, 176)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 64)
	b.add_theme_font_size_override("font_size", NAME_SIZE)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.clip_text = true
	b.tooltip_text = str(a.get("label", ""))
	var item := str(a.get("item", ""))
	if item != "":
		b.icon = load("res://scripts/hud.gd").Slot.icon(item)
	b.disabled = reason != ""
	b.set_meta("row", id)
	b.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not b.disabled:
			hud.click()
			buy(id, SHIFT_BUY if e.shift_pressed else 1)
			b.accept_event())
	return b


## The cards on the open tab (for the check): row id -> the card.
func cards() -> Dictionary:
	var out := {}
	for c in _grid.get_children():
		if not c.is_queued_for_deletion():
			out[str(c.get_meta("row", ""))] = c
	return out


## Every card on the open tab in order (greyed ones that share the id "noop" included).
func card_list() -> Array:
	return _grid.get_children().filter(func(c): return not c.is_queued_for_deletion())
