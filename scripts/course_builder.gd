extends RefCounted
## Builds the 3D world from course data: sky, lighting, sea, open curved surf
## sheets, finish basin, collision meshes, edge ribbons and signage.
## Surf faces have no side walls: leaving a face means falling.

const CourseData = preload("res://scripts/course_data.gd")
const BoostPadScript = preload("res://scripts/boost_pad.gd")

const COLOR_RIGHT_FACE := Color("#d8793f")
const COLOR_LEFT_FACE := Color("#2b95b8")
const COLOR_RIGHT_TRIM := Color("#ffd08a")
const COLOR_LEFT_TRIM := Color("#a8ecff")
const COLOR_BODY_RIGHT := Color("#3b2925")
const COLOR_BODY_LEFT := Color("#172c3c")
const COLOR_INK := Color("#081a29")
const COLOR_PAPER := Color("#fff3df")
const COLOR_FINISH := Color("#7fe0b0")
const GRID_CELL := 120.0

static var _grid_tex: ImageTexture
static var _materials := {}


static func build(root: Node3D, course: Dictionary) -> Node3D:
	_ensure_assets()
	_build_environment(root, course)

	var world := Node3D.new()
	world.name = "Course"
	root.add_child(world)

	_build_start_platform(world, course["start"])
	for ramp in course["ramps"]:
		_build_ramp(world, ramp)

	_build_finish(world, course["finish"])
	_build_sea(world, course)
	return world


static func _ensure_assets() -> void:
	if _grid_tex != null:
		return
	_grid_tex = _make_grid_texture()

	var right_body := StandardMaterial3D.new()
	right_body.albedo_color = COLOR_BODY_RIGHT
	right_body.roughness = 0.92
	right_body.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["body_right"] = right_body

	var left_body := StandardMaterial3D.new()
	left_body.albedo_color = COLOR_BODY_LEFT
	left_body.roughness = 0.92
	left_body.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials["body_left"] = left_body

	_materials["trim_right"] = _trim_material(COLOR_RIGHT_TRIM, 0.45)
	_materials["trim_left"] = _trim_material(COLOR_LEFT_TRIM, 0.45)
	_materials["trim_lip"] = _trim_material(Color("#fff0c9"), 0.5)
	_materials["trim_finish"] = _trim_material(COLOR_FINISH, 0.5)
	_materials["gate"] = _trim_material(Color("#b6dccd"), 0.22)
	_materials["boost"] = _trim_material(Color("#fff7d6"), 0.95)

	var sea := StandardMaterial3D.new()
	sea.albedo_color = Color("#145a7b")
	sea.albedo_texture = _grid_tex
	sea.roughness = 0.42
	sea.metallic = 0.05
	sea.uv1_scale = Vector3(90.0, 110.0, 1.0)
	sea.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_materials["sea"] = sea


