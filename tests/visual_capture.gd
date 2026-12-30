extends SceneTree
## Visual smoke test: opens the real game scene, starts via the START button,
## walks off the platform, rides the first ramp, and saves screenshots of the
## title screen, start platform, gameplay, later sections and finish panel.
## Run it without --headless.

var main: Node
var out_dir: String


func _initialize() -> void:
	out_dir = ProjectSettings.globalize_path("res://build/shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var packed: PackedScene = load("res://scenes/main.tscn")
	main = packed.instantiate()
	root.add_child(main)
	call_deferred("_run")


func _snap(file_name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_viewport().get_texture().get_image()
	var err := img.save_png(out_dir.path_join(file_name))
	print("SHOT ", file_name, " err=", err, " size=", img.get_size())


func _wait_frames(count: int) -> void:
	for i in range(count):
		await process_frame


func _run() -> void:
	await _wait_frames(20)
	await _snap("menu.png")

	main.start_run()
	await _wait_frames(8)
	await _snap("start_platform.png")

	# Walk forward off the platform with W, then hold D on the first ramp.
	Input.action_press("move_forward")
	for i in range(400):
		await physics_frame
		if not main.player.grounded:
			break
	Input.action_release("move_forward")
	await physics_frame
	await physics_frame
	Input.action_press("move_right")
	for i in range(170):
		await physics_frame
	await _wait_frames(2)
	await _snap("play.png")
	Input.action_release("move_right")
	Input.action_release("move_left")

	# Jump directly to a later section for a representative in-run view.
	main.current_index = 7
	main._set_player_at_spawn(7)
	main.player.look_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	main._update_section_hud()
	main._show_hint_for(7, false)
	Input.action_press("move_right")
	for i in range(140):
		await physics_frame
	await _wait_frames(2)
	await _snap("play_wide.png")
	Input.action_release("move_right")

	# Final approach toward the finish gate.
	main.current_index = 12
	main._set_player_at_spawn(12)
	main.player.look_enabled = true
	main._update_section_hud()
	main._show_hint_for(12, false)
	Input.action_press("move_left")
	for i in range(190):
		await physics_frame
	await _wait_frames(2)
	await _snap("finish_approach.png")
	Input.action_release("move_left")

	# Show the finish view inside the compact left panel.
	main.player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	main.hud.set_best_time(27.70)
	main.hud.show_finish(27.70, 27.70, true)
	await _wait_frames(5)
	await _snap("finish.png")

	print("VISUAL_CAPTURE_DONE")
	quit(0)
