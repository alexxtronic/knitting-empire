extends RefCounted
## --only=grasslook: the lawn east of the house from the game's camera (23 m), close (7 m) and from
## her eyes, at 10:30 with the sun up, each picture beside a frame time (the median of 90 frames, the
## GPU's own measure where the renderer gives one). A tool for looking at the grass's texture
## (Alex, 2026-12-11: "add texture to the grass without hurting performance much"): it prints
## GRASSLOOK lines and saves 99_grass_far.png, 99_grass_near.png, 99_grass_fps.png and
## 99_grass_dusk.png. Its one check is that the blades are drawn.

var m: Node


func _ms(frames: int) -> Array:
	var vp := m.get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var cpu: Array = []
	var gpu: Array = []
	for i in frames:
		await m.get_tree().process_frame
		cpu.append(m.get_process_delta_time() * 1000.0)
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	cpu.sort()
	gpu.sort()
	return [cpu[cpu.size() / 2], gpu[gpu.size() / 2]]


func run(main_node: Node) -> void:
	m = main_node
	m.hud.tip_panel.visible = false
	m.hud.hide_dialogue()
	Game.hour = 10.5
	var at := Vector3(14.0, 0, 9.5)
	m.player.position = at
	m._set_cam_lock(false)
	var views := [["far", 23.0, Vector3(0, 0, 0)], ["near", 7.0, Vector3(0, 0.3, 1.5)]]
	for v in views:
		m.cam_target = at + (v[2] as Vector3)
		m.cam_dist = float(v[1])
		await m._wait(1.8)
		var t: Array = await _ms(90)
		print("GRASSLOOK %s frame %.2f ms (GPU %.2f ms)" % [v[0], t[0], t[1]])
		await m._shot("99_grass_%s.png" % v[0])
	m.player.position = at + Vector3(5.0, 0, 5.0) # out on the open lawn, clear of the hedge and the pine
	await m._wait(0.4)
	m.fps.enter()
	m.fps.yaw = deg_to_rad(-135.0) # south-east, over the open lawn
	m.fps.pitch = deg_to_rad(-24.0)
	await m._wait(2.0)
	var tf: Array = await _ms(90)
	print("GRASSLOOK fps frame %.2f ms (GPU %.2f ms)" % [tf[0], tf[1]])
	await m._shot("99_grass_fps.png")
	m.fps.leave()
	Game.hour = 18.6
	m.cam_target = at + Vector3(0, 0.3, 1.5)
	m.cam_dist = 9.0
	await m._wait(1.8)
	await m._shot("99_grass_dusk.png")
	Game.hour = 10.5
	# the turf's cost: the farm from the game's camera with it on and off, back to back, vsync off
	m.cam_target = at
	m.cam_dist = 23.0
	await m._wait(1.5)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var on_ms: Array = []
	var off_ms: Array = []
	var mat: ShaderMaterial = m.grass.ground_mat
	var keep: float = float(mat.get_shader_parameter("turf_strength"))
	for i in 4:
		mat.set_shader_parameter("turf_strength", keep)
		await m._wait(0.3)
		on_ms.append((await _ms(120))[0])
		mat.set_shader_parameter("turf_strength", 0.0)
		await m._wait(0.3)
		off_ms.append((await _ms(120))[0])
	mat.set_shader_parameter("turf_strength", keep)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	# the same view with the turf off, to compare
	mat.set_shader_parameter("turf_strength", 0.0)
	await m._wait(0.6)
	await m._shot("99_grass_far_turfoff.png")
	mat.set_shader_parameter("turf_strength", keep)
	on_ms.sort()
	off_ms.sort()
	print("GRASSLOOK turf cost at the farm (Ultra, vsync off, 4 x 120 frames each, medians): on %s off %s, %+.2f ms" % [str(on_ms), str(off_ms), (on_ms[1] + on_ms[2] - off_ms[1] - off_ms[2]) * 0.5])
	m._check("grasslook: the ground has the turf's map (strength %.2f)" % keep, keep > 0.0 and mat.get_shader_parameter("turf_map") != null)
	m._check("grasslook: the blades are drawn (%d)" % m.grass.drawn_blades(), m.grass.drawn_blades() > 10000)
	m._set_cam_lock(true)
