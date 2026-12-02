class_name KnitCraft
extends Control
## The knit menu (Alex, 2026-12-02): "Knit…" on the rocking chair opens it. She picks what to knit
## (a sweater, or a scarf for the dog once Act 1 is done), then fills the slots from her yarn, shown
## as cards by kind and by star (a click adds one unit, a click on a slot empties it). A meter along
## the bottom shows, live, the chance of each grade and the stars the knit will have. Then she
## chooses: "Knit on autopilot" (rolled from those odds behind the skip bar) or "Play the knitting
## game" (the game's grade shifts the odds, up for a good game, a little down for a poor one; then
## rolled). main.gd does the knitting (_begin_craft, _finish_craft); this is the page and the maths.
##
## The odds are data (data/knit.json "craft", its _about says how they're read). Every chance is
## the chance of at least that grade. odds() is the one function both the meter and the roll use.
## Every line here is a DRAFT until Alex approves it.

const Data = preload("res://scripts/data.gd")
const KnitGame = preload("res://scripts/knit_game.gd")
const Stars = preload("res://scripts/stars.gd")

signal chosen(chair: Node, units: Array, scarf: bool, play: bool)

const GOLD := Color(0.95, 0.80, 0.46)
const TEXT := Color(0.97, 0.93, 0.85)
const DIM := Color(0.78, 0.72, 0.62)

var main: Node
var scarf := false
var slots: Array = [] # [{"id", "stars"}] or {} for an empty slot
var chair = null
var _panel: PanelContainer
var _kind_box: HBoxContainer
var _kind_btns := {}
var _cards: GridContainer
var _slot_box: HBoxContainer
var _meter: Control
var _stars_lbl: Label
var _note: Label
var _auto_btn: Button
var _play_btn: Button
var card_btns: Array = [] # [{"button", "id", "stars"}] (the checks press them)
var slot_btns: Array = []


# --- the maths ---------------------------------------------------------------------------------

static func cfg() -> Dictionary:
	return Data.load_json("knit").get("craft", {})


## The grade a unit of yarn is on its own: 1 for wool, a wild fibre's knit_floor.
static func unit_grade(id: String) -> int:
	if id == "wool":
		return 1
	var f: Dictionary = (Data.load_json("wildlife").get("fibres", {}) as Dictionary).get(id, {})
	return clampi(int(f.get("knit_floor", 1)), 1, 5)


## The rarest fibre in the slots ("" for plain wool): the sweater is tagged with it.
static func top_fibre(units: Array) -> String:
	var best := ""
	var g := 1
	for u in units:
		var id := str(u.get("id", ""))
		if id != "wool" and id != "" and (best == "" or unit_grade(id) > g):
			best = id
			g = unit_grade(id)
	return best


## The stars the knit will have: the units' average, to the nearest, a half going up (2,2,4 -> 3).
static func stars_of(units: Array) -> int:
	if units.is_empty():
		return 1
	var s := 0
	for u in units:
		s += clampi(int(u.get("stars", 1)), 1, 5)
	return clampi(int(floor((2.0 * s + units.size()) / (2.0 * units.size()))), 1, 5)


## The chance (0..100) of at least each grade, Common to Legendary, for these units in a knit of
## `n_slots`: the data's rows, the game's shift (game_rarity 1..5, 0 for autopilot), her needles'
## floor, a sore man's penalty and (for a sweater) the stars' floor.
static func odds(units: Array, n_slots: int, needle_floor := 1, penalty := 0, use_stars := true, game_rarity := 0) -> Array:
	var c := cfg()
	var plain: Array = c.get("plain", [100, 70, 40, 10, 2])
	var cum: Array = []
	for g in 5:
		cum.append(float(plain[g]))
	var fib := top_fibre(units)
	if fib != "":
		var top := unit_grade(fib)
		var n := 0
		for u in units:
			if str(u.get("id", "")) != "wool" and unit_grade(str(u.get("id", ""))) == top:
				n += 1
		var key := str(clampi(roundi(float(n) * 3.0 / float(maxi(n_slots, 1))), 1, 3))
		var row: Array = (c.get("with_fibre", {}) as Dictionary).get(key, [90, 80, 70, 15])
		for g in range(1, 6):
			var off := g - top
			var v := 0.0
			if off <= -1:
				v = float(row[0])
			elif off <= 2:
				v = float(row[off + 1])
			cum[g - 1] = maxf(cum[g - 1], v)
	if game_rarity > 0:
		var bonus: Array = c.get("game_bonus", [-5, 0, 5, 12, 20])
		var b := float(bonus[clampi(game_rarity, 1, bonus.size()) - 1])
		for g in range(1, 5):
			cum[g] = clampf(cum[g] + b, 0.0, 100.0)
	for g in clampi(needle_floor, 1, 5):
		cum[g] = 100.0
	if penalty > 0:
		var shifted: Array = []
		for g in 5:
			shifted.append(cum[g + penalty] if g + penalty < 5 else 0.0)
		cum = shifted
	if use_stars:
		for g in stars_of(units):
			cum[g] = 100.0
	cum[0] = 100.0
	for g in range(1, 5): # never more likely to be better
		cum[g] = minf(cum[g], cum[g - 1])
	return cum