static func _trim_material(color: Color, emission_energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.45
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = emission_energy
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func _make_grid_texture() -> ImageTexture:
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var v := 0.76
			if ((x / 64) + (y / 64)) % 2 == 0:
				v = 0.735
			if x <= 1 or x >= size - 2 or y <= 1 or y >= size - 2:
				v = 0.98
			elif x == 64 or y == 64:
				v = 0.84
			var dither := float(((x * 17 + y * 31 + (x * y) % 13) % 7) - 3) * 0.0025
			v = clampf(v + dither, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _face_material(side: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = COLOR_RIGHT_FACE if side > 0.0 else COLOR_LEFT_FACE
	mat.albedo_texture = _grid_tex
	mat.roughness = 0.8
	mat.metallic = 0.0
	mat.uv1_scale = Vector3.ONE
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


static func _build_environment(root: Node3D, course: Dictionary) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#173e6b")
	sky_mat.sky_horizon_color = Color("#ffc690")
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color("#0b2942")
	sky_mat.ground_horizon_color = Color("#eaa878")
	sky_mat.ground_curve = 0.08
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.08
	sky_mat.sky_energy_multiplier = 1.0
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.95
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.05
	env.fog_enabled = true
	env.fog_light_color = Color("#e8b28c")
	env.fog_light_energy = 0.88
	env.fog_density = 0.000030
	env.fog_sky_affect = 0.20
	env.fog_aerial_perspective = 0.30
	env.glow_enabled = false

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-46.0, -32.0, 0.0)
	sun.light_color = Color("#fff0d6")
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 3600.0
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.08
	sun.shadow_normal_bias = 1.6
	root.add_child(sun)


static func _build_sea(world: Node3D, course: Dictionary) -> void:
	var finish: Dictionary = course["finish"]
	var plane := PlaneMesh.new()
	plane.size = Vector2(120000.0, 120000.0)
	plane.material = _materials["sea"]
	var sea := MeshInstance3D.new()
	sea.name = "Sea"
	sea.mesh = plane
	# Far below every possible fall path, so a two-second fall always ends above it.
	sea.position = Vector3(0.0, float(finish["top_y"]) - 4300.0, float(finish["center"].z) + 6000.0)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(sea)


# ----------------------------------------------------------------------------
# Start platform
# ----------------------------------------------------------------------------

static func _build_start_platform(world: Node3D, start: Dictionary) -> void:
	var width := float(start["width"])
	var length := float(start["length"])
	var thickness := float(start["thickness"])
	var center: Vector3 = start["center"]

	var node := Node3D.new()
	node.name = "StartPlatform"
	node.position = center
	world.add_child(node)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color("#1d3642")
	body_mat.roughness = 0.9
	_add_box(node, Vector3(width, thickness, length), Vector3(0.0, -thickness * 0.5 - 0.15, 0.0), body_mat, "Body")

	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_color = Color("#7da5a1")
	deck_mat.albedo_texture = _grid_tex
	deck_mat.roughness = 0.86
	deck_mat.uv1_scale = Vector3(width / 105.0, length / 105.0, 1.0)
	deck_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var deck := PlaneMesh.new()
	deck.size = Vector2(width, length)
	deck.material = deck_mat
	var deck_mi := MeshInstance3D.new()
	deck_mi.name = "DeckFace"
	deck_mi.mesh = deck
	node.add_child(deck_mi)

	# Highlight the forward edge the player has to walk off.
	_add_box(node, Vector3(width - 8.0, 10.0, 22.0), Vector3(0.0, 3.0, -length * 0.5 + 12.0), _materials["trim_right"], "FrontEdge", false)
	_add_box(node, Vector3(16.0, 10.0, length - 8.0), Vector3(-width * 0.5 + 10.0, 3.0, 0.0), _materials["trim_left"], "LeftEdge", false)
	_add_box(node, Vector3(16.0, 10.0, length - 8.0), Vector3(width * 0.5 - 10.0, 3.0, 0.0), _materials["trim_left"], "RightEdge", false)
	_add_box(node, Vector3(width - 8.0, 10.0, 22.0), Vector3(0.0, 3.0, length * 0.5 - 12.0), _materials["trim_lip"], "BackEdge", false)

	# Floor lettering: text top points forward, readable as you walk toward the edge.
	var walk_label := Label3D.new()
	walk_label.name = "WalkForwardLabel"
	walk_label.text = "WALK FORWARD"
	walk_label.font_size = 96
	walk_label.pixel_size = 0.38
	walk_label.modulate = COLOR_PAPER
	walk_label.outline_modulate = COLOR_INK
	walk_label.outline_size = 20
	walk_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	walk_label.position = Vector3(0.0, 2.2, -455.0)
	walk_label.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	walk_label.shaded = true
	node.add_child(walk_label)

	var static_body := StaticBody3D.new()
	static_body.name = "Collider"
	static_body.collision_layer = 1
	static_body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, thickness, length)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, -thickness * 0.5, 0.0)
	static_body.add_child(col)

	# Invisible walls on the left, right and back edges keep the player on the
	# deck while they walk around. The front edge stays fully open so walking
	# forward is the only way to start the drop toward the first ramp.
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(40.0, 520.0, length + 80.0)
	for side_sign in [-1.0, 1.0]:
		var side_col := CollisionShape3D.new()
		side_col.shape = wall_shape
		side_col.position = Vector3(float(side_sign) * (width * 0.5 + 20.0), 210.0, 0.0)
		static_body.add_child(side_col)
	var back_shape := BoxShape3D.new()
	back_shape.size = Vector3(width + 120.0, 520.0, 40.0)
	var back_col := CollisionShape3D.new()
	back_col.shape = back_shape
	back_col.position = Vector3(0.0, 210.0, length * 0.5 + 20.0)
	static_body.add_child(back_col)
	node.add_child(static_body)


# ----------------------------------------------------------------------------
# Curved surf sheet mesh builders
# ----------------------------------------------------------------------------

