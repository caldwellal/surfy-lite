extends RefCounted
## Pure Quake/Source-style movement rules used by the player controller and tests.
## All distances are in Source-like units (roughly inches); all times are seconds.

const WALK_SPEED := 250.0
const GROUND_ACCEL := 5.0
const GROUND_FRICTION := 4.0
const STOP_SPEED := 80.0

const AIR_ACCEL := 10.0
const AIR_WISH_CAP := 30.0

const GRAVITY := 800.0
const WALKABLE_NY := 0.7
const MAX_SPEED := 1600.0


static func accelerate_ground(velocity: Vector3, wish_dir: Vector3, dt: float) -> Vector3:
	if wish_dir.length_squared() < 0.000001:
		return velocity
	var wish := wish_dir.normalized()
	var current := velocity.dot(wish)
	var room := WALK_SPEED - current
	if room <= 0.0:
		return velocity
	var add := minf(GROUND_ACCEL * WALK_SPEED * dt, room)
	return velocity + wish * add


static func accelerate_air(velocity: Vector3, wish_dir: Vector3, dt: float) -> Vector3:
	if wish_dir.length_squared() < 0.000001:
		return velocity
	var wish := wish_dir.normalized()
	# The wish speed is capped at 30 in the air, but the acceleration step uses
	# the player's full 250 u/s wish speed. This is what lets a mouse turn refill
	# the 30-unit budget and build speed past the walking limit.
	var budget := minf(WALK_SPEED, AIR_WISH_CAP)
	var current := velocity.dot(wish)
	var room := budget - current
	if room <= 0.0:
		return velocity
	var add := minf(AIR_ACCEL * WALK_SPEED * dt, room)
	return velocity + wish * add


static func apply_friction(velocity: Vector3, dt: float) -> Vector3:
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horizontal.length()
	if speed < 0.001:
		return velocity
	var control := maxf(speed, STOP_SPEED)
	var drop := control * GROUND_FRICTION * dt
	var new_speed := maxf(speed - drop, 0.0)
	var scale := new_speed / speed
	velocity.x *= scale
	velocity.z *= scale
	return velocity


static func clip_velocity(velocity: Vector3, normal: Vector3) -> Vector3:
	var into := velocity.dot(normal)
	if into >= 0.0:
		return velocity
	return velocity - normal * into


static func is_walkable(normal: Vector3) -> bool:
	return normal.y > WALKABLE_NY


static func clamp_speed(velocity: Vector3) -> Vector3:
	var speed := velocity.length()
	if speed > MAX_SPEED:
		return velocity * (MAX_SPEED / speed)
	return velocity


static func wish_direction(yaw: float, strafe: float, forward: float) -> Vector3:
	# yaw = 0 looks along -Z. Strafe right is +X, forward is -Z.
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var wish := right * strafe + fwd * forward
	if wish.length_squared() > 1.0:
		wish = wish.normalized()
	return wish
