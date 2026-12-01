extends RefCounted
## --only=giant: the giant of Larkspur Downs (scripts/giant.gd, data/giant.json, 2026-12-01).
## He stands on open ground walkable to from the farm, in his own model with one real eye (its blink
## and RightEye), at about three metres; before Act 1 is done his menu is Talk alone; after it, asking
## where the cashmere goats graze is greyed while she's short, then paid (the flag, the coins, a gold
## circle on the minimap where the goat's area is); asking when they're out today pays for today's
## hours (Wildlife.goat_hours when the goat is in, else the fallback), once a day, and again the next
## day; the save keeps both. Saves 92_giant.png, 92_giant_face.png and 92_giant_minimap.png.
## Leaves the flags, the coins, the day and where she stood as it found them.

const GiantNpc = preload("res://scripts/giant.gd")
const Hamlets = preload("res://scripts/hamlets.gd")

var m: Node


func _reaches(a: Vector3, b: Vector3) -> bool:
	var path: Array = m._find_path(a, b)
	return not path.is_empty() and Vector2((path[path.size() - 1] as Vector3).x - b.x, (path[path.size() - 1] as Vector3).z - b.z).length() < 1.5


func _ids(rows: Array) -> Array:
	return rows.map(func(r): return str(r["id"]))


func _row(rows: Array, id: String) -> Dictionary:
	for r in rows:
		if str(r["id"]) == id:
			return r
	return {}


