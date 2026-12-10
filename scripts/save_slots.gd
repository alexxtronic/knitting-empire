extends PanelContainer
## Save slots (Alex, 2026-12-10: "add multiple save files so we can save in more than one slot, at
## least 10"). Ten slots: slot 1 is the save file the game always had (user://knitting_empire_save.json,
## so every existing save is slot 1), slot n is knitting_empire_save_<n>.json. Each has its own backups
## (main.write_save(): .prev and .day1..3). The slot in use is kept in user://settings.cfg [saves] slot.
## This panel lists them, each with a line about the farm in it, and does one of three things:
## "load" (play that slot), "new" (start a new game in that slot) and "save" (save this game into that
## slot and carry on in it). main.gd does the switching (open_slots(), slot_chosen()).

signal chosen(mode: String, slot: int)

const COUNT := 10
const SETTINGS := "user://settings.cfg"
const SUFFIXES := ["", ".prev", ".day1", ".day2", ".day3", ".tmp"]

static var base := "user://knitting_empire_save" # the checks point it at a path of their own
static var persist := true # the slot in use is written to settings.cfg (not in the autotest)
static var _cur := -1

var hud: Node
var mode := "load"
var _title: Label
var _note: Label
var _rows: VBoxContainer


## The save file of slot n (1..COUNT).
static func path(n: int) -> String:
	return base + ".json" if n <= 1 else base + "_%d.json" % n


static func current() -> int:
	if _cur < 0:
		_cur = 1
		var cf := ConfigFile.new()
		if persist and cf.load(SETTINGS) == OK:
			_cur = clampi(int(cf.get_value("saves", "slot", 1)), 1, COUNT)
	return _cur


static func set_current(n: int) -> void:
	_cur = clampi(n, 1, COUNT)
	if persist:
		var cf := ConfigFile.new()
		cf.load(SETTINGS)
		cf.set_value("saves", "slot", _cur)
		cf.save(SETTINGS)


static func used(n: int) -> bool:
	return FileAccess.file_exists(path(n))


static func any_used() -> bool:
	for n in range(1, COUNT + 1):
		if used(n):
			return true
	return false


## The first slot with nothing in it, or 0.
static func first_free() -> int:
	for n in range(1, COUNT + 1):
		if not used(n):
			return n
	return 0


## Deletes slot n's save and its backups.
static func clear(n: int) -> void:
	var p := ProjectSettings.globalize_path(path(n))
	for s in SUFFIXES:
		if FileAccess.file_exists(p + s):
			DirAccess.remove_absolute(p + s)


## One line about the farm in slot n ({"used", "text", "saved"}).
static func summary(n: int) -> Dictionary:
	if not used(n):
		return {"used": false, "text": "Empty", "saved": ""}
	var p := path(n)
	var saved := _when(FileAccess.get_modified_time(p))
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(d) != TYPE_DICTIONARY:
		return {"used": true, "text": "Can't be read: loading it tries its backups", "saved": saved}
	var fl: Dictionary = d.get("flags", {}) if d.get("flags", {}) is Dictionary else {}
	var act := int(d.get("act", 1))
	var animals := int(d.get("sheep_count", 0)) + ((fl.get("penned", []) as Array).size() if fl.get("penned", []) is Array else 0)
	var secs := int(fl.get("play_secs", 0))
	var parts := ["Act %d" % act, "Day %d" % int(d.get("day", 1)), _coins(int(d.get("coins", 0)))]
	parts.append("%d sweater%s knitted" % [int(d.get("knit_xp", 0)), "" if int(d.get("knit_xp", 0)) == 1 else "s"])
	parts.append("%d animal%s" % [animals, "" if animals == 1 else "s"])
	parts.append("%dh %02dm played" % [secs / 3600, (secs / 60) % 60])
	return {"used": true, "text": "  ·  ".join(parts), "saved": saved}


static func _coins(c: int) -> String:
	var s := str(absi(c))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if c < 0 else "") + s + out + "c"


static func _when(unix: int) -> String:
	if unix <= 0:
		return ""
	var local := unix + int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var t := Time.get_datetime_dict_from_unix_time(local)
	var months := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "Saved %d %s %d, %02d:%02d" % [int(t["day"]), months[int(t["month"]) - 1], int(t["year"]), int(t["hour"]), int(t["minute"])]


# --- the panel ---------------------------------------------------------------------------------------

func setup(h: Node) -> void:
	hud = h
	name = "SaveSlots"
	add_theme_stylebox_override("panel", hud._sb(Color(0.13, 0.10, 0.08, 0.97), 12, hud.GOLD, 16.0))
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	add_child(vb)
	var head := HBoxContainer.new()
	_title = hud._label("", 22, hud.GOLD)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	head.add_child(hud._button("Close", close))
	vb.add_child(head)
	_note = hud._label("", 13, Color(hud.TEXT, 0.7))
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.x = 720.0
	vb.add_child(_note)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(740, 560)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	vb.add_child(scroll)
	visible = false
	hud.root.add_child(self)
	hud._place(self, 0.5, 0.5, Vector2.ZERO)


## Opens the list: "load", "new" or "save". `in_game` is false on the title screen.
func open(m: String, in_game := true) -> void:
	mode = m
	match mode:
		"load":
			_title.text = "Load a game"
			_note.text = "Your farm is saved before another one loads." if in_game else "Choose a farm to play."
		"new":
			_title.text = "Start a new game"
			_note.text = "Choose a slot for the new farm. An empty one keeps every farm you have."
		"save":
			_title.text = "Save to a slot"
			_note.text = "This farm is saved into the slot you choose, and you carry on playing it there. The slot it was in keeps its last save."
	refresh()
	visible = true
	move_to_front()
	reset_size()
	hud.click("ui_open")


func close() -> void:
	visible = false


func refresh() -> void:
	for c in _rows.get_children():
		_rows.remove_child(c)
		c.queue_free()
	var cur := current()
	for n in range(1, COUNT + 1):
		_rows.add_child(_row(n, cur))


func _row(n: int, cur: int) -> Control:
	var sm := summary(n)
	var is_used: bool = sm["used"]
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", hud._sb_flat(Color(0.22, 0.17, 0.13, 0.95) if n != cur else Color(0.30, 0.23, 0.15, 0.98), 8,
		hud.GOLD if n == cur else Color(0, 0, 0, 0), 10.0))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	box.add_child(hb)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	var head: Label = hud._label("Slot %d%s" % [n, "  ·  playing now" if n == cur and is_used else ""], 16, hud.GOLD)
	info.add_child(head)
	var line: Label = hud._label(str(sm["text"]), 14, hud.TEXT if is_used else Color(hud.TEXT, 0.5))
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size.x = 470.0
	info.add_child(line)
	if str(sm["saved"]) != "":
		info.add_child(hud._label(str(sm["saved"]), 12, Color(hud.TEXT, 0.55)))
	hb.add_child(info)
	var act: Button
	match mode:
		"load":
			act = hud._button("Load", func(): chosen.emit("load", n))
			act.disabled = not is_used
		"new":
			if is_used:
				act = hud._button("Start here", func(): pass)
				act.pressed.connect(hud._confirm_then.bind(act, "Click again: lose it", func(): chosen.emit("new", n)))
			else:
				act = hud._button("Start here", func(): chosen.emit("new", n))
		"save":
			if n == cur:
				act = hud._button("Save", func(): chosen.emit("save", n))
			elif is_used:
				act = hud._button("Save here", func(): pass)
				act.pressed.connect(hud._confirm_then.bind(act, "Click again: replace it", func(): chosen.emit("save", n)))
			else:
				act = hud._button("Save here", func(): chosen.emit("save", n))
	act.custom_minimum_size = Vector2(150, 38)
	act.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(act)
	var del: Button = hud._button("Delete", func(): pass)
	del.pressed.connect(hud._confirm_then.bind(del, "Click again", func():
		clear(n)
		refresh()))
	del.disabled = not is_used or n == cur # the farm being played can't be deleted from under it
	del.tooltip_text = "The farm you're playing can't be deleted" if n == cur and is_used else "Delete this save and its backups"
	del.custom_minimum_size = Vector2(90, 38)
	del.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(del)
	box.set_meta("slot", n)
	return box


func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
