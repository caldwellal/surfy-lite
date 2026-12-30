extends SceneTree
## End-to-end check through the real main scene and SurfyLite UI:
## title -> Start button -> walk around platform (WASD + invisible walls) ->
## walk off front -> catch ramp -> fall under segment -> 1s reset to platform ->
## steer bot finishes -> best saved -> RUN AGAIN -> MENU.
## Run headless with --fixed-fps 100.

const CourseData = preload("res://scripts/course_data.gd")
const SAVE_PATH := "user://surfylite.cfg"

var main: Node
var failures := 0
var bot_last_index := 0
var transfer_pending := false
var transfer_old_key := ""


func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	root.add_child(main)
	call_deferred("_run")


func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS  ", name, ("  " + detail) if detail != "" else "")
	else:
		failures += 1
		print("FAIL  ", name, "  ", detail)


func _wait_physics(count: int) -> void:
	for i in range(count):
		await physics_frame


func _press_key(key: String) -> void:
	if key == "D":
		Input.action_press("move_right")
	else:
		Input.action_press("move_left")


func _clear_input() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")


func _steer_air(ramp: Dictionary) -> void:
	var length: float = float(ramp["length"])
	var progress: float = float((ramp["entry"] as Vector3).z) - main.player.global_position.z
	var s_target: float = clampf(maxf(0.50 * length, progress + 260.0), 0.50 * length, 0.90 * length)
	var target: Vector3 = CourseData.point_world(ramp, float(ramp["side"]) * 0.06 * float(ramp["width"]), s_target)
	var to: Vector3 = target - main.player.global_position
	to.y = 0.0
	var vh: Vector3 = Vector3(main.player.velocity.x, 0.0, main.player.velocity.z)
	if vh.length() < 20.0 or to.length_squared() < 1.0:
		_press_key(str(ramp["key"]))
		main.player.yaw = 0.0
		return
	var vhat: Vector3 = vh.normalized()
	var desired: Vector3 = to.normalized()
	var perp: Vector3 = desired - vhat * desired.dot(vhat)
	var wish: Vector3 = desired
	if perp.length() > 0.02:
		wish = perp.normalized()
	var right_of_v: Vector3 = vhat.cross(Vector3.UP)
	if wish.dot(right_of_v) >= 0.0:
		Input.action_press("move_right")
		main.player.yaw = atan2(-wish.z, wish.x)
	else:
		Input.action_press("move_left")
		main.player.yaw = atan2(wish.z, -wish.x)
	main.player.pitch = -0.14


func _set_bot_input() -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")
	if main.state != 1:  # State.PLAYING
		return
	if main.current_index != bot_last_index:
		transfer_old_key = str(main.ramps[bot_last_index]["key"])
		transfer_pending = true
		bot_last_index = main.current_index
	var ramp: Dictionary = main.ramps[main.current_index]

	if transfer_pending:
		var target_name: String = "Ramp%02d_%s" % [main.current_index + 1, str(ramp["key"])]
		if main.player.had_contact_this_tick and main.player.last_collider_name.begins_with(target_name):
			transfer_pending = false
			transfer_old_key = ""
		elif main.player.had_contact_this_tick and main.player.last_collider_name.begins_with("Ramp"):
			_press_key(transfer_old_key)
			main.player.yaw = 0.0
			main.player.pitch = -0.14
			return
		else:
			_steer_air(ramp)
			return

	_press_key(str(ramp["key"]))
	main.player.yaw = 0.0
	main.player.pitch = -0.14