func run(main: Node) -> void:
	m = main
	var gc = m.giant
	var keep := {"flags": Game.flags.duplicate(true), "coins": Game.coins, "day": Game.day, "hour": Game.hour,
		"clock": Game.time_running, "pos": m.player.position}
	Game.time_running = false
	Game.hour = 11.0
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	for f in ["goat_area_known", "goat_hint", "giant_greeted"]:
		Game.flags.erase(f)
	GiantNpc.on = true
	var hamlets_were: bool = Hamlets.on
	Hamlets.on = true # he is Larkhill's keeper: the hamlets' keepers are built for this check
	m.hamlets.apply()
	var g = gc.giant
	var lark: Node3D = m.hamlets.node_of("larkhill")
	m._check("he is Larkhill's keeper (%s), and nobody else is" % (str(g.title) if g else "none"),
		g != null and g.hamlet_id == "larkhill" and m.hamlets.keepers.filter(func(k): return k.hamlet_id == "larkhill").size() == 1)
	# --- he stands
	var ok_stand: bool = g != null and m._walkable(m._cell(g.position))
	m._check("the giant stands on open ground on the downs (%s)" % (str(g.position) if g else "none"), ok_stand and g.position.x > 150.0 and g.position.z < -12.0)
	m._check("he can be walked to from the farm", g != null and _reaches(Vector3(10, 0, -3), g.position))
	var body = g.body if g else null
	var eyes_ok := false
	var height := 0.0
	if body != null:
		var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0] if not body.find_children("*", "Skeleton3D", true, false).is_empty() else null
		eyes_ok = sk != null and sk.find_bone("RightEye") >= 0 and sk.find_bone("LeftEye") < 0
		height = float(body.label_height) if "label_height" in body else 0.0
	m._check("in his own model with one real eye (RightEye only: %s), about 3 m tall (label %.2f m)" % [str(eyes_ok), height], eyes_ok and height > 2.6)
	# --- before Act 1 is done
	Game.flags.erase("act1_done")
	var rows: Array = g.ke_actions()
	m._check("before Act 1 is done his menu has nothing about the goats (%s)" % str(_ids(rows)), _ids(rows).has("talk") and not _ids(rows).has("area") and not _ids(rows).has("hint"))
	Game.flags["act1_done"] = true
	# --- the area
	var ap := int(gc.cfg("area_price", 2000))
	var hp := int(gc.cfg("hint_price", 200))
	Game.coins = ap - 1
	rows = g.ke_actions()
	var area_row := _row(rows, "area")
	m._check("asking where the goats graze is on his menu, greyed while she's short (%s)" % str(area_row.get("label", "")), not area_row.is_empty() and not bool(area_row["enabled"]) and not _ids(rows).has("hint"))
	m._check("short of coins, nothing is bought", not gc.buy_area() and not GiantNpc.area_known() and Game.coins == ap - 1)
	Game.coins = ap + hp + 50
	g.ke_action("area")
	var a: Dictionary = gc.goat_area()
	m._check("paid: the area is known (%s), %dc gone (%d left), he says where" % [str(a), ap, Game.coins],
		GiantNpc.area_known() and Game.coins == hp + 50 and m.hud.dlg_panel.visible and m.hud.dlg_text.text.length() > 20)
	var from_goat: bool = m.wildlife != null and m.wildlife.has_method("goat_area")
	print("      giant: goat area from %s" % ("Wildlife.goat_area()" if from_goat else "the fallback / wildlife.json"))
	# the minimap's gold circle over the area
	m.player.position = m._open_near(Vector3(float(a["x"]), 0, float(a["z"])) + Vector3(-float(a["r"]) - 6.0, 0, 0), 4.0)
	m.cam_glide = {"pos": m.player.position, "dist": 14.0, "pitch": 50.0}
	m.hud.hide_dialogue()
	await m._wait(2.0)
	var mm = m.minimap
	var cp: Vector2 = mm.to_map(Vector3(float(a["x"]), 0, float(a["z"])))
	m._check("the grazing ground is on the minimap (%s, inside it)" % str(cp), Rect2(Vector2.ZERO, Vector2(mm.SIZE, mm.SIZE)).has_point(cp))
	await m._shot("92_giant_minimap.png")
	# --- today's hours
	rows = g.ke_actions()
	m._check("with the area known, asking when they're out today is offered (%s)" % str(_ids(rows)), _ids(rows).has("hint") and not _ids(rows).has("area"))
	g.ke_action("hint")
	var h: Dictionary = GiantNpc.hint_today()
	var want: Vector2i = gc.goat_hours(Game.day)
	m._check("paid: today's hours %s are hers (%dc gone, %d left), the same as the goat's own (%s)" % [str(h), hp, Game.coins, str(want)],
		not h.is_empty() and int(h["from"]) == want.x and int(h["to"]) == want.y and int(h["day"]) == Game.day and Game.coins == 50)
	rows = g.ke_actions()
	m._check("once a day: the row now reads the hours, greyed (%s)" % str(_row(rows, "goat_hours").get("label", "")), not _ids(rows).has("hint") and _ids(rows).has("goat_hours") and not gc.buy_hint() and Game.coins == 50)
	var same: bool = gc.goat_hours(Game.day) == want
	Game.day += 1
	Game.coins = hp
	rows = g.ke_actions()
	m._check("the same day gives the same hours (%s), and the next day he can be asked again" % str(same), same and _ids(rows).has("hint") and GiantNpc.hint_today().is_empty())
	# --- the save
	Game.day -= 1
	var saved: Dictionary = JSON.parse_string(JSON.stringify(Game.to_dict()))
	var f: Dictionary = saved.get("flags", {})
	m._check("the save keeps the area and today's hours", int(f.get("goat_area_known", 0)) == 1 and int((f.get("goat_hint", {}) as Dictionary).get("from", -1)) == want.x)
	# --- he walks about the hamlet, on open ground, never far from it
	m.hud.hide_dialogue()
	m.player.position = m._open_near(lark.global_position + Vector3(0, 0, 14.0), 4.0)
	m.cam_glide = {"pos": lark.global_position, "dist": 26.0, "pitch": 40.0}
	g.hold_time = 0.0
	g.wander_wait = 0.0
	var from: Vector3 = g.position
	var moved := 0.0
	var off_grid := 0
	var far := 0.0
	for i in 60:
		await m._wait(0.5)
		moved = maxf(moved, Vector2(g.position.x - from.x, g.position.z - from.z).length())
		far = maxf(far, Vector2(g.position.x - lark.global_position.x, g.position.z - lark.global_position.z).length())
		if not m._walkable(m._cell(g.position)):
			off_grid += 1
	m._check("he wanders about Larkhill (%.1f m from where he stood, never more than %.1f m from the hamlet, %d steps off open ground)" % [moved, far, off_grid], moved > 1.5 and far < 20.0 and off_grid == 0)
	await m._shot("92_giant_wander.png")
	g.settle_at(g.position)
	g.wander_wait = 999.0
	# --- pictures
	var fwd := Vector3(sin(g.rotation.y), 0, cos(g.rotation.y))
	m.player.position = m._open_near(g.position + fwd * 4.0, 2.0)
	m.cam_glide = {"pos": g.position + Vector3(0, 1.4, 0), "dist": 10.0, "pitch": 14.0}
	await m._wait(2.5)
	await m._shot("92_giant.png")
	m.cam_glide = {"pos": g.position + Vector3(0, 2.7, 0), "dist": 2.8, "pitch": 4.0}
	await m._wait(2.0)
	await m._shot("92_giant_face.png")
	# --- put things back
	Game.flags = keep["flags"]
	Game.coins = int(keep["coins"])
	Game.day = int(keep["day"])
	Game.hour = float(keep["hour"])
	Game.time_running = bool(keep["clock"])
	m.player.position = keep["pos"]
	m.cam_glide = {}
	GiantNpc.on = false
	Hamlets.on = hamlets_were
	m.hamlets.apply()
