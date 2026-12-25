class_name FxShapes
extends RefCounted
## The little shapes that blasts are made of. Each is built once and shared by every blast.

## How many of each shape there are. The phone draws them all, so the rounder shapes get fewer.
const _MOST: Dictionary[StringName, int] = {
	&"chip": 96, &"plank": 72, &"shard": 96, &"drop": 96, &"feather": 72, &"spring": 16, &"star": 110,
	&"paper": 260, &"ball": 60, &"streak": 128,
}

static var _swarms: Dictionary[StringName, MultiMesh] = {}


## A crowd of one shape: chip, plank, shard, drop, feather, spring, star, paper, ball or streak.
static func swarm(shape: StringName) -> MultiMesh:
	if not _swarms.has(shape):
		_swarms[shape] = _crowd(_build(shape), _MOST[shape], hash(shape))
	return _swarms[shape]


static func _crowd(mesh: Mesh, amount: int, dice_seed: int) -> MultiMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = dice_seed
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.use_custom_data = true
	crowd.mesh = mesh
	crowd.instance_count = amount
	for index: int in amount:
		crowd.set_instance_transform(index, Transform3D.IDENTITY)
		crowd.set_instance_custom_data(index, Color(dice.randf(), dice.randf(), dice.randf(), dice.randf()))
	return crowd


static func _build(shape: StringName) -> Mesh:
	match shape:
		&"chip":
			return _rounded(Vector3(0.17, 0.17, 0.17), 0.05)
		&"plank":
			return _rounded(Vector3(0.13, 0.5, 0.06), 0.022)
		&"shard":
			return _shard()
		&"drop", &"ball":
			return _ball(0.09 if shape == &"drop" else 0.5)
		&"feather":
			return _feather()
		&"spring":
			return _spring()
		&"star":
			return _star()
		&"paper":
			return _paper()
	return _streak()


## A box with soft edges, like a plastic brick.
static func _rounded(size: Vector3, edge: float) -> Mesh:
	var box := BoxMesh.new()
	box.size = size
	box.subdivide_width = 2
	box.subdivide_height = 2
	box.subdivide_depth = 2
	var arrays: Array = box.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var inside: Vector3 = size / 2.0 - Vector3.ONE * edge
	for index: int in points.size():
		var inner: Vector3 = points[index].clamp(-inside, inside)
		if points[index] != inner:
			normals[index] = (points[index] - inner).normalized()
			points[index] = inner + normals[index] * edge
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	return _mesh_of(arrays)


static func _ball(radius: float) -> Mesh:
	var ball := SphereMesh.new()
	ball.radius = radius
	ball.height = radius * 2.0
	ball.radial_segments = 14
	ball.rings = 7
	return ball


static func _shard() -> Mesh:
	var shard := PrismMesh.new()
	shard.size = Vector3(0.2, 0.32, 0.045)
	shard.left_to_right = 0.22
	return shard


## A curved leaf with a pointed end.
static func _feather() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(0)
	var last_left := Vector3.ZERO
	var last_right := Vector3.ZERO
	for step: int in 8:
		var along: float = step / 7.0
		var width: float = 0.085 * sin(PI * pow(along, 0.7)) + 0.006
		var middle := Vector3(0, (along - 0.5) * 0.5, 0.16 * along * along)
		var left: Vector3 = middle + Vector3(-width, 0, 0)
		var right: Vector3 = middle + Vector3(width, 0, 0)
		if step > 0:
			for corner: Vector3 in [last_left, left, right, last_left, right, last_right]:
				surface.add_vertex(corner)
		last_left = left
		last_right = right
	surface.generate_normals()
	return surface.commit()


## A bouncy coil.
static func _spring() -> Mesh:
	const STEPS: int = 34
	const SIDES: int = 5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array] = []
	for step: int in STEPS:
		var angle: float = step / float(STEPS - 1) * TAU * 3.5
		var out := Vector3(cos(angle), 0, sin(angle))
		var ring := PackedVector3Array()
		for side: int in SIDES:
			var around: float = side / float(SIDES) * TAU
			ring.append(out * (0.11 + 0.022 * cos(around)) + Vector3.UP * (0.022 * sin(around) + (step / float(STEPS) - 0.5) * 0.36))
		rings.append(ring)
	for step: int in STEPS - 1:
		for side: int in SIDES:
			var next: int = (side + 1) % SIDES
			for corner: Vector3 in [rings[step][side], rings[step + 1][side], rings[step][next],
					rings[step][next], rings[step + 1][side], rings[step + 1][next]]:
				surface.add_vertex(corner)
	surface.generate_normals()
	return surface.commit()


## A chunky five-pointed star.
static func _star() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for point: int in 10:
		var a: Vector3 = _star_corner(point)
		var b: Vector3 = _star_corner(point + 1)
		for face: float in [1.0, -1.0]:
			for corner: Vector3 in [Vector3(0, 0, 0.07 * face), a, b]:
				surface.add_vertex(corner)
	surface.generate_normals()
	return surface.commit()


static func _star_corner(point: int) -> Vector3:
	var far: float = 0.17 if point % 2 == 0 else 0.08
	var angle: float = point / 10.0 * TAU
	return Vector3(sin(angle) * far, cos(angle) * far, 0)


## A slip of party paper with a bend in it.
static func _paper() -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for half: float in [-1.0, 1.0]:
		var near := Vector3(0.075, 0, 0.0)
		var far := Vector3(0.075, half * 0.13, 0.05)
		for corner: Vector3 in [near, far, far * Vector3(-1, 1, 1), near, far * Vector3(-1, 1, 1), near * Vector3(-1, 1, 1)]:
			surface.add_vertex(corner)
	surface.generate_normals()
	return surface.commit()


## A flat card. The spark shader stretches it along its path.
static func _streak() -> Mesh:
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	return card


static func _mesh_of(arrays: Array) -> Mesh:
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
