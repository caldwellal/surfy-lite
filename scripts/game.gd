extends Node3D
## SurfyLite main orchestration: world setup, state machine, start platform,
## run timer, target tracking, fall reset and best-time persistence.

const CourseData = preload("res://scripts/course_data.gd")
const CourseBuilder = preload("res://scripts/course_builder.gd")
const PlayerScript = preload("res://scripts/player.gd")
const HudScript = preload("res://scripts/hud.gd")

const SAVE_PATH := "user://surfylite.cfg"
const SPAWN_PITCH := -0.14
const FADE_COLOR := Color(0.012, 0.035, 0.060, 1.0)
const HINT_ORANGE := Color("#ffb066")
const HINT_BLUE := Color("#9fe8ff")

enum State { MENU, PLAYING, FINISHED }

var state: int = State.MENU
var course: Dictionary
var ramps: Array
var finish: Dictionary
var player: CharacterBody3D
var hud: CanvasLayer
var current_index := 0
var run_time := 0.0
var best_time := 0.0
var new_best := false
var timer_running := false
var on_start_platform := true
var miss_timer := 0.0
var fade_rect: ColorRect
var _fade_tween: Tween
var _start_walk_label: Node3D


func _ready() -> void:
	_bind_inputs()
	course = CourseData.build()
	ramps = course["ramps"]
	finish = course["finish"]

	CourseBuilder.build(self, course)
	_start_walk_label = get_node_or_null("Course/StartPlatform/WalkForwardLabel")

	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)

	hud = HudScript.new()
	hud.name = "Hud"
	add_child(hud)
	hud.start_requested.connect(start_run)
	hud.restart_requested.connect(start_run)
	hud.menu_requested.connect(go_to_menu)

	_build_fade_overlay()
	_load_progress()
	hud.set_best_time(best_time)
	go_to_menu()


func _bind_inputs() -> void:
	_bind_key("move_left", KEY_A)
	_bind_key("move_right", KEY_D)
	_bind_key("move_forward", KEY_W)
	_bind_key("move_back", KEY_S)


