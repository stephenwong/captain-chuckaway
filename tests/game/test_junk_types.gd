extends GutTest
## Checks every junk data file.


func test_every_kind_loads_centred_with_a_colour_and_a_fair_size() -> void:
	var types: Array[JunkType] = JunkType.load_all()
	var names: Array = types.map(func(type: JunkType) -> String: return type.name)
	assert_eq(names, ["Helmet", "Crate", "Rocket", "Sofa", "Toilet"])
	var colours: Dictionary = {}
	for type: JunkType in types:
		colours[type.colour] = true
		assert_gt(type.mass, 0.0, type.name)
		var box: AABB = _box_of(type.parts[0])
		for part: JunkPart in type.parts:
			box = box.merge(_box_of(part))
		assert_between(box.get_longest_axis_size(), 0.7, 1.3, type.name)
		assert_almost_eq(box.get_center(), Vector3.ZERO, Vector3.ONE * 0.06, type.name)
	assert_eq(colours.size(), types.size(), "every kind needs its own colour")


func test_round_junk_has_truly_round_shapes() -> void:
	var expected: Dictionary = {
		"Helmet": SphereShape3D, "Crate": BoxShape3D, "Rocket": CapsuleShape3D,
		"Sofa": BoxShape3D, "Toilet": CylinderShape3D
	}
	for type: JunkType in JunkType.load_all():
		assert_is(type.parts[0].shape(), expected[type.name], type.name)


func test_shapes_match_their_meshes_and_scale_up() -> void:
	for type: JunkType in JunkType.load_all():
		for part: JunkPart in type.parts:
			var mesh_size: Vector3 = part.mesh.get_aabb().size
			for scale_by: float in [1.0, 1.5]:
				var shape_size: Vector3 = part.shape(scale_by).get_debug_mesh().get_aabb().size
				assert_almost_eq(shape_size, mesh_size * scale_by, Vector3.ONE * 0.03, type.name)


func test_every_model_fits_its_shapes_and_draws_in_one_go() -> void:
	for type: JunkType in JunkType.load_all():
		var box: AABB = _box_of(type.parts[0])
		for part: JunkPart in type.parts:
			box = box.merge(_box_of(part))
		var looks: AABB = type.model.get_aabb()
		assert_almost_eq(looks.position, box.position, Vector3.ONE * 0.07, type.name)
		assert_almost_eq(looks.end, box.end, Vector3.ONE * 0.07, type.name)
		assert_eq(type.model.get_surface_count(), 1, type.name)
		var colours: PackedColorArray = type.model.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		assert_gt(colours.size(), 0, "%s needs its paint and shading" % type.name)


func _box_of(part: JunkPart) -> AABB:
	var box: AABB = part.mesh.get_aabb()
	return AABB(box.position + part.offset, box.size)
