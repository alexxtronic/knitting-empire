extends RefCounted
## Her horse (scripts/horse.gd, data/horse.json; Alex, 2026-12-01), run by --only=explore, or alone
## and in half a minute with `--only=explore --horse`: the real model with its four loops standing in
## its stall in Lars's barn before she owns it, with the flock's fourth sheep sharing another stall;
## bought for the data's price from Lars's menu (and offered on the horse itself); whistled out of the
## barn with G and mounted when it arrives; twice her running speed with Shift and without, sat at
## the saddle's height on its Run loop; the tiredness of hunger cut in the saddle; off with G, and it
## walks home by itself into its stall with the gate held; whistled back from the farm; a game
## without a horse loaded mid-ride; an old save's horse stabled; never a herder.
## Saves 96_horse_*.png. Leaves her owning the horse (explore_check.gd puts the flags back).

const World = preload("res://scripts/world.gd")

var m: Node


## By itself: keeps and puts back what it touches.
func run_alone(main: Node) -> void:
	m = main
	var keep := {"flags": Game.flags.duplicate(true), "coins": Game.coins, "hour": Game.hour, "energy": Game.energy,
		"fullness": Game.fullness, "warmth": Game.warmth, "clock": Game.time_running, "pos": m.player.position}
	Game.time_running = false
	Game.hour = 11.0
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	await run(main)
	var sf: Dictionary = (JSON.parse_string(JSON.stringify(Game.to_dict())) as Dictionary).get("flags", {})
	m._check("the save keeps her horse (%s)" % str(sf.get("horse", "none")), sf.has("horse"))
	Game.flags = keep["flags"]
	Game.coins = int(keep["coins"])
	Game.hour = float(keep["hour"])
	for k in ["energy", "fullness", "warmth"]:
		Game.set(k, float(keep[k]))
	Game.time_running = bool(keep["clock"])
	m.horse.apply()
	m.player.position = keep["pos"]
	m.cam_glide = {}
	m.cam_target = m.player.position
	m.hud.hide_dialogue()


func _in_barn(p: Vector3) -> bool:
	var q: Vector3 = World.barn.global_transform.affine_inverse() * p
	return absf(q.x) < World.BARN_SIZE.x * 0.5 and absf(q.z) < World.BARN_SIZE.y * 0.5


## Her pace over `secs`, once she's up to it: [her own ground speed at its best, the distance she
## covered over the time it took]. The second sags on a busy machine and round corners, so it's
## printed and only loosely checked.
func _pace(secs: float) -> Array:
	var t0 := Time.get_ticks_msec()
	var last: Vector3 = m.player.position
	var dist := 0.0
	var best := 0.0
	while float(Time.get_ticks_msec() - t0) / 1000.0 < secs and not m.player.path.is_empty():
		await m._wait(0.05)
		dist += Vector2(m.player.position.x - last.x, m.player.position.z - last.z).length()
		last = m.player.position
		best = maxf(best, m.player.speed)
		m.cam_glide = {"pos": m.player.position, "dist": 10.0, "pitch": 24.0}
		m.cam_target = m.player.position
	return [best, dist / maxf(float(Time.get_ticks_msec() - t0) / 1000.0, 0.01)]


