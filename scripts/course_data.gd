extends RefCounted
## Authoritative course layout. Every surf face is a smooth rolled sheet whose
## along-track height profile first descends and then curves up into a kicker.
## There are no side walls or guard rails: if you leave a face you fall.
##
## Coordinates: forward is -Z, right is +X, up is +Y.
## side = +1 builds a right-hand face (hold D); side = -1 builds a left-hand face (hold A).

const ROLL_DEG := 50.0
const ENTRY_SPEED := 280.0
const CAPSULE_RADIUS := 16.0
const SPAWN_ACROSS_FRACTION := 0.32
const SPAWN_S := 70.0
const LEAD_IN := 240.0
const PROFILE_SAMPLES := 64
const PROFILE_LEFT_SAMPLES := 8
const ACROSS_SEGMENTS := 4
const SHEET_THICKNESS := 24.0
const CHECKPOINT_RADIUS := 460.0
## Once a surfer is below the lowest possible surface of the target segment
## (its "doom_y"), there is no way to make the gap. After this many seconds of
## falling underneath, they are returned to the start platform.
const FALL_RESET_SECONDS := 1.0
const CATCH_SHIFT := 0.0

# Start platform: a large, flat deck above and just behind the first ramp.
# The player spawns standing here and begins the run by walking forward off it.
const PLATFORM_TOP_Y := 1330.0
const PLATFORM_WIDTH := 920.0
const PLATFORM_LENGTH := 1040.0
const PLATFORM_FRONT_Z := 40.0
const PLATFORM_SPAWN_Z := 200.0
const CAPSULE_HALF_HEIGHT := 36.0