func _run() -> void:
	await _wait_physics(5)
	var start_cfg := ConfigFile.new()
	start_cfg.load(SAVE_PATH)
	_check("boots into title screen", main.state == 0 and main.hud._menu_root.visible and not main.hud._panel.visible)
	_check("title screen is just Start + title", main.hud._start_button.visible and main.hud._start_button.text == "START")

	# Press the actual Start button.
	main.hud._start_button.pressed.emit()
	await _wait_physics(2)
	_check("Start button begins play", main.state == 1 and main.hud._panel.visible and not main.hud._menu_root.visible)
	var start: Dictionary = main.course["start"]
	var platform_spawn: Vector3 = start["spawn_pos"]
	var pcx: float = float((start["center"] as Vector3).x)
	var pcz: float = float((start["center"] as Vector3).z)
	var pw: float = float(start["width"])
	var pl: float = float(start["length"])
	var top_y: float = float(start["top_y"])
	_check("Play places the player standing on the start platform",
		main.on_start_platform and not main.timer_running and main.player.grounded and main.player.get_speed() < 5.0,
		"speed=%.2f pos=%s" % [main.player.get_speed(), str(main.player.global_position)])
	_check("clock starts at zero on the platform", main.run_time < 0.001)

	# Standing still: no clock change, no movement.
	await _wait_physics(20)
	_check("standing on the platform keeps the clock at zero",
		not main.timer_running and main.on_start_platform and main.run_time < 0.001 and main.player.global_position.distance_to(platform_spawn) < 30.0,
		"run_time=%.3f dist=%.1f" % [main.run_time, main.player.global_position.distance_to(platform_spawn)])

	# Walk left into the invisible side wall: A must walk, but not fall off.
	Input.action_press("move_left")
	await _wait_physics(300)
	Input.action_release("move_left")
	await _wait_physics(5)
	var x_left: float = main.player.global_position.x
	_check("A walks to the left invisible wall without falling off",
		main.player.grounded and main.on_start_platform and not main.timer_running
			and x_left <= pcx - pw * 0.5 + 40.0 and x_left >= pcx - pw * 0.5 - 4.0,
		"x=%.1f left_edge=%.1f" % [x_left, pcx - pw * 0.5])
	_check("player is still on the platform surface", absf(main.player.global_position.y - (top_y + 36.5)) < 8.0,
		"y=%.1f" % main.player.global_position.y)

	# Walk right with D back toward the middle (covers WASD ground movement).
	Input.action_press("move_right")
	for i in range(420):
		await physics_frame
		if main.player.global_position.x >= pcx - 15.0:
			break
	Input.action_release("move_right")
	await _wait_physics(4)
	_check("D walks back across the platform", main.player.global_position.x > x_left + 200.0 and main.on_start_platform,
		"x=%.1f" % main.player.global_position.x)

	# Walk backward into the invisible back wall with S.
	Input.action_press("move_back")
	await _wait_physics(520)
	Input.action_release("move_back")
	await _wait_physics(5)
	var z_back: float = main.player.global_position.z
	_check("S walks to the back invisible wall without falling off",
		main.player.grounded and main.on_start_platform and not main.timer_running
			and z_back <= pcz + pl * 0.5 + 4.0 and z_back >= pcz + pl * 0.5 - 45.0,
		"z=%.1f back_edge=%.1f" % [z_back, pcz + pl * 0.5])

	# Walk forward with W: the front edge is open, so this starts the run.
	Input.action_press("move_forward")
	var left_platform := false
	var walk_ticks := 0
	for i in range(700):
		await physics_frame
		walk_ticks += 1
		if not main.player.grounded:
			left_platform = true
			break
	Input.action_release("move_forward")
	await _wait_physics(3)
	_check("W walks off the open front edge and starts the run",
		left_platform and main.timer_running and not main.on_start_platform,
		"ticks=%d run_time=%.2f z=%.1f" % [walk_ticks, main.run_time, main.player.global_position.z])
	_check("the clock starts only after leaving the platform", main.run_time > 0.0 and main.run_time < 0.3, "%.3f s" % main.run_time)

	# Hold D after the drop to catch the first orange wall.
	Input.action_press("move_right")
	for i in range(170):
		await physics_frame
	var speed_after_hold: float = main.player.get_speed()
	Input.action_release("move_right")
	_check("holding D catches the first wall and builds speed", speed_after_hold > 360.0, "%.1f u/s" % speed_after_hold)

	# Letting go: the player slides off the open face, falls beneath the lowest
	# reachable point of the target segment, and one second later resets to the
	# start platform.
	var before_fall_time: float = main.run_time
	_clear_input()
	var fell_under_at := -1.0
	var fall_reset_after := -1.0
	var prev_miss := 0.0
	for i in range(700):
		await physics_frame
		if fell_under_at >= 0.0 and main.on_start_platform and main.timer_running:
			if main.player.global_position.distance_to(platform_spawn) < 95.0:
				fall_reset_after = main.run_time - fell_under_at
				break
		var mt: float = main.miss_timer
		# Record the start of the last "under the target segment" episode.
		if mt > 0.0 and (prev_miss <= 0.0 or mt < prev_miss - 0.00001):
			fell_under_at = main.run_time - mt
		prev_miss = mt
	_check("letting go drops the player beneath the target segment", fell_under_at >= 0.0, "doomed at t=%.2f" % fell_under_at)
	_check("fall resets after one second under the segment", fall_reset_after >= 0.9 and fall_reset_after <= 1.4, "reset after %.2f s" % fall_reset_after)
	_check("fall returns player to the initial platform",
		main.on_start_platform and main.current_index == 0 and main.player.grounded
			and main.player.global_position.distance_to(platform_spawn) < 95.0,
		"pos=%s index=%d" % [str(main.player.global_position), main.current_index])
	_check("fall keeps the run clock running", main.run_time > before_fall_time + 0.9, "%.2f > %.2f" % [main.run_time, before_fall_time])

	# Bot: walk off the platform again, then surf/steer to the finish.
	bot_last_index = 0
	transfer_pending = false
	transfer_old_key = ""
	var ticks := 0
	var max_ticks := 9000
	while ticks < max_ticks and main.state == 1:
		if main.on_start_platform:
			_clear_input()
			Input.action_press("move_forward")
		else:
			_set_bot_input()
		await physics_frame
		ticks += 1
	_clear_input()
	_check("bot finishes the whole course", main.state == 2, "state=%d ticks=%d index=%d pos=%s" % [main.state, ticks, main.current_index, str(main.player.global_position)])
	var finish_time: float = main.run_time
	print("INFO  finish_time=%.2f best=%.2f ticks=%d" % [finish_time, main.best_time, ticks])
	_check("finish time is in a sensible range", finish_time > 20.0 and finish_time < 90.0, "%.2f s" % finish_time)
	_check("best time was recorded", absf(main.best_time - finish_time) < 0.001 and main.best_time > 0.0)
	_check("finish view uses the same left panel", main.hud._panel.visible and main.hud._finish_box.visible and not main.hud._stats_box.visible and not main.hud._menu_root.visible)
	_check("finish time label is populated", main.hud._finish_time.text == main.hud.format_time(finish_time), main.hud._finish_time.text)

	var cfg := ConfigFile.new()
	var cfg_err := cfg.load(SAVE_PATH)
	_check("best time persisted to disk", cfg_err == OK and absf(float(cfg.get_value("progress", "best_time", 0.0)) - finish_time) < 0.001)

	# RUN AGAIN resets to the start platform and zero clock but keeps best.
	main.hud._replay_button.pressed.emit()
	await _wait_physics(5)
	_check("RUN AGAIN returns to the start platform with a fresh clock",
		main.state == 1 and main.on_start_platform and not main.timer_running and main.current_index == 0 and main.run_time < 0.2
			and main.player.global_position.distance_to(platform_spawn) < 40.0,
		"run_time=%.2f pos=%s" % [main.run_time, str(main.player.global_position)])
	_check("personal best survives replay", absf(main.best_time - finish_time) < 0.001, "best=%.2f" % main.best_time)
	_check("panel shows stored best", main.hud._best_value.text == "BEST  %s" % main.hud.format_time(finish_time), main.hud._best_value.text)

	# MENU returns to the title screen (title + Start only), keeping best.
	main.go_to_menu()
	await _wait_physics(3)
	_check("MENU returns to the title screen", main.state == 0 and main.hud._menu_root.visible and not main.hud._panel.visible)
	_check("best time survives returning to menu", absf(main.best_time - finish_time) < 0.001)

	print("GAME_FLOW_TESTS failures=", failures)
	quit(0 if failures == 0 else 1)