## One draw from the odds: the highest grade whose chance the draw is under.
static func roll(cum: Array, seed_text: String) -> int:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(seed_text)
	var u := rng.randf() * 100.0
	var r := 1
	for g in range(1, 5):
		if u < float(cum[g]):
			r = g + 1
	return r


## The grade the odds make likeliest: the highest at 50% or more.
static func likely(cum: Array) -> int:
	var r := 1
	for g in 5:
		if float(cum[g]) >= 50.0:
			r = g + 1
	return r


# --- the page ----------------------------------------------------------------------------------

func setup(m: Node) -> void:
	main = m
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER)
	_panel.custom_minimum_size = Vector2(780, 0)
	add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var title := _label("Knit", 26, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_kind_box = HBoxContainer.new()
	head.add_child(_kind_box)
	for k in [["sweater", "Sweater"], ["scarf", "Scarf for the dog"]]:
		var b := Button.new()
		b.text = k[1]
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(set_kind.bind(k[0] == "scarf"))
		_kind_box.add_child(b)
		_kind_btns[k[0]] = b
	var close := Button.new()
	close.text = "✕"
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(close_menu)
	head.add_child(close)
	v.add_child(_label("Your yarn: click a ball to put it on the needles", 15, DIM))
	_cards = GridContainer.new()
	_cards.columns = 5
	_cards.add_theme_constant_override("h_separation", 8)
	_cards.add_theme_constant_override("v_separation", 8)
	v.add_child(_cards)
	v.add_child(_label("On the needles: click one to take it off", 15, DIM))
	_slot_box = HBoxContainer.new()
	_slot_box.add_theme_constant_override("separation", 10)
	_slot_box.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_slot_box)
	_meter = Control.new()
	_meter.custom_minimum_size = Vector2(740, 120)
	_meter.draw.connect(_draw_meter)
	v.add_child(_meter)
	var sr := HBoxContainer.new()
	v.add_child(sr)
	_stars_lbl = _label("", 18, GOLD)
	_stars_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sr.add_child(_stars_lbl)
	_note = _label("", 14, DIM)
	sr.add_child(_note)
	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 16)
	v.add_child(btns)
	_auto_btn = Button.new()
	_auto_btn.text = "Knit on autopilot"
	_auto_btn.focus_mode = Control.FOCUS_NONE
	_auto_btn.custom_minimum_size = Vector2(300, 48)
	_auto_btn.pressed.connect(confirm.bind(false))
	btns.add_child(_auto_btn)
	_play_btn = Button.new()
	_play_btn.text = "Play the knitting game"
	_play_btn.focus_mode = Control.FOCUS_NONE
	_play_btn.custom_minimum_size = Vector2(300, 48)
	_play_btn.pressed.connect(confirm.bind(true))
	btns.add_child(_play_btn)