static func _sheet_vertex_count(ramp: Dictionary) -> int:
	return (ramp["sample_s"] as PackedFloat32Array).size() * (CourseData.ACROSS_SEGMENTS + 1)


static func _build_top_mesh(ramp: Dictionary) -> ArrayMesh:
	var width := float(ramp["width"])
	var ss: PackedFloat32Array = ramp["sample_s"]
	var n_s := ss.size()
	var n_u := CourseData.ACROSS_SEGMENTS + 1
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var faces := PackedVector3Array()

	for i in range(n_s):
		var s := ss[i]
		var n := CourseData.normal_at(ramp, s)
		for j in range(n_u):
			var t := float(j) / float(n_u - 1)
			var u := lerpf(-width * 0.5, width * 0.5, t)
			verts.append(CourseData.point_local(ramp, u, s))
			normals.append(n)
			uvs.append(Vector2(u / GRID_CELL, s / GRID_CELL))

	# Godot treats clockwise triangles as front faces. With u increasing right
	# and s increasing forward (down the screen), a -> c -> b faces the sky.
	for i in range(n_s - 1):
		for j in range(n_u - 1):
			var a := i * n_u + j
			var b := a + 1
			var c := (i + 1) * n_u + j
			var d := c + 1
			indices.append(a)
			indices.append(c)
			indices.append(b)
			indices.append(b)
			indices.append(c)
			indices.append(d)
			faces.append(verts[a])
			faces.append(verts[c])
			faces.append(verts[b])
			faces.append(verts[b])
			faces.append(verts[c])
			faces.append(verts[d])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _face_material(float(ramp["side"])))
	ramp["_collision_faces"] = faces
	return mesh


static func _build_under_mesh(ramp: Dictionary) -> ArrayMesh:
	# Underside and thin edge skirts give the sheet visual thickness. Only the
	# top surface is used for collision, so this is purely cosmetic.
	var width := float(ramp["width"])
	var ss: PackedFloat32Array = ramp["sample_s"]
	var n_s := ss.size()
	var n_u := CourseData.ACROSS_SEGMENTS + 1
	var thick := CourseData.SHEET_THICKNESS
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()

	# Top grid (for skirt attachment), normals outward.
	for i in range(n_s):
		var s := ss[i]
		var n := CourseData.normal_at(ramp, s)
		for j in range(n_u):
			var t := float(j) / float(n_u - 1)
			var u := lerpf(-width * 0.5, width * 0.5, t)
			verts.append(CourseData.point_local(ramp, u, s))
			normals.append(n)
	# Bottom grid, offset against the normal.
	var base := verts.size()
	for i in range(n_s):
		var s := ss[i]
		var n := CourseData.normal_at(ramp, s)
		for j in range(n_u):
			var t := float(j) / float(n_u - 1)
			var u := lerpf(-width * 0.5, width * 0.5, t)
			verts.append(CourseData.point_local(ramp, u, s) - n * thick)
			normals.append(-n)

	# Bottom triangles (reverse winding; material is double-sided anyway).
	for i in range(n_s - 1):
		for j in range(n_u - 1):
			var a := base + i * n_u + j
			var b := a + 1
			var c := base + (i + 1) * n_u + j
			var d := c + 1
			indices.append_array([a, c, b, b, c, d])

	# Skirts down both long edges.
	for edge_j in [0, n_u - 1]:
		for i in range(n_s - 1):
			var t0: int = i * n_u + int(edge_j)
			var t1: int = (i + 1) * n_u + int(edge_j)
			var b0: int = base + t0
			var b1: int = base + t1
			indices.append_array([t0, t1, b0, b0, t1, b1])

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _materials["body_right"] if float(ramp["side"]) > 0.0 else _materials["body_left"])
	return mesh


static func _build_edge_ribbon(ramp: Dictionary, u_center: float, strip_width: float, mat: Material) -> ArrayMesh:
	var ss: PackedFloat32Array = ramp["sample_s"]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for i in range(ss.size()):
		var s := ss[i]
		var n := CourseData.normal_at(ramp, s)
		verts.append(CourseData.point_local(ramp, u_center - strip_width * 0.5, s) + n * 1.8)
		verts.append(CourseData.point_local(ramp, u_center + strip_width * 0.5, s) + n * 1.8)
		normals.append(n)
		normals.append(n)
	for i in range(ss.size() - 1):
		var a := i * 2
		indices.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	return mesh


