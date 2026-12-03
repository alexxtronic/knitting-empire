extends RefCounted
## Her eyes shut before she sleeps (Alex, 2026-12-03: "When she naps close her eyes briefly 2 seconds"):
## main._go_to_sleep() (the bed, a bonfire's "Sleep by the fire", falling asleep at midnight) shuts
## them, waits data/economy.json "sleep" "eyes_closed_secs", and only then fades the screen; they open
## again when she wakes. A nap in a chair shuts them till it ends (player.nap_eyes). Run from
## --only=face and as --only=sleepeyes; saves 47_sleep_eyes_shut.png (a close-up while shut, the day
## not yet turned) and 47_sleep_eyes_awake.png. Puts the day and hour back.


const Data = preload("res://scripts/data.gd")


func run(m: Node) -> void:
	var f = m.player.body.face if m.player.body else null
	if f == null:
		m._check("sleep eyes: she has real eyes", false)
		return
	var day0: int = Game.day
	var hour0: float = Game.hour
	var secs: float = float(Data.economy().get("sleep", {}).get("eyes_closed_secs", 2.0))
	m.hud.hide_dialogue()
	m.hud.tip_panel.visible = false
	m.sleep_eyes_in_tests = true
	m._set_cam_lock(false)
	f.blinks = false
	f.mood = "neutral"
	Game.time_running = false
	Game.hour = 22.0
	var cam := Camera3D.new()
	m.add_child(cam)
	var eye: Vector3 = m.player.global_position + Vector3(0, 1.49, 0)
	var fwd: Vector3 = m.player.body.global_transform.basis.z.normalized()
	cam.fov = 30.0
	cam.global_position = eye + fwd * 0.75 + Vector3(0, 0.02, 0)
	cam.look_at(eye, Vector3.UP)
	cam.current = true
	await m._wait(0.5)
	var open_before: float = f.shape_value("blink_L")
	await m._shot("47_sleep_eyes_awake.png")
	m._go_to_sleep(false)
	await m._wait(0.9)
	var shut_early: float = f.shape_value("blink_L")
	await m._shot("47_sleep_eyes_shut.png")
	await m._wait(secs - 0.9 - 0.2) # just before the fade would start
	var day_still: bool = Game.day == day0
	var shut_late: float = f.shape_value("blink_L")
	var fading_late: float = m.hud.fade.color.a
	await m._wait(0.8) # the fade is under way
	var fading_after: float = m.hud.fade.color.a
	await m._wait(3.6)
	var open_after: float = f.shape_value("blink_L")
	m._check("sleep eyes: her eyes are shut (%.2f) and stay so (%.2f) for the %.1f s before the screen fades (fade %.2f then %.2f), the day not turned till after (%s), and open again when she wakes (%.2f, day %d to %d)" % [shut_early, shut_late, secs, fading_late, fading_after, day_still, open_after, day0, Game.day],
		open_before < 0.05 and shut_early > 0.98 and shut_late > 0.98 and fading_late < 0.05 and fading_after > 0.05 and day_still and open_after < 0.05 and Game.day == day0 + 1 and not m.sleeping)
	# a nap in a chair: shut for the nap, open at its end
	m.player.nap_eyes(true)
	await m._wait(0.6)
	var nap_shut: float = f.shape_value("blink_L")
	m.player._end_activity()
	await m._wait(0.6)
	var nap_open: float = f.shape_value("blink_L")
	m._check("sleep eyes: a nap in a chair shuts them (%.2f) and getting up opens them (%.2f)" % [nap_shut, nap_open], nap_shut > 0.98 and nap_open < 0.05)
	cam.queue_free()
	m.cam.current = true
	f.blinks = true
	m.sleep_eyes_in_tests = false
	Game.day = day0
	Game.hour = hour0
