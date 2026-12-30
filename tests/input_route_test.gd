extends SceneTree
## Verifies real input routing through the engine's event pipeline:
## focused START + Enter, mouse look, physical W off the platform, physical D
## on the first wall, and that Esc no longer opens a pause menu.

var main: Node
var failures := 0


func _initialize() -> void:
	main = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	call_deferred("_run")


func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS  ", name, ("  " + detail) if detail != "" else "")
	else:
		failures += 1
		print("FAIL  ", name, "  ", detail)


func _key_event(key: Key, pressed: bool, physical: bool = false) -> void:
	var ev := InputEventKey.new()
	if physical:
		ev.physical_keycode = key
	else:
		ev.keycode = key
	ev.pressed = pressed
	Input.parse_input_event(ev)


func _tap(key: Key, physical: bool = false) -> void:
	_key_event(key, true, physical)
	await process_frame
	await process_frame
	_key_event(key, false, physical)
	await process_frame


func _run() -> void:
	# The headless window is tiny by default, which scales relative mouse events.
	# Use a 1:1 logical size for the look test.
	root.size = Vector2i(1280, 720)
	for i in range(6):
		await process_frame
	var focus := root.gui_get_focus_owner()
	_check("START button owns focus on the title screen", focus == main.hud._start_button)

	await _tap(KEY_ENTER)
	await physics_frame
	_check("Enter on START begins play", main.state == 1 and main.on_start_platform and main.hud._panel.visible, "state=%d" % main.state)

	# Mouse look: rightward motion turns the view right (negative yaw).
	var warmup := InputEventMouseMotion.new()
	warmup.relative = Vector2(1.0, 0.0)
	Input.parse_input_event(warmup)
	await process_frame
	await process_frame
	var yaw_before: float = main.player.yaw
	var sens: float = main.player.mouse_sensitivity
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(100.0, 0.0)
	Input.parse_input_event(mouse)
	await process_frame
	await process_frame
	var expected_yaw: float = yaw_before - deg_to_rad(100.0 * sens)
	_check("mouse motion turns the view", absf(main.player.yaw - expected_yaw) < 0.002, "yaw %.4f expected %.4f" % [main.player.yaw, expected_yaw])
	mouse = InputEventMouseMotion.new()
	mouse.relative = Vector2(0.0, -200000.0)
	Input.parse_input_event(mouse)
	await process_frame
	_check("pitch is clamped", main.player.pitch <= deg_to_rad(88.0) + 0.001 and main.player.pitch >= deg_to_rad(88.0) - 0.01, "pitch=%.2f deg" % rad_to_deg(main.player.pitch))
	main.player.yaw = 0.0
	main.player.pitch = -0.24

	# W walks forward and off the open front edge.
	_key_event(KEY_W, true, true)
	var left_platform := false
	for i in range(400):
		await physics_frame
		if not main.player.grounded:
			left_platform = true
			break
	_key_event(KEY_W, false, true)
	await physics_frame
	await physics_frame
	_check("physical W walks off the start platform", left_platform and main.timer_running, "timer=%.2f" % main.run_time)

	# D catches the first orange wall.
	_key_event(KEY_D, true, true)
	for i in range(170):
		await physics_frame
	var speed: float = main.player.get_speed()
	_key_event(KEY_D, false, true)
	await physics_frame
	_check("physical D press drives the player on the first wall", speed > 360.0, "%.1f u/s" % speed)

	# Esc must not pause or open a menu; the compact panel stays in place.
	var state_before: int = main.state
	await _tap(KEY_ESCAPE, true)
	await physics_frame
	_check("Esc does not pause (no pause menu)", main.state == state_before and main.state == 1 and main.hud._panel.visible)

	print("INPUT_ROUTE_TESTS failures=", failures)
	quit(0 if failures == 0 else 1)