static func _build_ramp(world: Node3D, ramp: Dictionary) -> void:
	var side := float(ramp["side"])
	var width := float(ramp["width"])
	var length := float(ramp["length"])
	var entry: Vector3 = ramp["entry"]

	var node := Node3D.new()
	node.name = "Ramp%02d_%s" % [int(ramp["index"]) + 1, ramp["key"]]
	node.position = entry
	world.add_child(node)

	var top := MeshInstance3D.new()
	top.name = "SurfFace"
	top.mesh = _build_top_mesh(ramp)
	node.add_child(top)

	var under := MeshInstance3D.new()
	under.name = "Underside"
	under.mesh = _build_under_mesh(ramp)
	under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(under)

	var trim_mat: StandardMaterial3D = _materials["trim_right"] if side > 0.0 else _materials["trim_left"]
	var high_edge := MeshInstance3D.new()
	high_edge.name = "HighEdge"
	high_edge.mesh = _build_edge_ribbon(ramp, side * (width * 0.5 - 7.0), 14.0, trim_mat)
	high_edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(high_edge)

	var low_edge := MeshInstance3D.new()
	low_edge.name = "LowEdge"
	low_edge.mesh = _build_edge_ribbon(ramp, -side * (width * 0.5 - 5.0), 10.0, _materials["trim_lip"])
	low_edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(low_edge)

	# Bold key letter lying on the descending part of the face near the entrance.
	var s_label := minf(CourseData.SPAWN_S + 230.0, length * 0.28)
	var u_label := side * 0.01 * width
	var n_label := CourseData.normal_at(ramp, s_label)
	var f_label := CourseData.forward_at(ramp, s_label)
	var r_label := f_label.cross(n_label).normalized()
	var key_label := Label3D.new()
	key_label.name = "Key" + str(ramp["key"])
	key_label.text = str(ramp["key"])
	key_label.font_size = 220
	key_label.pixel_size = 0.72
	key_label.modulate = COLOR_PAPER
	key_label.outline_modulate = COLOR_BODY_RIGHT if side > 0.0 else COLOR_BODY_LEFT
	key_label.outline_size = 26
	key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key_label.shaded = true
	key_label.transform = Transform3D(Basis(r_label, f_label, n_label), CourseData.point_local(ramp, u_label, s_label) + n_label * 2.2)
	node.add_child(key_label)

	# Section number floating above the high edge, billboarded to the player.
	var stage_label := Label3D.new()
	stage_label.name = "Section"
	stage_label.text = "%02d" % (int(ramp["stage"]) + 1)
	stage_label.font_size = 64
	stage_label.pixel_size = 1.15
	stage_label.modulate = trim_mat.albedo_color
	stage_label.outline_modulate = COLOR_INK
	stage_label.outline_size = 18
	stage_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	var edge_s := minf(130.0, length * 0.12)
	var sec_pos := CourseData.point_local(ramp, side * (width * 0.5 + 34.0), edge_s) + Vector3(0.0, 96.0, 0.0)
	stage_label.position = sec_pos
	node.add_child(stage_label)

	# Collision: only the top sheet, as a concave triangle mesh with clockwise
	# front faces pointing out of the riding surface. Falling past an edge lets
	# you drop cleanly past the underside instead of catching on it.
	var static_body := StaticBody3D.new()
	static_body.name = "Collider"
	static_body.collision_layer = 1
	static_body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = false
	shape.set_faces(ramp["_collision_faces"])
	var col := CollisionShape3D.new()
	col.shape = shape
	static_body.add_child(col)
	node.add_child(static_body)

	_build_boost_band(world, ramp)