## gap_x is the sideways shift of the NEXT ramp's entry relative to this lip
## (+ = right, - = left). Gaps are 60% longer than the original layout, ramps
## are half as long and 80% as wide, and every transfer sits off to one side.
## gap_z is 5x the previous layout for every ramp-to-ramp transfer (the first
## transition is from the walk-off start platform to ramp 1). Launch boost bands
## at the kicker lips ensure at least 1,500 u/s of launch speed for these gaps.
const DEFS := [
	{"name": "FIRST DROP", "stage": 0, "side": 1, "width": 400.0, "length": 1100.0, "pitch_down": 8.5, "pitch_up": 15.0, "bend_len": 190.0, "kicker_len": 150.0, "gap_z": 1840.0, "gap_drop": 250.0, "gap_x": -55.0, "boost": 1500.0},
	{"name": "OTHER HAND", "stage": 1, "side": -1, "width": 384.0, "length": 1150.0, "pitch_down": 8.5, "pitch_up": 15.0, "bend_len": 195.0, "kicker_len": 155.0, "gap_z": 1840.0, "gap_drop": 250.0, "gap_x": 65.0, "boost": 1500.0},
	{"name": "LONG LINE", "stage": 2, "side": 1, "width": 400.0, "length": 1500.0, "pitch_down": 8.0, "pitch_up": 15.0, "bend_len": 215.0, "kicker_len": 170.0, "gap_z": 1840.0, "gap_drop": 250.0, "gap_x": -75.0, "boost": 1500.0},

	{"name": "CROSS OVER", "stage": 3, "side": 1, "width": 384.0, "length": 1050.0, "pitch_down": 9.0, "pitch_up": 15.0, "bend_len": 190.0, "kicker_len": 150.0, "gap_z": 2000.0, "gap_drop": 230.0, "gap_x": -50.0, "boost": 1500.0},
	{"name": "CROSS OVER", "stage": 3, "side": -1, "width": 384.0, "length": 1150.0, "pitch_down": 8.5, "pitch_up": 15.0, "bend_len": 195.0, "kicker_len": 155.0, "gap_z": 1840.0, "gap_drop": 250.0, "gap_x": 70.0, "boost": 1500.0},

	{"name": "BACK ACROSS", "stage": 4, "side": -1, "width": 384.0, "length": 1050.0, "pitch_down": 9.5, "pitch_up": 15.0, "bend_len": 190.0, "kicker_len": 150.0, "gap_z": 2000.0, "gap_drop": 230.0, "gap_x": 60.0, "boost": 1500.0},
	{"name": "BACK ACROSS", "stage": 4, "side": 1, "width": 384.0, "length": 1175.0, "pitch_down": 8.5, "pitch_up": 15.0, "bend_len": 200.0, "kicker_len": 155.0, "gap_z": 1840.0, "gap_drop": 250.0, "gap_x": -55.0, "boost": 1500.0},

	{"name": "WIDE CROSSING", "stage": 5, "side": 1, "width": 400.0, "length": 1050.0, "pitch_down": 8.5, "pitch_up": 15.0, "bend_len": 190.0, "kicker_len": 150.0, "gap_z": 2400.0, "gap_drop": 390.0, "gap_x": -75.0, "boost": 1500.0},
	{"name": "WIDE CROSSING", "stage": 5, "side": -1, "width": 400.0, "length": 1350.0, "pitch_down": 8.5, "pitch_up": 15.0, "bend_len": 205.0, "kicker_len": 165.0, "gap_z": 1840.0, "gap_drop": 250.0, "gap_x": 80.0, "boost": 1500.0},

	{"name": "CASCADES", "stage": 6, "side": 1, "width": 384.0, "length": 1025.0, "pitch_down": 9.0, "pitch_up": 15.0, "bend_len": 185.0, "kicker_len": 150.0, "gap_z": 1840.0, "gap_drop": 250.0, "gap_x": -65.0, "boost": 1500.0},
	{"name": "CASCADES", "stage": 6, "side": -1, "width": 384.0, "length": 1075.0, "pitch_down": 9.0, "pitch_up": 15.0, "bend_len": 190.0, "kicker_len": 155.0, "gap_z": 1840.0, "gap_drop": 250.0, "gap_x": 50.0, "boost": 1500.0},
	{"name": "CASCADES", "stage": 6, "side": 1, "width": 384.0, "length": 1250.0, "pitch_down": 8.5, "pitch_up": 15.0, "bend_len": 200.0, "kicker_len": 160.0, "gap_z": 1840.0, "gap_drop": 250.0, "gap_x": -75.0, "boost": 1500.0},

	{"name": "FINISH LINE", "stage": 7, "side": -1, "width": 400.0, "length": 1450.0, "pitch_down": 8.5, "pitch_up": 16.0, "bend_len": 220.0, "kicker_len": 180.0, "gap_z": 0.0, "gap_drop": 0.0, "gap_x": 60.0, "boost": 1500.0},
]

const SECTION_COUNT := 8


static func slope_from_profile(ramp: Dictionary, s: float) -> float:
	var m_down := float(ramp["m_down"])
	var m_up := float(ramp["m_up"])
	var bend_start := float(ramp["bend_start"])
	var bend_len := float(ramp["bend_len"])
	if s <= bend_start or bend_len <= 0.001:
		return m_down
	if s >= bend_start + bend_len:
		return m_up
	var t := (s - bend_start) / bend_len
	var sm := t * t * (3.0 - 2.0 * t)
	return lerpf(m_down, m_up, sm)


static func slope_at(ramp: Dictionary, s: float) -> float:
	return slope_from_profile(ramp, s)


static func height_at(ramp: Dictionary, s: float) -> float:
	var ss: PackedFloat32Array = ramp["sample_s"]
	var gg: PackedFloat32Array = ramp["sample_g"]
	if ss.size() == 0:
		return 0.0
	if s <= ss[0]:
		return gg[0] + (s - ss[0]) * slope_at(ramp, ss[0])
	if s >= ss[ss.size() - 1]:
		return gg[gg.size() - 1] + (s - ss[ss.size() - 1]) * slope_at(ramp, ss[ss.size() - 1])
	for i in range(ss.size() - 1):
		if s <= ss[i + 1]:
			var t: float = (s - ss[i]) / maxf(ss[i + 1] - ss[i], 0.0001)
			return lerpf(gg[i], gg[i + 1], t)
	return gg[gg.size() - 1]


static func point_local(ramp: Dictionary, u: float, s: float) -> Vector3:
	var cos_b := float(ramp["cos_beta"])
	var sin_b := float(ramp["sin_beta"])
	return Vector3(u * cos_b, u * sin_b + height_at(ramp, s), -s)


static func point_world(ramp: Dictionary, u: float, s: float) -> Vector3:
	return (ramp["entry"] as Vector3) + point_local(ramp, u, s)


static func forward_at(ramp: Dictionary, s: float) -> Vector3:
	var m := slope_at(ramp, s)
	return Vector3(0.0, m, -1.0).normalized()


static func normal_at(ramp: Dictionary, s: float) -> Vector3:
	var cos_b := float(ramp["cos_beta"])
	var sin_b := float(ramp["sin_beta"])
	var m := slope_at(ramp, s)
	return Vector3(-sin_b, cos_b, cos_b * m).normalized()


static func _build_profile_samples(ramp: Dictionary) -> void:
	var s_start := -float(ramp["lead_in"])
	var s_end := float(ramp["length"])
	var left_n := PROFILE_LEFT_SAMPLES
	var right_n := PROFILE_SAMPLES
	var ss := PackedFloat32Array()
	var gg := PackedFloat32Array()

	# Integrate forward from s = 0 to the lip.
	var right_s := PackedFloat32Array()
	var right_g := PackedFloat32Array()
	right_s.resize(right_n + 1)
	right_g.resize(right_n + 1)
	right_s[0] = 0.0
	right_g[0] = 0.0
	for i in range(1, right_n + 1):
		var s0 := right_s[i - 1]
		var s1 := s_end * float(i) / float(right_n)
		right_s[i] = s1
		right_g[i] = right_g[i - 1] + 0.5 * (slope_from_profile(ramp, s0) + slope_from_profile(ramp, s1)) * (s1 - s0)

	# Integrate backward from s = 0 through the physical lead-in.
	var left_s := PackedFloat32Array()
	var left_g := PackedFloat32Array()
	left_s.resize(left_n + 1)
	left_g.resize(left_n + 1)
	left_s[left_n] = 0.0
	left_g[left_n] = 0.0
	for k in range(1, left_n + 1):
		var i2 := left_n - k
		var s_cur := left_s[i2 + 1]
		var s_prev := s_start * float(k) / float(left_n)
		left_s[i2] = s_prev
		left_g[i2] = left_g[i2 + 1] + 0.5 * (slope_from_profile(ramp, s_prev) + slope_from_profile(ramp, s_cur)) * (s_prev - s_cur)

	for k in range(left_n):
		ss.append(left_s[k])
		gg.append(left_g[k])
	for i in range(right_n + 1):
		ss.append(right_s[i])
		gg.append(right_g[i])
	ramp["sample_s"] = ss
	ramp["sample_g"] = gg


