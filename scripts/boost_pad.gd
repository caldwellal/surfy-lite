extends Area3D
## Launch boost band placed at a kicker lip. It raises a slow launch up to
## min_speed while preserving direction; faster launches pass through unchanged.

var min_speed := 1500.0
var boost_id := 0
var launch_dir := Vector3(0.0, 0.25, -1.0)


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body.has_method("apply_launch_boost"):
		body.apply_launch_boost(min_speed, boost_id, launch_dir)