func run(main: Node) -> void:
	m = main
	var hz = m.horse
	var lars = m._villager("lars")
	var price := int(hz.econ("price", 0))
	var jog0: bool = m.autotest_jog
	Game.hour = 11.0
	m._check("as the game came up, the horse is in its stall (%s, hers: %s)" % [hz.state, str(hz.owned)],
		hz.state == "stall" and hz.visible and hz.position.distance_to(hz.stall()["stall"]) < 0.05)
	Game.flags.erase("horse")
	hz.apply()
	await m._wait(0.3)
	# --- before she owns it: in its stall, for sale
	var st: Dictionary = hz.stall()
	var loops: Array = ["Idle", "Walk", "Trot", "Run"].filter(func(n): return hz._anim != null and hz._anim.has_animation(n))
	var tris := 0
	for mi in hz._model.find_children("*", "MeshInstance3D", true, false):
		for i in (mi as MeshInstance3D).mesh.get_surface_count():
			tris += (mi as MeshInstance3D).mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
	m._check("the horse is its own model (%s, %d triangles, loops %s), not the dog's" % [str(hz.econ("model", "")).get_file(), tris, str(loops)],
		str(hz.econ("model", "")).ends_with("wildlife/horse.glb") and loops.size() == 4 and tris > 20000)
	m._check("not hers yet, it stands in its stall in Lars's barn (%s, %.2f m from the stall's spot), the gate held open (%s)" % [hz.state, hz.position.distance_to(st["stall"]) if not st.is_empty() else -1.0, str(World.barn_gate_hold.keys())],
		not st.is_empty() and not hz.owned and hz.visible and hz.state == "stall" and _in_barn(hz.position) and hz.position.distance_to(st["stall"]) < 0.05 and World.barn_gate_hold.has(st["gate"]))
	var sheep4: Dictionary = World.barn_stall(3)
	m._check("the flock's fourth sheep shares another stall (%.1f m from the horse's)" % (sheep4["stall"] as Vector3).distance_to(st["stall"]),
		World.barn_horse and (sheep4["stall"] as Vector3).distance_to(st["stall"]) > 1.5)
	# --- for sale from the start: Act 1's guided part, on a story farm (Alex, 2026-12-02)
	var keep_story = Game.flags.get("story_farm", null)
	var keep_done = Game.flags.get("act1_done", null)
	Game.flags["story_farm"] = true
	Game.flags.erase("act1_done")
	Game.coins = price
	var a1: Array = m._villager_actions(lars).filter(func(a): return str(a["id"]) == "horse_buy")
	var a1_own: Array = hz.ke_actions()
	m._check("in Act 1 with %dc Lars sells her (%s) and so does a click on her ('%s')" % [price, str(a1[0]["enabled"]) if not a1.is_empty() else "no row", str(a1_own[0]["label"])],
		a1.size() == 1 and a1[0]["enabled"] and str(a1_own[0]["id"]) == "buy" and a1_own[0]["enabled"])
	for k in [["story_farm", keep_story], ["act1_done", keep_done]]:
		if k[1] == null:
			Game.flags.erase(k[0])
		else:
			Game.flags[k[0]] = k[1]
	Game.coins = price - 1
	var lrows: Array = m._villager_actions(lars)
	var row: Array = lrows.filter(func(a): return str(a["id"]) == "horse_buy")
	var own: Array = hz.ke_actions()
	m._check("Lars sells it for %dc (row '%s'), greyed a coin short, and a click on the horse offers the same ('%s')" % [price, str(row[0]["label"]) if not row.is_empty() else "none", str(own[0]["label"])],
		price == 1500 and row.size() == 1 and not row[0]["enabled"] and str(row[0]["label"]).contains("1,500") and str(own[0]["id"]) == "buy" and not own[0]["enabled"] and str(own[0]["label"]).contains("1,500"))
	hz.key()
	m._check("G does nothing before she owns it", not hz.riding and hz.state == "stall")
	m.player.position = st["aisle"] + (st["aisle"] - st["stall"]).normalized() * 0.4
	m.cam_glide = {"pos": hz.position, "dist": 8.0, "pitch": 40.0}
	await m._wait(2.0)
	await m._shot("96_horse_stall.png")
	# --- bought
	Game.coins = price + 40
	m._villager_action(lars, "horse_buy")
	await m._wait(0.3)
	m.hud.hide_dialogue()
	m._check("bought for %dc (40c left: %d): hers, still in its stall, in the save" % [price, Game.coins],
		hz.owned and Game.coins == 40 and hz.state == "stall" and Game.flags.has("horse") and str(hz.ke_actions()[0]["id"]) == "mount")
	# --- whistled out of the barn
	var yard: Vector3 = m._open_near(World.barn.global_transform * Vector3(0, 0, World.BARN_SIZE.y * 0.5 + 9.0), 1.0)
	m.player.position = yard
	m.cam_glide = {"pos": yard, "dist": 9.0, "pitch": 26.0}
	hz.key()
	var coming: bool = hz.state == "coming"
	var waited := 0.0
	var doors := 0.0
	while not hz.riding and waited < 25.0:
		await m._wait(0.2)
		waited += 0.2
		doors = maxf(doors, World.barn_open)
	m._check("G from the yard whistles her out of her stall (%s; doors opened %.1f), and Nora gets on when she arrives (%.1f s)" % [str(coming), doors, waited],
		coming and hz.riding and m.player.riding and doors > 0.8)
	await m._wait(1.2)
	var seat: float = m.player.body.position.y
	m.cam_glide = {"pos": m.player.position, "dist": 9.0, "pitch": 22.0}
	await m._wait(1.5)
	await m._shot("96_horse_mounted.png")
	# her legs either side of the horse (ride_pose.gd): each knee out past the saddle on its own side and below her hips
	var sk: Skeleton3D = m.player.body.skeleton
	var got := {} # read as the skeleton is drawn: outside that, the bones are back as the loop posed them
	var read := func():
		for side in ["Left", "Right"]:
			got[side] = sk.get_bone_global_pose(sk.find_bone(side + "LowerLeg")).origin - sk.get_bone_global_pose(sk.find_bone(side + "UpperLeg")).origin
			got[side + "Foot"] = sk.get_bone_global_pose(sk.find_bone(side + "Foot")).origin
	sk.skeleton_updated.connect(read)
	await m._wait(0.2)
	sk.skeleton_updated.disconnect(read)
	var knees := [got.get("Left", Vector3.ZERO), got.get("Right", Vector3.ZERO)]
	var feet_apart: float = absf((got.get("LeftFoot", Vector3.ZERO) as Vector3).x - (got.get("RightFoot", Vector3.ZERO) as Vector3).x)
	m._check("she sits astride: her knees out to each side (%.2f and %.2f m) and down (%.2f m), her feet %.2f m apart" % [knees[0].x, knees[1].x, knees[0].y, feet_apart],
		knees[0].x > 0.15 and knees[1].x < -0.15 and knees[0].y < -0.1 and knees[1].y < -0.1 and feet_apart > 0.5)
	var yaw0: float = m.cam_yaw_goal
	for view in [["back", 0.0], ["side", PI * 0.5]]:
		m.cam_yaw_goal = m.player.rotation.y + PI + float(view[1])
		m.cam_yaw = m.cam_yaw_goal
		m.cam_glide = {"pos": m.player.position + Vector3(0, 0.6, 0), "dist": 5.0, "pitch": 8.0}
		await m._wait(1.6)
		await m._shot("96_horse_astride_%s.png" % str(view[0]))
	m.cam_yaw_goal = yaw0
	m.cam_yaw = yaw0
	m._check("she sits at the saddle's height (%.2f m), the horse under her standing on its Idle loop" % seat,
		is_equal_approx(seat, float(hz.econ("saddle", 0.0)) * hz.size()) and seat > 1.0 and hz._loop == "Idle" and hz.position.distance_to(m.player.position) < 0.05)
	# --- twice her running speed, Shift or no Shift
	var run2: float = m.player.run_speed * 2.0
	var paces := []
	var loop_ok := true
	for jog in [false, true]:
		m.autotest_jog = jog
		var from: Vector3 = m.player.position
		var dest: Vector3 = m._open_near(from + Vector3(-34.0 if not jog else 34.0, 0, 0), 1.5)
		m.player.walk(m._find_path(from, dest))
		await m._wait(1.6) # up to pace
		paces.append(await _pace(1.6))
		loop_ok = loop_ok and hz._loop == "Run" and hz.position.distance_to(m.player.position) < 0.05
		if jog:
			await m._shot("96_horse_gallop.png")
		waited = 0.0
		while not m.player.path.is_empty() and waited < 12.0:
			await m._wait(0.2)
			waited += 0.2
	m.autotest_jog = jog0
	m._check("riding she goes at twice her running speed without Shift (%.2f m/s; %.2f measured over the ground) and with it (%.2f; %.2f measured; her run is %.2f, her walk %.2f), on the Run loop" % [paces[0][0], paces[0][1], paces[1][0], paces[1][1], m.player.run_speed, m.player.walk_speed],
		absf(paces[0][0] - run2) < 0.03 * run2 and absf(paces[1][0] - run2) < 0.03 * run2 and loop_ok)
	# --- the saddle saves energy: hungry, she tires at energy_mult of the pace
	var clock: bool = Game.time_running
	var frozen: bool = Game.clock_frozen
	Game.time_running = true
	Game.clock_frozen = true
	Game.fullness = 0.0
	Game.warmth = 80.0
	Game.energy = 80.0
	await m._wait(2.0)
	var in_saddle: float = 80.0 - Game.energy
	var mult_riding: float = Game.ride_energy_mult
	hz.key()
	var off: bool = not hz.riding and not m.player.riding and is_equal_approx(m.player.ride_mult, 1.0) and m.player.body.position.y == 0.0
	Game.fullness = 0.0
	Game.energy = 80.0
	await m._wait(2.0)
	var on_foot: float = 80.0 - Game.energy
	Game.time_running = clock
	Game.clock_frozen = frozen
	Game.fullness = 60.0
	Game.energy = 80.0
	var want: float = float(hz.econ("energy_mult", 1.0))
	m._check("going hungry tires her %.3f in two seconds in the saddle and %.3f on foot (x%.2f; the data says x%.2f)" % [in_saddle, on_foot, in_saddle / maxf(on_foot, 0.0001), want],
		want < 1.0 and is_equal_approx(mult_riding, want) and on_foot > 0.0 and absf(in_saddle / maxf(on_foot, 0.0001) - want) < 0.12 and is_equal_approx(Game.ride_energy_mult, 1.0))
	m._check("G again: she's off, standing beside her", off)
	# --- it walks home by itself
	var left_at: Vector3 = hz.position
	var lingers: bool = hz.state == "loose" and hz._home_t > float(hz.econ("home_wait", 0.0)) - 6.0 and float(hz.econ("home_wait", 0.0)) >= 300.0 and float(hz.econ("wait_for_her", 0.0)) >= 300.0
	await m._wait(4.0) # seconds after she got off: still standing where she left her
	var still: bool = hz.state == "loose" and hz.position.distance_to(left_at) < 0.05
	m._check("four seconds after she gets off the horse still stands where she left it (home_wait %.0f s, at least five minutes)" % float(hz.econ("home_wait", 0.0)), lingers and still)
	hz._home_t = 1.0 # the check's own time control: it doesn't wait out the five minutes
	waited = 0.0
	var went := false
	var top := 0.0
	var prev: Vector3 = hz.position
	while hz.state != "stall" and waited < 70.0:
		await m._wait(0.25)
		waited += 0.25
		went = went or hz.state == "homing"
		top = maxf(top, Vector2(hz.position.x - prev.x, hz.position.z - prev.z).length() / 0.25)
		prev = hz.position
		m.cam_glide = {"pos": hz.position, "dist": 9.0, "pitch": 30.0}
	st = hz.stall()
	var flag: Array = Game.flags.get("horse", [0, 0, 0])
	m._check("left %.0f m from the barn, she stands by for %.0f s (%s), then walks home by herself (%s, %.1f s, at about %.1f m/s at most) into her stall, facing the aisle, the gate held, and the save has her there" % [left_at.distance_to(st["stall"]), float(hz.econ("home_wait", 0.0)), str(lingers), str(went), waited, top],
		lingers and went and hz.state == "stall" and hz.position.distance_to(st["stall"]) < 0.05 and absf(angle_difference(hz.rotation.y, float(st["yaw"]))) < 0.05
		and World.barn_gate_hold.has(st["gate"]) and Vector2(float(flag[0]) - hz.position.x, float(flag[1]) - hz.position.z).length() < 0.05 and top < 6.0)
	m.player.position = st["aisle"] + (st["aisle"] - st["stall"]).normalized() * 0.4
	m.cam_glide = {"pos": hz.position, "dist": 8.0, "pitch": 40.0}
	await m._wait(2.0)
	await m._shot("96_horse_home.png")
	# --- the reason shown when she can't: playing the dog
	m.dog.controlled = true
	var dog_row: Dictionary = hz.ke_actions()[0]
	m.dog.controlled = false
	m._check("playing the dog, her row is greyed and says why ('%s')" % str(dog_row["label"]),
		not dog_row["enabled"] and str(dog_row["label"]).length() > "Ride her  (G)".length())
	# --- from inside the barn, in first person (Alex's screenshot): Ride walks both out and she gets on
	m.fps.toggle()
	await m._wait(0.5)
	var fps_on: bool = m.fps.active
	var fps_row: Dictionary = hz.ke_actions()[0]
	hz.ke_action("mount")
	var fps_left: bool = not m.fps.active
	waited = 0.0
	while not hz.riding and waited < 20.0:
		await m._wait(0.25)
		waited += 0.25
	m._check("in first person inside the barn, Ride is offered (%s, '%s'), leaves first person (%s), and she is up in the saddle out of the barn (%.1f s)" % [str(fps_on), str(fps_row["label"]), str(fps_left), waited],
		fps_on and fps_row["enabled"] and fps_left and hz.riding and m.player.riding and not _in_barn(m.player.position))
	m.cam_glide = {"pos": m.player.position, "dist": 9.0, "pitch": 26.0}
	await m._wait(1.0)
	await m._shot("96_horse_from_barn.png")
	hz.dismount()
	await m._wait(0.3)
	# --- whistled back from the farm
	var house: Vector2 = m.house_rect().get_center()
	var pen: Vector2 = m.pen_rect.get_center()
	var reach: float = float(hz.econ("call_reach", 0.0))
	var far: float = maxf(Vector2(st["stall"].x, st["stall"].z).distance_to(house), Vector2(st["stall"].x, st["stall"].z).distance_to(pen))
	hz.go_home()
	waited = 0.0
	while hz.state != "stall" and waited < 20.0:
		await m._wait(0.25)
		waited += 0.25
	m.player.position = m._open_near(Vector3(pen.x, 0, pen.y + m.pen_rect.size.y * 0.5 + 2.5), 1.0)
	m.cam_glide = {"pos": m.player.position, "dist": 8.0, "pitch": 26.0}
	var from_pen: float = hz.position.distance_to(m.player.position)
	hz.key()
	waited = 0.0
	while not hz.riding and waited < 40.0:
		await m._wait(0.25)
		waited += 0.25
	m._check("her whistle reaches the barn from her house and her pen (%.0f m at most, reach %.0f m): from the pen, %.0f m off, she's there and ridden in %.1f s" % [far, reach, from_pen, waited],
		far < reach and hz.riding)
	# --- the whistle alone (call_horse, the J key): the sound plays, she gallops to her and Nora does not get on
	hz.key() # off again
	hz.go_home()
	waited = 0.0
	while hz.state != "stall" and waited < 30.0:
		await m._wait(0.25)
		waited += 0.25
	var whistles: int = int(m.audio.played.get("whistle", 0))
	m.player.position = m._open_near(Vector3(pen.x, 0, pen.y + m.pen_rect.size.y * 0.5 + 2.5), 1.0)
	hz.call_horse()
	var galloped := 0.0
	var prev_c: Vector3 = hz.position
	waited = 0.0
	while hz.state == "coming" and waited < 40.0:
		await m._wait(0.25)
		waited += 0.25
		galloped = maxf(galloped, hz.position.distance_to(prev_c) / 0.25)
		prev_c = hz.position
	await m._wait(0.3)
	m._check("call_horse: the whistle plays (%d to %d), she gallops (%.1f m/s at most, far_speed %.1f), arrives beside her and Nora is not riding, she waits (home_t %.0f)" % [whistles, int(m.audio.played.get("whistle", 0)), galloped, float(hz.econ("far_speed", 0.0)), hz._home_t],
		int(m.audio.played.get("whistle", 0)) == whistles + 1 and galloped > float(hz.econ("come_speed", 0.0)) + 1.0 and hz.state == "loose" and not hz.riding and hz._home_t > 250.0 and hz.position.distance_to(m.player.position) < 4.5)
	m._check("call_horse is its own key action, J, and the whistle is loaded", load("res://scripts/keybinds.gd").ACTIONS.any(func(a): return a[0] == "call_horse" and a[3] == KEY_J) and m.audio._sfx.has("whistle"))
	hz.go_home()
	waited = 0.0
	while hz.state != "stall" and waited < 30.0:
		await m._wait(0.25)
		waited += 0.25
	m.player.position = m._open_near(Vector3(pen.x, 0, pen.y + m.pen_rect.size.y * 0.5 + 2.5), 1.0)
	# --- and from a far land: she is never stranded
	hz.key()
	hz.go_home()
	waited = 0.0
	while hz.state != "stall" and waited < 30.0:
		await m._wait(0.25)
		waited += 0.25
	var away: Vector3 = m._open_near(Vector3(st["stall"].x + 215.0, 0, 20.0), 2.0) # deep in the dunes
	m.player.position = away
	m.cam_glide = {"pos": away, "dist": 9.0, "pitch": 26.0}
	m.cam_target = away
	var off_by: float = hz.position.distance_to(away)
	hz.key()
	var called: bool = hz.state == "coming"
	waited = 0.0
	while not hz.riding and waited < 90.0:
		await m._wait(0.25)
		waited += 0.25
	m._check("whistled from %.0f m away in the dunes (%s), she comes at a gallop and Nora is riding in %.0f s" % [off_by, str(called), waited],
		off_by > 180.0 and called and hz.riding)
	# --- the barn moved in the world editor: a stabled horse goes with it
	hz.key()
	hz.go_home()
	hz._route = []
	hz._stable()
	var barn_at: Vector3 = World.barn.position
	World.barn.position += Vector3(3.0, 0, -2.0)
	await m._wait(0.3)
	var followed: float = hz.position.distance_to(hz.stall()["stall"])
	World.barn.position = barn_at
	await m._wait(0.3)
	m._check("the barn moved 3.6 m: the stabled horse moved with it (%.2f m from its stall) and back" % followed, followed < 0.05 and hz.position.distance_to(hz.stall()["stall"]) < 0.05)
	m.player.position = m._open_near(Vector3(pen.x, 0, pen.y + m.pen_rect.size.y * 0.5 + 2.5), 1.0)
	hz.key()
	waited = 0.0
	while not hz.riding and waited < 40.0:
		await m._wait(0.25)
		waited += 0.25
	m._check("she never herds", not m.homestead.herders.has(hz))
	# --- a game without a horse, loaded while she rides: on foot, at her own speed, the horse back in its stall and not hers
	var horse_flag = Game.flags.get("horse")
	var mounted: bool = hz.riding and m.player.riding
	Game.flags.erase("horse")
	hz.apply()
	await m._wait(0.6)
	m._check("a horseless game loaded while she rides: on foot at her own speed, the horse Lars's again in its stall (was riding: %s)" % str(mounted),
		mounted and not hz.owned and hz.state == "stall" and not m.player.riding and is_equal_approx(m.player.ride_mult, 1.0) and is_equal_approx(Game.ride_energy_mult, 1.0) and not Game.flags.has("horse"))
	# --- an old save's horse, left out in a field: hers, and stabled
	Game.flags["horse"] = [-20.0, 9.0, 0.4]
	hz.apply()
	await m._wait(0.3)
	m._check("an old save's horse, left in a field, is hers and in its stall", hz.owned and hz.state == "stall" and hz.position.distance_to(hz.stall()["stall"]) < 0.05)
	Game.flags["horse"] = horse_flag
	hz.apply()