static func build() -> Dictionary:
	var ramps: Array[Dictionary] = []
	var entry_center := Vector3(0.0, 1200.0, 0.0)

	for i in range(DEFS.size()):
		var def: Dictionary = DEFS[i]
		var side := float(def["side"])
		var beta := deg_to_rad(ROLL_DEG) * side
		var width := float(def["width"])
		var length := float(def["length"])
		var m_down := -tan(deg_to_rad(float(def["pitch_down"])))
		var m_up := tan(deg_to_rad(float(def["pitch_up"])))
		var kicker_len := minf(float(def["kicker_len"]), length * 0.42)
		var bend_len := minf(float(def["bend_len"]), length - kicker_len - 300.0)
		bend_len = maxf(bend_len, 40.0)
		var bend_start := length - kicker_len - bend_len
		var lead_in := 0.0 if i == 0 else LEAD_IN

		var ramp := {
			"index": i,
			"name": def["name"],
			"stage": int(def["stage"]),
			"side": side,
			"key": "D" if side > 0.0 else "A",
			"roll_deg": ROLL_DEG,
			"beta": beta,
			"cos_beta": cos(beta),
			"sin_beta": sin(beta),
			"width": width,
			"length": length,
			"lead_in": lead_in,
			"m_down": m_down,
			"m_up": m_up,
			"bend_len": bend_len,
			"bend_start": bend_start,
			"kicker_len": kicker_len,
			"pitch_down_deg": float(def["pitch_down"]),
			"pitch_up_deg": float(def["pitch_up"]),
			"entry": entry_center,
			"gap_z": float(def["gap_z"]),
			"gap_drop": float(def["gap_drop"]),
			"gap_x": float(def["gap_x"]),
			"boost": float(def["boost"]),
			"boost_id": i,
		}
		_build_profile_samples(ramp)

		var lip_center := entry_center + Vector3(0.0, height_at(ramp, length), -length)
		ramp["lip_center"] = lip_center

		# Spawn low on the face near the entry, already gliding along the surface.
		var u_spawn := side * (SPAWN_ACROSS_FRACTION - 0.5) * width
		var s_spawn := minf(SPAWN_S, length * 0.08)
		var n_spawn := normal_at(ramp, s_spawn)
		var spawn_pos := entry_center + point_local(ramp, u_spawn, s_spawn) + n_spawn * (CAPSULE_RADIUS + 2.0)
		var spawn_vel := forward_at(ramp, s_spawn) * ENTRY_SPEED
		ramp["u_spawn"] = u_spawn
		ramp["s_spawn"] = s_spawn
		ramp["spawn_pos"] = spawn_pos
		ramp["spawn_vel"] = spawn_vel
		ramp["checkpoint_pos"] = lip_center + normal_at(ramp, length) * 26.0
		ramp["checkpoint_radius"] = CHECKPOINT_RADIUS
		# Below this height, every point of the face (even its low edge) is out
		# of reach. Falling underneath it starts the one-second miss timer.
		ramp["doom_y"] = lip_center.y - 0.5 * width * absf(sin(beta)) - 90.0
		ramp["finish"] = {}

		ramps.append(ramp)

		if i + 1 < DEFS.size():
			entry_center = lip_center + Vector3(float(def["gap_x"]), -float(def["gap_drop"]), -float(def["gap_z"]))

	# Finish basin beyond the last kicker.
	var last: Dictionary = ramps[ramps.size() - 1]
	var last_lip: Vector3 = last["lip_center"]
	var floor_top_y := last_lip.y - 200.0
	var floor_width := 3100.0
	var floor_length := 5600.0
	var floor_near_z := last_lip.z + 480.0
	var floor_center := Vector3(0.0, floor_top_y, floor_near_z - floor_length * 0.5)
	var finish := {
		"center": floor_center,
		"top_y": floor_top_y,
		"width": floor_width,
		"length": floor_length,
		"near_z": floor_near_z,
		"far_z": floor_near_z - floor_length,
		"trigger_z": last_lip.z - 240.0,
		"gate_z": last_lip.z - 780.0,
		"lip_z": last_lip.z,
		"lip_y": last_lip.y,
	}
	ramps[ramps.size() - 1]["finish"] = finish

	# Start platform aligned with the first ramp's entry lane.
	var first_side := float(DEFS[0]["side"])
	var first_beta := deg_to_rad(ROLL_DEG) * first_side
	var platform_x := first_side * (SPAWN_ACROSS_FRACTION - 0.5) * float(DEFS[0]["width"]) * cos(first_beta)
	var platform_center_z := PLATFORM_FRONT_Z + PLATFORM_LENGTH * 0.5
	var start := {
		"center": Vector3(platform_x, PLATFORM_TOP_Y, platform_center_z),
		"top_y": PLATFORM_TOP_Y,
		"width": PLATFORM_WIDTH,
		"length": PLATFORM_LENGTH,
		"thickness": 56.0,
		"front_z": PLATFORM_FRONT_Z,
		"spawn_pos": Vector3(platform_x, PLATFORM_TOP_Y + CAPSULE_HALF_HEIGHT + 0.5, PLATFORM_SPAWN_Z),
		"spawn_yaw": 0.0,
		"spawn_pitch": -0.24,
	}

	return {
		"ramps": ramps,
		"finish": finish,
		"start": start,
		"start_y": PLATFORM_TOP_Y,
		"end_y": floor_top_y,
	}
