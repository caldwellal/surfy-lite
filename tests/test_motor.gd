extends SceneTree
## Pure movement-rule checks. Fast and deterministic: no scene or physics space.

const M = preload("res://scripts/surf_motor.gd")
const DT := 0.01

var failures := 0


func _check(name: String, ok: bool, detail: String = "") -> void:
	if ok:
		print("PASS  ", name, ("  " + detail) if detail != "" else "")
	else:
		failures += 1
		print("FAIL  ", name, "  ", detail)


func _initialize() -> void:
	# 1. Walking with W approaches 250 u/s and never exceeds it.
	var v := Vector3.ZERO
	for i in range(200):
		v = M.accelerate_ground(v, Vector3(0, 0, -1), DT)
	_check("ground walk tops out at 250", absf(v.length() - 250.0) < 0.05, "speed=%.3f" % v.length())

	# 2. Releasing W lets friction stop the player.
	var ground_speed_at_half_second := 0.0
	for i in range(100):
		v = M.apply_friction(v, DT)
		if i == 49:
			ground_speed_at_half_second = v.length()
	_check("friction stops a walker", v.length() < 0.5, "speed after 1s=%.3f, after 0.5s=%.1f" % [v.length(), ground_speed_at_half_second])

	# 3. Air: holding D without turning only creeps up to about 252.
	v = Vector3(0, 0, -250)
	for i in range(240):
		v = M.accelerate_air(v, Vector3(1, 0, 0), DT)
	_check("air strafe without turning plateaus near 252", v.length() > 251.5 and v.length() < 252.5, "speed=%.3f" % v.length())

	# 4. Air: sweeping the mouse with D held keeps building speed.
	v = Vector3(0, 0, -250)
	var wish := Vector3.ZERO
	for i in range(100):
		wish = v.cross(Vector3.UP).normalized()
		v = M.accelerate_air(v, wish, DT)
	_check("sweeping strafe builds speed past 250", v.length() > 320.0, "speed after 1.0s=%.1f" % v.length())

	# 5. Steep-face clipping removes only the inward component.
	var basis := Basis(Vector3(1, 0, 0), deg_to_rad(-7.0)) * Basis(Vector3(0, 0, 1), deg_to_rad(50.0))
	var n := basis.y
	_check("50 degree face is not walkable", not M.is_walkable(n), "n.y=%.3f" % n.y)
	var incoming := Vector3(0, -500, -500)
	var clipped := M.clip_velocity(incoming, n)
	_check("clip leaves zero inward velocity", absf(clipped.dot(n)) < 0.01, "dot=%.4f" % clipped.dot(n))
	_check("glancing clip keeps tangent speed", clipped.length() > 300.0, "in=%.1f out=%.1f" % [incoming.length(), clipped.length()])

	# 6. Walkable threshold is exactly 0.7.
	_check("threshold: 0.71 is ground", M.is_walkable(Vector3(0, 0.71, 0)))
	_check("threshold: 0.69 is steep", not M.is_walkable(Vector3(0, 0.69, 0)))

	# 7. Wish direction follows yaw (yaw=0 looks along -Z).
	var fwd := M.wish_direction(0.0, 0.0, 1.0)
	var right := M.wish_direction(0.0, 1.0, 0.0)
	var back := M.wish_direction(0.0, 0.0, -1.0)
	_check("yaw 0 forward is -Z", fwd.distance_to(Vector3(0, 0, -1)) < 0.001)
	_check("yaw 0 right is +X", right.distance_to(Vector3(1, 0, 0)) < 0.001)
	_check("S moves backward", back.distance_to(Vector3(0, 0, 1)) < 0.001)
	# Turning the view right by 90 degrees makes forward point along +X.
	var turned := M.wish_direction(deg_to_rad(-90.0), 0.0, 1.0)
	_check("turning view right aims forward at +X", turned.distance_to(Vector3(1, 0, 0)) < 0.001, str(turned))
	# Diagonal wish input is normalised, not faster.
	var diag := M.wish_direction(0.0, 1.0, 1.0)
	_check("diagonal wish is normalised", absf(diag.length() - 1.0) < 0.001)

	# 8. Speed clamp is a hard ceiling.
	var fast := M.clamp_speed(Vector3(0, 0, -5000))
	_check("speed clamp", absf(fast.length() - M.MAX_SPEED) < 0.01, "%.1f" % fast.length())

	print("MOTOR_TESTS failures=", failures)
	quit(0 if failures == 0 else 1)