func _bind_key(action: StringName, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == key:
			return
	var key_event := InputEventKey.new()
	key_event.physical_keycode = key
	InputMap.action_add_event(action, key_event)


func _build_fade_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	fade_rect = ColorRect.new()
	fade_rect.color = FADE_COLOR
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.modulate = Color(1.0, 1.0, 1.0, 0.0)
	layer.add_child(fade_rect)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _flash_fade(peak_alpha: float = 0.85) -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	fade_rect.modulate = Color(1.0, 1.0, 1.0, peak_alpha)
	_fade_tween = create_tween()
	_fade_tween.tween_property(fade_rect, "modulate:a", 0.0, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# ----------------------------------------------------------------------------
# Save data (best time only)
# ----------------------------------------------------------------------------

func _load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	best_time = maxf(float(cfg.get_value("progress", "best_time", 0.0)), 0.0)


func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("progress", "best_time", best_time)
	cfg.save(SAVE_PATH)


# ----------------------------------------------------------------------------
# Spawning and state changes
# ----------------------------------------------------------------------------

func _spawn_dict_for(index: int) -> Dictionary:
	var ramp: Dictionary = ramps[index]
	return {
		"pos": ramp["spawn_pos"],
		"vel": ramp["spawn_vel"],
		"yaw": 0.0,
		"pitch": SPAWN_PITCH,
	}


func _platform_spawn_dict() -> Dictionary:
	var start: Dictionary = course["start"]
	return {
		"pos": start["spawn_pos"],
		"vel": Vector3.ZERO,
		"yaw": float(start["spawn_yaw"]),
		"pitch": float(start["spawn_pitch"]),
		"grounded": true,
	}


func _place_player_on_platform() -> void:
	player.spawn_at(_platform_spawn_dict())
	player.grounded = true


func _set_player_at_spawn(index: int) -> void:
	player.spawn_at(_spawn_dict_for(index))


func go_to_menu() -> void:
	state = State.MENU
	player.deactivate()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	current_index = 0
	run_time = 0.0
	new_best = false
	timer_running = false
	on_start_platform = true
	miss_timer = 0.0
	# Scenic title-screen viewpoint looking down the course.
	player.spawn_at({
		"pos": Vector3(0.0, 1770.0, 430.0),
		"vel": Vector3.ZERO,
		"yaw": 0.03,
		"pitch": -0.44,
	})
	player.deactivate()
	# No directions on the title screen: hide the deck's painted walk-forward text.
	if _start_walk_label != null:
		_start_walk_label.visible = false
	hud.set_best_time(best_time)
	hud.show_menu()


func start_run() -> void:
	state = State.PLAYING
	run_time = 0.0
	new_best = false
	current_index = 0
	timer_running = false
	on_start_platform = true
	miss_timer = 0.0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.show_playing()
	hud.set_time(0.0)
	hud.set_speed(0.0)
	hud.set_best_time(best_time)
	if _start_walk_label != null:
		_start_walk_label.visible = true
	_place_player_on_platform()
	_update_section_hud()
	_show_platform_hint(false)
	_flash_fade(0.65)


func _show_platform_hint(respawned: bool = false) -> void:
	var text := "WALK OFF THE PLATFORM WITH  W   •   HOLD  D  TO CATCH THE ORANGE WALL"
	if respawned:
		text = "BACK ON THE PLATFORM   •   WALK OFF WITH  W  AND HOLD  D  TO CATCH THE ORANGE WALL"
	hud.show_hint(text, HINT_ORANGE)


## Falling underneath the target segment has no possible recovery. After one
## second below its doom height, the player is returned to the start platform.
## The run clock keeps running.
func _reset_to_start_platform_after_fall() -> void:
	current_index = 0
	on_start_platform = true
	miss_timer = 0.0
	_place_player_on_platform()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_update_section_hud()
	_show_platform_hint(true)
	_flash_fade(0.85)


func finish_run() -> void:
	if state != State.PLAYING:
		return
	state = State.FINISHED
	player.set_physics_process(false)
	player.look_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	new_best = best_time <= 0.0 or run_time < best_time
	if new_best:
		best_time = run_time
		_save_progress()
	hud.set_best_time(best_time)
	hud.show_finish(run_time, best_time, new_best)
	if new_best:
		_flash_fade(0.35)


# ----------------------------------------------------------------------------
# Target / HUD helpers
# ----------------------------------------------------------------------------

func _update_section_hud() -> void:
	var ramp: Dictionary = ramps[current_index]
	hud.set_section(int(ramp["stage"]), CourseData.SECTION_COUNT, str(ramp["name"]))
	hud.set_best_time(best_time)


func _show_hint_for(index: int, respawned: bool) -> void:
	var ramp: Dictionary = ramps[index]
	var key := str(ramp["key"])
	var accent: Color = HINT_ORANGE if key == "D" else HINT_BLUE
	var wall_name := "ORANGE" if key == "D" else "BLUE"
	var text := ""
	if index == 0:
		text = "HOLD  D  ON THE ORANGE WALL   •   MOUSE STEERS YOUR LINE"
	elif index == ramps.size() - 1:
		text = "LAST WALL   •   HOLD  A  ON THE BLUE FACE   •   RIDE THE BOOST BAND INTO THE FINISH BASIN"
	elif index == 1:
		text = "BOOST + GAP!   HOLD  A  ON THE BLUE WALL   •   STEER TO LINE UP THE LANDING"
	else:
		var prev_key := str(ramps[index - 1]["key"])
		if prev_key != key:
			text = "GAP!   RELEASE  %s  →  HOLD  %s  ON THE %s WALL   •   STEER TO CATCH IT" % [prev_key, key, wall_name]
		else:
			text = "KEEP HOLDING  %s  —  %s WALL AHEAD   •   STEER TO THE NEXT LANDING" % [key, wall_name]
	if respawned:
		text = "ON THE %s WALL   •   HOLD  %s   •   %s" % [wall_name, key, text]
	hud.show_hint(text, accent)


func _on_ramp_ahead_entered() -> void:
	if current_index + 1 >= ramps.size():
		return
	current_index += 1
	_update_section_hud()
	_show_hint_for(current_index, false)


# ----------------------------------------------------------------------------
# Simulation glue
# ----------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if state != State.PLAYING:
		return

	# Waiting on the start platform. Standing still before the first drop keeps
	# the clock at zero; after a fall reset the clock keeps running.
	if on_start_platform:
		if player.grounded:
			if timer_running:
				run_time += delta
			hud.set_time(run_time if timer_running else 0.0)
			hud.set_speed(player.get_speed())
			return
		on_start_platform = false
		miss_timer = 0.0
		if not timer_running:
			timer_running = true
		_show_hint_for(0, false)

	run_time += delta
	hud.set_time(run_time)
	hud.set_speed(player.get_speed())

	var pos := player.global_position

	# Passing a kicker lip arms the next segment as the landing target.
	var ramp: Dictionary = ramps[current_index]
	if current_index + 1 < ramps.size():
		var lip: Vector3 = ramp["lip_center"]
		var cp: Vector3 = ramp["checkpoint_pos"]
		if pos.z <= lip.z + 10.0 and pos.distance_to(cp) < float(ramp["checkpoint_radius"]):
			_on_ramp_ahead_entered()

	# Finish basin: any arrival inside the broad finish volume counts.
	var finish_ok: bool = (
		pos.z < float(finish["trigger_z"])
		and absf(pos.x - float(finish["center"].x)) < float(finish["width"]) * 0.5
		and pos.y < float(finish["top_y"]) + 260.0
		and pos.y > float(finish["top_y"]) - 150.0
	)
	if finish_ok:
		finish_run()
		return

	# Miss handling: once below every reachable point of the target segment,
	# there is no way to make it. One second of falling underneath resets to
	# the initial platform.
	var target: Dictionary = ramps[current_index]
	if pos.y < float(target["doom_y"]):
		miss_timer += delta
		if miss_timer >= CourseData.FALL_RESET_SECONDS:
			_reset_to_start_platform_after_fall()
			return
	else:
		miss_timer = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_F11:
			var w := get_window()
			if w.mode == Window.MODE_FULLSCREEN or w.mode == Window.MODE_EXCLUSIVE_FULLSCREEN:
				w.mode = Window.MODE_WINDOWED
			else:
				w.mode = Window.MODE_FULLSCREEN
			get_viewport().set_input_as_handled()