static func _build_across_ribbon(ramp: Dictionary, s_center: float, along_width: float, mat: Material) -> ArrayMesh:
	var width := float(ramp["width"])
	var s0 := s_center - along_width * 0.5
	var s1 := s_center + along_width * 0.5
	var u0 := -width * 0.5 + 12.0
	var u1 := width * 0.5 - 12.0
	var n0 := CourseData.normal_at(ramp, s0)
	var n1 := CourseData.normal_at(ramp, s1)
	var verts := PackedVector3Array([
		CourseData.point_local(ramp, u0, s0) + n0 * 2.1,
		CourseData.point_local(ramp, u1, s0) + n0 * 2.1,
		CourseData.point_local(ramp, u0, s1) + n1 * 2.1,
		CourseData.point_local(ramp, u1, s1) + n1 * 2.1,
	])
	var normals := PackedVector3Array([n0, n0, n1, n1])
	var indices := PackedInt32Array([0, 2, 1, 1, 2, 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, mat)
	return mesh


static func _build_boost_band(world: Node3D, ramp: Dictionary) -> void:
	var length := float(ramp["length"])
	var width := float(ramp["width"])
	var lip: Vector3 = ramp["lip_center"]

	# Bright bands across the kicker mark the launch-boost zone.
	for strip in [[length - 42.0, 18.0], [length - 88.0, 7.0]]:
		var band := MeshInstance3D.new()
		band.name = "BoostBand"
		band.mesh = _build_across_ribbon(ramp, float(strip[0]), float(strip[1]), _materials["boost"])
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(band)
		band.position = ramp["entry"]

	# Trigger volume just before the lip; it raises low launch speeds to the
	# ramp's minimum while keeping the kicker's launch direction.
	var normal := CourseData.normal_at(ramp, length)
	var fwd := CourseData.forward_at(ramp, length)
	var right := fwd.cross(normal).normalized()
	var pad_basis := Basis(right, normal, -fwd)
	var pad := Area3D.new()
	pad.name = "BoostPad%02d" % (int(ramp["index"]) + 1)
	pad.set_script(BoostPadScript)
	pad.min_speed = float(ramp["boost"])
	pad.boost_id = int(ramp["boost_id"])
	pad.launch_dir = CourseData.forward_at(ramp, length)
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(width - 30.0, 60.0), 280.0, 96.0)
	var col := CollisionShape3D.new()
	col.shape = shape
	pad.add_child(col)
	pad.transform = Transform3D(pad_basis, lip + normal * 70.0 - fwd * 18.0)
	world.add_child(pad)


static func _build_finish(world: Node3D, finish: Dictionary) -> void:
	var width := float(finish["width"])
	var length := float(finish["length"])
	var center: Vector3 = finish["center"]
	var thickness := 70.0

	var node := Node3D.new()
	node.name = "FinishBasin"
	node.position = center
	world.add_child(node)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color("#213a42")
	body_mat.roughness = 0.9
	_add_box(node, Vector3(width, thickness, length), Vector3(0.0, -thickness * 0.5 - 0.15, 0.0), body_mat, "Body")

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#789c92")
	floor_mat.albedo_texture = _grid_tex
	floor_mat.roughness = 0.88
	floor_mat.uv1_scale = Vector3(22.0, 40.0, 1.0)
	floor_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var top := PlaneMesh.new()
	top.size = Vector2(width, length)
	top.material = floor_mat
	var top_mi := MeshInstance3D.new()
	top_mi.name = "FloorFace"
	top_mi.mesh = top
	node.add_child(top_mi)

	var gate_z_local := float(finish["gate_z"]) - center.z
	_add_box(node, Vector3(width, 10.0, 52.0), Vector3(0.0, 3.0, gate_z_local), _materials["trim_finish"], "FinishBand", false)
	_add_box(node, Vector3(width, 16.0, 16.0), Vector3(0.0, 4.0, length * 0.5 - 8.0), _materials["trim_finish"], "NearBand", false)

	var gate_mat: StandardMaterial3D = _materials["gate"]
	_add_box(node, Vector3(38.0, 520.0, 38.0), Vector3(-900.0, 260.0, gate_z_local), gate_mat, "GateLeft", false)
	_add_box(node, Vector3(38.0, 520.0, 38.0), Vector3(900.0, 260.0, gate_z_local), gate_mat, "GateRight", false)
	_add_box(node, Vector3(1838.0, 44.0, 44.0), Vector3(0.0, 510.0, gate_z_local), gate_mat, "GateTop", false)

	var finish_label := Label3D.new()
	finish_label.name = "FinishLabel"
	finish_label.text = "FINISH"
	finish_label.font_size = 170
	finish_label.pixel_size = 1.15
	finish_label.modulate = COLOR_PAPER
	finish_label.outline_modulate = COLOR_INK
	finish_label.outline_size = 28
	finish_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	finish_label.position = Vector3(0.0, 625.0, gate_z_local)
	node.add_child(finish_label)

	var static_body := StaticBody3D.new()
	static_body.name = "Collider"
	static_body.collision_layer = 1
	static_body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, thickness, length)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, -thickness * 0.5, 0.0)
	static_body.add_child(col)
	node.add_child(static_body)


static func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, node_name: String, cast_shadow: bool = true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi
