extends GutTest
## Checks every junk data file against the PRD's rules and starting sizes.

const SIZES: Dictionary = {
	"Cargo crate": Vector3(1.2, 1.2, 1.2),
	"Rocket engine": Vector3(1.4, 1.5, 1.4),
	"Broken sofa": Vector3(2.0, 1.0, 1.0),
	"Space toilet": Vector3(1.0, 1.2, 1.0),
	"Fuel tank": Vector3(1.0, 1.8, 1.0),
	"Battery pack": Vector3(1.6, 0.5, 1.2),
	"Hull girder": Vector3(2.6, 0.6, 0.6),
	"Computer terminal": Vector3(1.2, 1.2, 1.0),
}


func test_all_eight_types_load_with_the_right_size_and_are_centred() -> void:
	var types: Array[JunkType] = JunkType.load_all()
	assert_eq(types.size(), 8)
	for type: JunkType in types:
		assert_has(SIZES, type.name)
		var points: PackedVector3Array = type.points()
		var box := AABB(points[0], Vector3.ZERO)
		for point: Vector3 in points:
			box = box.expand(point)
		assert_almost_eq(box.size, SIZES[type.name], Vector3.ONE * 0.03, type.name)
		assert_almost_eq(box.get_center(), Vector3.ZERO, Vector3.ONE * 0.01, type.name)
		assert_between(type.parts.size(), 1, 3)
		assert_gt(type.mass, 0.0)
		assert_gt(type.value, 0)


func test_half_size_follows_the_turn() -> void:
	for type: JunkType in JunkType.load_all():
		if type.name == "Hull girder":
			var half: Vector3 = type.half_size(Placement.spin(Basis.IDENTITY))
			assert_almost_eq(half, Vector3(0.3, 0.3, 1.3), Vector3.ONE * 0.001)
