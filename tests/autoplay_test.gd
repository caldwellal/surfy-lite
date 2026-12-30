extends SceneTree
## Headless gameplay check. By default a bot holds the wall key on each face and
## air-strafes (A/D + view yaw) toward the next face, and must finish cleanly.
## Pass --hold-only to test a stricter bot that never steers in the air; with
## the offset/longer gaps it is expected to miss a transfer or two.

const CourseData = preload("res://scripts/course_data.gd")
const CourseBuilder = preload("res://scripts/course_builder.gd")
const PlayerScript = preload("res://scripts/player.gd")

const DT := 0.01
const MAX_TICKS := 18000  # 180 simulated seconds

var course: Dictionary
var ramps: Array
var finish: Dictionary
var world_root: Node3D
var player: CharacterBody3D
var ramp_index := 0
var ticks := 0
var time_sim := 0.0
var fails := 0
var max_speed := 0.0
var done := false
var advancing := false
var last_fail_ramp := -1
var fail_log: Array[String] = []
var checkpoint_speeds: Array[float] = []
var checkpoint_times: Array[float] = []
var steer_mode := false
var transfer_pending := false
var transfer_old_key := ""
var miss_timer := 0.0


func _initialize() -> void:
	steer_mode = not ("--hold-only" in OS.get_cmdline_user_args())
	_bind_action("move_left", KEY_A)
	_bind_action("move_right", KEY_D)
	_bind_action("move_forward", KEY_W)
	_bind_action("move_back", KEY_S)

	course = CourseData.build()
	ramps = course["ramps"]
	finish = course["finish"]
	if "--dump" in OS.get_cmdline_user_args():
		for rr in ramps:
			var span_half: float = float(rr["width"]) * 0.5 * float(rr["cos_beta"])
			var ex: float = float(rr["entry"].x)
			print("RAMP %02d side=%s entry=%s lip=%s span_x=[%.1f..%.1f]" % [
				int(rr["index"]) + 1, rr["key"], str((rr["entry"] as Vector3).snapped(Vector3(1, 1, 1))),
				str((rr["lip_center"] as Vector3).snapped(Vector3(1, 1, 1))), ex - span_half, ex + span_half
			])

	world_root = Node3D.new()
	world_root.name = "TestWorld"
	get_root().add_child(world_root)
	CourseBuilder.build(world_root, course)

	player = PlayerScript.new()
	player.name = "Player"
	world_root.add_child(player)

	var start_index := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--start="):
			start_index = clampi(int(arg.trim_prefix("--start=")), 0, ramps.size() - 1)
	ramp_index = start_index
	_spawn_ramp(start_index)
	physics_frame.connect(_on_physics_frame)


func _bind_action(action: String, key: Key) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var ev := InputEventKey.new()
	ev.physical_keycode = key
	InputMap.action_add_event(action, ev)


func _spawn_ramp(index: int) -> void:
	transfer_pending = false
	transfer_old_key = ""
	miss_timer = 0.0
	var ramp: Dictionary = ramps[index]
	player.spawn_at({
		"pos": ramp["spawn_pos"],
		"vel": ramp["spawn_vel"],
		"yaw": 0.0,
		"pitch": -0.14,
	})
	player.set_physics_process(true)


## Air control used by --steer mode: aim for a comfortable landing on the
## current target face and air-strafe toward it. Only A, D and view yaw are used.
func _steer_air(crop: Dictionary) -> void:
	# Lead the target down the face as we approach it so the bot never tries to
	# turn around and aim at a landing point it has already flown past.
	var length := float(crop["length"])
	var progress := float((crop["entry"] as Vector3).z) - player.global_position.z
	var s_target := clampf(maxf(0.50 * length, progress + 260.0), 0.50 * length, 0.90 * length)
	# Aim a little toward the high side so a hard landing slides into the middle
	# of the face rather than all the way off the low edge.
	var target := CourseData.point_world(crop, float(crop["side"]) * 0.06 * float(crop["width"]), s_target)
	var to := target - player.global_position
	to.y = 0.0
	var vh := Vector3(player.velocity.x, 0.0, player.velocity.z)
	if vh.length() < 20.0 or to.length_squared() < 1.0:
		if float(crop["side"]) > 0.0:
			Input.action_press("move_right")
		else:
			Input.action_press("move_left")
		player.yaw = 0.0
		return
	var vhat := vh.normalized()
	var desired := to.normalized()
	var perp := desired - vhat * desired.dot(vhat)
	var wish := desired
	if perp.length() > 0.02:
		wish = perp.normalized()
	# vhat x UP is the horizontal right vector of the current velocity.
	var right_of_v := vhat.cross(Vector3.UP)
	var use_right := wish.dot(right_of_v) >= 0.0
	if use_right:
		Input.action_press("move_right")
		player.yaw = atan2(-wish.z, wish.x)
	else:
		Input.action_press("move_left")
		player.yaw = atan2(wish.z, -wish.x)
	player.pitch = -0.14


