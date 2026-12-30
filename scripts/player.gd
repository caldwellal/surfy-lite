extends CharacterBody3D
## First-person surf controller. Implements a custom collision sweep so Godot's
## normal floor/slope logic never interferes with Source-style surf physics.

const SurfMotor = preload("res://scripts/surf_motor.gd")

const CAPSULE_RADIUS := 16.0
const CAPSULE_HEIGHT := 72.0
const EYE_HEIGHT_FROM_CENTER := 28.0

var active := false
var look_enabled := true
var yaw := 0.0
var pitch := -0.14
# Fixed internal scale for OS mouse motion. There is no in-game sensitivity control.
var mouse_sensitivity := 0.115
var camera: Camera3D

var grounded := false
var contact_normal := Vector3.UP
var had_contact_this_tick := false
var time_since_contact := 0.0
var _used_boosts: Dictionary = {}
var collision_count_this_tick := 0
var last_collider_name := ""
var speed_fov_enabled := true

const BASE_FOV := 74.0
const MAX_FOV := 80.0
var _current_fov := BASE_FOV


func _ready() -> void:
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	up_direction = Vector3.UP
	floor_stop_on_slope = false
	floor_block_on_wall = false
	floor_constant_speed = false
	floor_max_angle = deg_to_rad(45.57)
	safe_margin = 0.02
	max_slides = 1
	collision_layer = 2
	collision_mask = 1
	add_to_group("player")

	var shape := CapsuleShape3D.new()
	shape.radius = CAPSULE_RADIUS
	shape.height = CAPSULE_HEIGHT
	var collider := CollisionShape3D.new()
	collider.shape = shape
	add_child(collider)

	camera = Camera3D.new()
	camera.name = "Camera"
	camera.position = Vector3(0.0, EYE_HEIGHT_FROM_CENTER, 0.0)
	camera.fov = BASE_FOV
	camera.near = 2.5
	camera.far = 65000.0
	camera.current = true
	add_child(camera)


func spawn_at(spawn: Dictionary) -> void:
	if is_inside_tree():
		global_position = spawn["pos"]
	else:
		position = spawn["pos"]
	velocity = spawn["vel"]
	yaw = float(spawn.get("yaw", 0.0))
	pitch = float(spawn.get("pitch", -0.14))
	rotation = Vector3(0.0, yaw, 0.0)
	if camera:
		camera.rotation = Vector3(pitch, 0.0, 0.0)
	grounded = bool(spawn.get("grounded", false))
	contact_normal = Vector3.UP
	had_contact_this_tick = false
	time_since_contact = 0.0
	_used_boosts.clear()
	collision_count_this_tick = 0
	_current_fov = BASE_FOV
	if camera:
		camera.fov = BASE_FOV
	if is_inside_tree():
		reset_physics_interpolation()
	active = true
	look_enabled = true
	set_physics_process(true)


func deactivate() -> void:
	active = false
	look_enabled = false
	set_physics_process(false)


## Launch boost band at a kicker lip. It channels the exit along the kicker's
## forward tangent and guarantees at least min_speed, while a faster arrival
## keeps its extra speed up to the global cap. This keeps the long-gap flights
## predictable even if the player was sliding sideways across the face.
func apply_launch_boost(min_speed: float, boost_id: int, launch_dir: Vector3) -> bool:
	if _used_boosts.has(boost_id):
		return false
	_used_boosts[boost_id] = true
	if launch_dir.length_squared() < 0.01:
		return false
	var speed := clampf(maxf(velocity.length(), min_speed), min_speed, SurfMotor.MAX_SPEED)
	velocity = launch_dir.normalized() * speed
	return true


func _input(event: InputEvent) -> void:
	# _input (rather than _unhandled_input) guarantees that the captured mouse
	# always aims the camera, even when the hidden cursor sits over a HUD panel.
	if not active or not look_enabled:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		yaw -= deg_to_rad(motion.relative.x * mouse_sensitivity)
		pitch = clampf(pitch - deg_to_rad(motion.relative.y * mouse_sensitivity), deg_to_rad(-88.0), deg_to_rad(88.0))


func _physics_process(delta: float) -> void:
	if not active:
		return
	# Keep the player body aligned with view yaw. The capsule is rotationally symmetric.
	rotation = Vector3(0.0, yaw, 0.0)
	camera.rotation = Vector3(pitch, 0.0, 0.0)

	var strafe := 0.0
	var forward := 0.0
	if InputMap.has_action("move_left") and InputMap.has_action("move_right"):
		strafe = Input.get_axis("move_left", "move_right")
	if InputMap.has_action("move_back") and InputMap.has_action("move_forward"):
		forward = Input.get_axis("move_back", "move_forward")
	var wish_dir := SurfMotor.wish_direction(yaw, strafe, forward)

	if grounded:
		velocity = SurfMotor.apply_friction(velocity, delta)
		velocity = SurfMotor.accelerate_ground(velocity, wish_dir, delta)
	else:
		velocity = SurfMotor.accelerate_air(velocity, wish_dir, delta)
		velocity.y -= SurfMotor.GRAVITY * delta
	velocity = SurfMotor.clamp_speed(velocity)

	_move_surf(delta)
	if had_contact_this_tick:
		time_since_contact = 0.0
	else:
		time_since_contact += delta

	if speed_fov_enabled and camera:
		var fast_t := clampf((velocity.length() - 300.0) / 900.0, 0.0, 1.0)
		var target_fov := lerpf(BASE_FOV, MAX_FOV, fast_t)
		_current_fov = lerpf(_current_fov, target_fov, clampf(delta * 5.0, 0.0, 1.0))
		camera.fov = _current_fov


func _move_surf(dt: float) -> void:
	var was_grounded := grounded
	var remaining := dt
	var hit_walkable := false
	had_contact_this_tick = false
	collision_count_this_tick = 0
	last_collider_name = ""

	for _iteration in range(6):
		var speed := velocity.length()
		if speed < 0.02 or remaining <= 0.000001:
			break
		var motion := velocity * remaining
		var motion_len := motion.length()
		if motion_len < 0.001:
			break
		var col := move_and_collide(motion, false, 0.02, true, 8)
		if col == null:
			remaining = 0.0
			break

		collision_count_this_tick += 1
		var travel_len := col.get_travel().length()
		var used := clampf(travel_len / motion_len, 0.0, 1.0) * remaining
		remaining = maxf(0.0, remaining - used)

		var n := col.get_normal()
		contact_normal = n
		had_contact_this_tick = true
		var hit_collider := col.get_collider()
		if hit_collider is Node:
			var owner_node := (hit_collider as Node).get_parent()
			last_collider_name = "%s/%s" % [owner_node.name if owner_node else "?", (hit_collider as Node).name]
		if SurfMotor.is_walkable(n):
			hit_walkable = true
		if velocity.dot(n) < 0.0:
			velocity = SurfMotor.clip_velocity(velocity, n)

	# Persist ground contact while walking on flat floors. If the floor vanished we
	# walked off an edge and return to air rules.
	if was_grounded and not hit_walkable:
		var probe := move_and_collide(Vector3(0.0, -8.0, 0.0), true, 0.02, true, 2)
		if probe != null and SurfMotor.is_walkable(probe.get_normal()):
			hit_walkable = true
			had_contact_this_tick = true
			var snap := probe.get_travel()
			if snap.y < 0.0:
				global_position += snap

	grounded = hit_walkable


func get_speed() -> float:
	return velocity.length()


func get_flat_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()