func _label(t: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func n_slots() -> int:
	return int(main.scarves.wool()) if scarf else 3


## Opens it for this chair. With nothing but plain wool the slots are filled for her (Act 1's first
## knit is one button).
func open(c) -> void:
	chair = c
	scarf = false
	slots = []
	visible = true
	_set_slots()
	var fibres := _yarn().filter(func(y): return y["id"] != "wool")
	if fibres.is_empty():
		var wool := _yarn().filter(func(y): return y["id"] == "wool")
		wool.sort_custom(func(a, b): return int(a["stars"]) > int(b["stars"]))
		for y in wool:
			for i in int(y["n"]):
				add_unit("wool", int(y["stars"]))
	refresh()
	_panel.reset_size()
	_panel.position = (get_viewport_rect().size - _panel.size) * 0.5


func close_menu() -> void:
	visible = false
	chair = null


func set_kind(s: bool) -> void:
	scarf = s and Game.flag("act1_done") == true
	var keep := units()
	_set_slots()
	for u in keep:
		add_unit(str(u["id"]), int(u["stars"]))
	refresh()


func _set_slots() -> void:
	slots = []
	for i in n_slots():
		slots.append({})


func units() -> Array:
	return slots.filter(func(s): return not (s as Dictionary).is_empty())


## Her yarn by kind and star: [{"id", "stars", "n"}] with what's on the needles taken off.
func _yarn() -> Array:
	var out: Array = []
	var ids: Array = ["wool"] + main.wildlife.fibres().keys()
	for id in ids:
		if Game.count(id) <= 0:
			continue
		var c: Array = Game.star_counts(id)
		for s in range(5, 0, -1):
			var n := int(c[s - 1])
			for u in units():
				if u["id"] == id and int(u["stars"]) == s:
					n -= 1
			if int(c[s - 1]) > 0:
				out.append({"id": id, "stars": s, "n": n})
	return out


func add_unit(id: String, stars: int) -> bool:
	for y in _yarn():
		if y["id"] == id and int(y["stars"]) == stars and int(y["n"]) > 0:
			for i in slots.size():
				if (slots[i] as Dictionary).is_empty():
					slots[i] = {"id": id, "stars": stars}
					refresh()
					return true
	return false


func clear_slot(i: int) -> void:
	if i >= 0 and i < slots.size():
		slots[i] = {}
	refresh()


func ready_to_knit() -> bool:
	return units().size() == slots.size()


## The odds for what's on the needles now (main.knit_odds: her needles and a sore man's penalty).
func current_odds(game_rarity := 0) -> Array:
	return main.knit_odds(units(), scarf, game_rarity)


func refresh() -> void:
	if not visible:
		return
	var after_act1: bool = Game.flag("act1_done") == true
	_kind_btns["scarf"].visible = after_act1
	_kind_btns["sweater"].visible = after_act1
	_kind_btns["sweater"].button_pressed = not scarf
	_kind_btns["scarf"].button_pressed = scarf
	for ch in _cards.get_children():
		ch.queue_free()
	card_btns = []
	for y in _yarn():
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(140, 58)
		b.text = "%s\n%s  ×%d" % [main.wildlife.item_name(y["id"]) if y["id"] != "wool" else "Wool", Stars.text(int(y["stars"])), int(y["n"])]
		b.add_theme_font_size_override("font_size", 13)
		var tex := "res://assets/icons/%s.png" % y["id"]
		if ResourceLoader.exists(tex):
			b.icon = load(tex)
			b.expand_icon = false
			b.add_theme_constant_override("icon_max_width", 34)
		b.disabled = int(y["n"]) <= 0
		b.pressed.connect(add_unit.bind(str(y["id"]), int(y["stars"])))
		_cards.add_child(b)
		card_btns.append({"button": b, "id": y["id"], "stars": int(y["stars"])})
	for ch in _slot_box.get_children():
		ch.queue_free()
	slot_btns = []
	for i in slots.size():
		var s: Dictionary = slots[i]
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(170, 62)
		b.text = "empty" if s.is_empty() else "%s\n%s" % [main.wildlife.item_name(s["id"]) if s["id"] != "wool" else "Wool", Stars.text(int(s["stars"]))]
		b.pressed.connect(clear_slot.bind(i))
		_slot_box.add_child(b)
		slot_btns.append(b)
	var full := ready_to_knit()
	_auto_btn.disabled = not full
	_play_btn.disabled = not full
	var cum := current_odds()
	_stars_lbl.text = ("Stars: %s" % Stars.text(stars_of(units()))) if (not scarf and full) else ("Scarves don't keep stars" if scarf else "")
	var fib := top_fibre(units())
	_note.text = ("%s %s" % [main.wildlife.item_name(fib), "scarf" if scarf else "sweater"]) if fib != "" else ""
	if not full:
		_note.text = "Fill all %d slots" % slots.size()
	_meter.set_meta("cum", cum)
	_meter.set_meta("full", full)
	_meter.queue_redraw()


func _draw_meter() -> void:
	var cum: Array = _meter.get_meta("cum", [100, 0, 0, 0, 0])
	var full: bool = _meter.get_meta("full", false)
	var font := ThemeDB.fallback_font
	var w := _meter.size.x / 5.0
	for g in 5:
		var x := g * w
		var col: Color = KnitGame.rarity_color(g + 1)
		var bar := Rect2(x + 10, 30, w - 20, 22)
		_meter.draw_rect(bar, Color(0.18, 0.14, 0.12))
		var p: float = float(cum[g]) if full else 0.0
		_meter.draw_rect(Rect2(bar.position, Vector2(bar.size.x * p / 100.0, bar.size.y)), col)
		_meter.draw_rect(bar, Color(0.45, 0.33, 0.22), false, 1.5)
		_meter.draw_string(font, Vector2(x, 20), KnitGame.rarity_name(g + 1), HORIZONTAL_ALIGNMENT_CENTER, w, 15, col)
		_meter.draw_string(font, Vector2(x, 82), ("%d%%" % roundi(p)) if full else "–", HORIZONTAL_ALIGNMENT_CENTER, w, 22, TEXT)
	_meter.draw_string(font, Vector2(0, 112), "The chance of at least each grade", HORIZONTAL_ALIGNMENT_CENTER, _meter.size.x, 13, DIM)


## Knit what's on the needles: on autopilot, or playing the game for better odds.
func confirm(play: bool) -> void:
	if not ready_to_knit():
		return
	var u := units()
	var s := scarf
	var c = chair
	close_menu()
	chosen.emit(c, u, s, play)


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if e is InputEventKey:
		var k := e as InputEventKey
		if k.pressed and not k.echo:
			if k.keycode == KEY_ESCAPE:
				close_menu()
			elif k.keycode in [KEY_ENTER, KEY_KP_ENTER] and ready_to_knit():
				confirm(false)
		get_viewport().set_input_as_handled()