func _press_key(key: String) -> void:
	if key == "D":
		Input.action_press("move_right")
	else:
		Input.action_press("move_left")


func _on_physics_frame() -> void:
	if done:
		return
	ticks += 1
	time_sim = ticks * DT

	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")
	var crop: Dictionary = ramps[ramp_index]
	if steer_mode and transfer_pending:
		var target_name: String = "Ramp%02d_%s" % [ramp_index + 1, str(crop["key"])]
		if player.had_contact_this_tick and player.last_collider_name.begins_with(target_name):
			# Landed on the new face: from here on simply hold its wall key.
			transfer_pending = false
			transfer_old_key = ""
		elif player.had_contact_this_tick:
			# Still finishing the old face's lip: keep leaning on the old wall.
			_press_key(transfer_old_key)
			player.yaw = 0.0
			player.pitch = -0.14
			# Skip the normal on-face hold for this tick.
			crop = {}
		else:
			_steer_air(crop)
			crop = {}
	if not crop.is_empty():
		_press_key(str(crop["key"]))
		player.yaw = 0.0
		player.pitch = -0.14

	# Values checked here are from the previous physics tick.
	max_speed = maxf(max_speed, player.get_speed())

	var pos := player.global_position
	if "--trace" in OS.get_cmdline_user_args() and ticks >= 430 and ticks <= 720 and ticks % 10 == 0:
		print("TRACE t=%.2f ramp=%d pos=%s vel=%s grounded=%s hits=%d n=%s hit=%s" % [
			time_sim, ramp_index, str(pos.snapped(Vector3(1, 1, 1))), str(player.velocity.snapped(Vector3(1, 1, 1))),
			str(player.grounded), player.collision_count_this_tick, str(player.contact_normal.snapped(Vector3(0.01, 0.01, 0.01))), player.last_collider_name
		])
	var finish_ok: bool = (
		pos.z < float(finish["trigger_z"])
		and absf(pos.x - float(finish["center"].x)) < float(finish["width"]) * 0.5
		and pos.y < float(finish["top_y"]) + 260.0
		and pos.y > float(finish["top_y"]) - 120.0
	)
	if finish_ok:
		done = true
		var total_time := time_sim
		print("AUTOPLAY_FINISH time=%.2f fails=%d max_speed=%.1f stage=%d" % [total_time, fails, max_speed, int(ramp_index)])
		print("CHECKPOINT_SPEEDS=", checkpoint_speeds)
		print("CHECKPOINT_TIMES=", checkpoint_times)
		if fails > 0:
			print("FAIL_DETAILS:")
			for line in fail_log:
				print("  ", line)
		quit(0 if fails == 0 else 2)
		return

	if pos.y < float(ramps[ramp_index]["doom_y"]):
		miss_timer += DT
		if miss_timer >= CourseData.FALL_RESET_SECONDS:
			fails += 1
			var msg := "fail#%d from_ramp=%d stage=%d side=%s t=%.2f pos=%s speed=%.1f" % [
				fails, ramp_index, int(ramps[ramp_index]["stage"]), ramps[ramp_index]["key"], time_sim,
				str(pos.snapped(Vector3(1, 1, 1))), player.get_speed()
			]
			print("AUTOPLAY_MISS ", msg)
			fail_log.append(msg)
			last_fail_ramp = ramp_index
			_spawn_ramp(ramp_index)
			return
	else:
		miss_timer = 0.0

	if ramp_index + 1 < ramps.size():
		var cp: Vector3 = ramps[ramp_index]["checkpoint_pos"]
		var lip: Vector3 = ramps[ramp_index]["lip_center"]
		if pos.z <= lip.z + 10.0 and pos.distance_to(cp) < float(ramps[ramp_index]["checkpoint_radius"]):
			checkpoint_speeds.append(snappedf(player.get_speed(), 0.1))
			checkpoint_times.append(snappedf(time_sim, 0.01))
			transfer_old_key = str(ramps[ramp_index]["key"])
			transfer_pending = true
			ramp_index += 1
			print("CHECKPOINT %d stage=%d next_key=%s t=%.2f speed=%.1f" % [
				ramp_index, int(ramps[ramp_index]["stage"]) + 1, ramps[ramp_index]["key"], time_sim, player.get_speed()
			])

	if ticks >= MAX_TICKS:
		done = true
		print("AUTOPLAY_TIMEOUT stage=%d ramp=%d pos=%s speed=%.1f fails=%d" % [
			int(ramps[ramp_index]["stage"]) + 1, ramp_index, str(player.global_position), player.get_speed(), fails
		])
		quit(1)
