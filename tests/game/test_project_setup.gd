extends GutTest
## Guards the engine and physics settings chosen in ADR 002 and ADR 003.


func test_engine_is_godot_4_8() -> void:
	var version: Dictionary = Engine.get_version_info()
	assert_eq("%d.%d" % [version.major, version.minor], "4.8")


func test_physics_settings() -> void:
	assert_eq(ProjectSettings.get_setting("physics/3d/physics_engine"), "Jolt Physics")
	assert_eq(ProjectSettings.get_setting("physics/common/physics_ticks_per_second"), 60)
	assert_true(ProjectSettings.get_setting("physics/common/physics_interpolation"))


func test_mobile_renderer_is_selected() -> void:
	assert_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "mobile")


func test_dropped_box_settles_on_the_floor() -> void:
	_add_box(StaticBody3D.new(), Vector3(4, 1, 4), Vector3.ZERO)
	var box := RigidBody3D.new()
	_add_box(box, Vector3.ONE, Vector3(0, 3, 0))
	await wait_physics_frames(180)
	assert_almost_eq(box.position.y, 1.0, 0.05)


func _add_box(body: PhysicsBody3D, size: Vector3, at: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)
	body.position = at
	add_child_autofree(body)


func test_android_back_gesture_does_not_quit() -> void:
	# View swipes start near the screen edge, where Android's back gesture lives.
	assert_false(ProjectSettings.get_setting("application/config/quit_on_go_back"))


func test_collision_layers_are_named() -> void:
	var names: Array = range(1, 5).map(func(layer: int) -> String:
		return ProjectSettings.get_setting("layer_names/3d_physics/layer_%d" % layer))
	assert_eq(names, ["hold", "junk", "grate", "core"])
