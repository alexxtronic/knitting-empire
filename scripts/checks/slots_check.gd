extends RefCounted
## --only=slots: ten save slots (save_slots.gd; Alex, 2026-12-10). Slot 1 is the save file the game
## always had and slot n its _n twin; an empty slot says so and a used one says its act, day, coins,
## sweaters, animals and play time; the panel lists all ten in each mode, the slot in use marked and
## not deletable; "Save to a slot" writes this farm into another slot and carries on there, the old
## slot keeping its last save; Delete takes a slot's save and backups; the Esc menu and the title have
## their buttons. Works on a save path of its own and puts everything back. Saves 99_slots_*.png.

const SaveSlots = preload("res://scripts/save_slots.gd")

var m: Node


func _c(label: String, ok: bool) -> void:
	m._check("slots: " + label, ok)


func run(main_node: Node) -> void:
	m = main_node
	var keep_base: String = SaveSlots.base
	var keep_path: String = Game.save_path
	var keep_cur: int = SaveSlots._cur
	SaveSlots.base = "user://slotcheck_save"
	for n in range(1, SaveSlots.COUNT + 1):
		SaveSlots.clear(n)
	SaveSlots._cur = 1
	_c("ten slots, slot 1 the old save file's name (%s, %s)" % [SaveSlots.path(1), SaveSlots.path(10)],
		SaveSlots.COUNT >= 10 and SaveSlots.path(1).ends_with("slotcheck_save.json") and SaveSlots.path(10).ends_with("slotcheck_save_10.json"))
	_c("all empty to start (any_used %s, first free %d)" % [SaveSlots.any_used(), SaveSlots.first_free()], not SaveSlots.any_used() and SaveSlots.first_free() == 1)

	# this farm into slot 1, then "Save to a slot" 4
	Game.save_path = SaveSlots.path(1)
	m._save_game()
	var s1: Dictionary = SaveSlots.summary(1)
	_c("a used slot says what's in it (\"%s\", \"%s\")" % [s1["text"], s1["saved"]],
		s1["used"] and ("Day %d" % Game.day) in str(s1["text"]) and ("Act %d" % Game.act) in str(s1["text"]) and "played" in str(s1["text"]) and str(s1["saved"]).begins_with("Saved"))
	_c("an empty one says Empty", str(SaveSlots.summary(2)["text"]) == "Empty")
	var coins0: int = Game.coins
	m.slot_chosen("save", 4)
	_c("saving to slot 4 writes it and carries on there (current %d, path %s)" % [SaveSlots.current(), Game.save_path],
		SaveSlots.used(4) and SaveSlots.current() == 4 and Game.save_path == SaveSlots.path(4))
	Game.coins = coins0 + 777
	m._save_game()
	var d1 = JSON.parse_string(FileAccess.get_file_as_string(SaveSlots.path(1)))
	var d4 = JSON.parse_string(FileAccess.get_file_as_string(SaveSlots.path(4)))
	_c("playing on saves to slot 4 and slot 1 keeps its last save (%s, %s)" % [str(d1.get("coins")), str(d4.get("coins"))],
		int(d1.get("coins", -1)) == coins0 and int(d4.get("coins", -1)) == coins0 + 777)
	Game.coins = coins0

	# the panel
	var ui = m.slots_ui
	for md in ["load", "new", "save"]:
		ui.open(md)
		await m._wait(0.2)
		_c("the %s panel lists %d slots" % [md, ui._rows.get_child_count()], ui.visible and ui._rows.get_child_count() == SaveSlots.COUNT)
		if md == "load":
			await m._shot("99_slots_load.png")
	var cur_row: Node = ui._rows.get_child(3)
	var del_btn: Button = null
	for b in cur_row.find_children("*", "Button", true, false):
		if (b as Button).text == "Delete":
			del_btn = b
	_c("the slot in use is marked and can't be deleted", del_btn != null and del_btn.disabled and "playing now" in (cur_row.find_children("*", "Label", true, false)[0] as Label).text)
	_c("panel_open() counts it", m.panel_open())
	await m._key_tap(KEY_ESCAPE)
	await m._wait(0.2)
	_c("Esc closes it, and doesn't open the Esc menu behind it", not ui.visible and not m.hud.game_menu.visible)
	SaveSlots.clear(1)
	_c("Delete takes slot 1's save and its backups", not SaveSlots.used(1) and not FileAccess.file_exists(SaveSlots.path(1) + ".prev"))
	m.slot_chosen("load", 4)
	_c("choosing a slot to load makes it the one in use (the reload itself is skipped in the autotest)", SaveSlots.current() == 4)

	# the buttons
	var texts: Array = m.hud.game_menu.find_children("*", "Button", true, false).map(func(b): return (b as Button).text)
	_c("the Esc menu has Save to a slot, Load Game and New Game (%s)" % str(texts.filter(func(t): return "slot" in t or "Game" in t)),
		texts.has("Save to a slot…") and texts.has("Load Game…") and texts.has("New Game…"))
	_c("the title has Load Game", m.hud.title_load_btn != null and m.hud.title_load_btn.text == "Load Game")

	for n in range(1, SaveSlots.COUNT + 1):
		SaveSlots.clear(n)
	SaveSlots.base = keep_base
	SaveSlots._cur = keep_cur
	Game.save_path = keep_path
	await m._wait(0.1)
