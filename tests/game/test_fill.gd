extends GutTest
## How full each layer is, worked out from plain shapes.


func test_empty_hold_is_empty() -> void:
	assert_eq(Fill.measure([]), [0.0, 0.0, 0.0, 0.0, 0.0, 0.0] as Array[float])


func test_box_fills_the_layers_it_covers() -> void:
	# 4 x 1.5 x 2 against the floor: half of layer 0 and a quarter of layer 1.
	var fills: Array[float] = Fill.measure([_box(Vector3(4, 1.5, 2), Vector3(0, 0.75, 1))])
	assert_almost_eq(fills[0], 0.5, 0.001)
	assert_almost_eq(fills[1], 0.25, 0.001)
	assert_eq(fills[2], 0.0)


func test_overlapping_shapes_are_counted_once() -> void:
	var box: Fill.Solid = _box(Vector3(4, 1, 2), Vector3(0, 0.5, 1))
	assert_almost_eq(Fill.measure([box, box])[0], 0.5, 0.001)


func test_parts_outside_the_hold_are_ignored() -> void:
	var fills: Array[float] = Fill.measure([_box(Vector3(20, 20, 20), Vector3.ZERO)])
	for fill: float in fills:
		assert_eq(fill, 1.0)


func test_every_junk_type_matches_its_true_volume() -> void:
	var volumes: Dictionary = {
		"Cargo crate": 1.728, "Rocket engine": 1.32, "Broken sofa": 1.4, "Space toilet": 0.9025,
		"Fuel tank": 1.38, "Battery pack": 0.96, "Hull girder": 0.936, "Computer terminal": 0.72,
	}
	for type: JunkType in JunkType.load_all():
		var at := Transform3D(Basis.from_euler(Vector3(0.4, 0.7, 0.2)), Vector3(0, 3, 0))
		var total: float = 0.0
		for fill: float in Fill.measure(type.solids(at), 48, 12):
			total += fill * 16.0
		assert_almost_eq(total, volumes[type.name], volumes[type.name] * 0.04, type.name)


func _box(size: Vector3, at: Vector3) -> Fill.Solid:
	var mesh := BoxMesh.new()
	mesh.size = size
	var part := JunkPart.new()
	part.mesh = mesh
	return part.solid(Transform3D(Basis.IDENTITY, at))
