class_name ToyMesh
extends RefCounted
## Builds one smooth, rounded toy model out of simple shapes, so it is drawn in a single go.

## Added to everything after it. A is how much the paint glows, from 0 to 1.
var paint := Color.WHITE
## Where the next shapes go.
var place := Transform3D.IDENTITY
## Extra numbers for the shader, the same for a whole shape.
var tag := Vector2.ZERO

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colours := PackedColorArray()
var _tags := PackedVector2Array()
var _corners := PackedInt32Array()


## Moves the place for the next shapes. Turns are in degrees.
func at(where: Vector3, turn := Vector3.ZERO, stretch := Vector3.ONE) -> ToyMesh:
	place = Transform3D(Basis.from_euler(turn * PI / 180.0).scaled_local(stretch), where)
	return self


func painted(colour: Color, glow: float = 0.0) -> ToyMesh:
	paint = colour.srgb_to_linear()
	paint.a = glow
	return self


func tagged(new_tag: Vector2) -> ToyMesh:
	tag = new_tag
	return self


## Spins an outline around the up axis. Each point is a distance from the middle and a height,
## going from the bottom to the top. Smoothing rounds the corners off, once or more.
func turned(outline: PackedVector2Array, smoothing: int = 2, sides: int = 32) -> ToyMesh:
	var line: PackedVector2Array = outline
	for i: int in smoothing:
		line = _rounded(line)
	return _grid(sides, line.size() - 1, func(u: float, v: float) -> Vector3:
		var point: Vector2 = line[roundi(v * (line.size() - 1))]
		return Vector3(cos(u * TAU) * point.x, point.y, sin(u * TAU) * point.x))


func ball(radius: float, sides: int = 24) -> ToyMesh:
	return _grid(sides, sides / 2, func(u: float, v: float) -> Vector3:
		var up: float = (v - 0.5) * PI
		return Vector3(cos(u * TAU) * cos(up), sin(up), sin(u * TAU) * cos(up)) * radius)


## A ring lying flat.
func ring(radius: float, thick: float, sides: int = 48, around: int = 12) -> ToyMesh:
	return _grid(sides, around, func(u: float, v: float) -> Vector3:
		var out: float = radius + cos(v * TAU) * thick
		return Vector3(cos(u * TAU) * out, sin(v * TAU) * thick, sin(u * TAU) * out))


## A box with round edges.
func box(size: Vector3, edge: float) -> ToyMesh:
	var inner: Vector3 = size / 2.0 - Vector3.ONE * edge
	var first: int = _points.size()
	for face: int in 6:
		var up := Vector3.ZERO
		up[face % 3] = 1.0 if face < 3 else -1.0
		var side := Vector3(up.y, up.z, up.x)
		var other: Vector3 = side.cross(up)
		_grid(8, 8, func(u: float, v: float) -> Vector3:
			# Most of the points go to the corners, where the curve is.
			var spot: Vector3 = up + side * _to_edge(u) + other * _to_edge(v)
			var hard: Vector3 = spot * size / 2.0
			var core: Vector3 = hard.clamp(-inner, inner)
			return core + (hard - core).normalized() * edge)
	# The faces meet in the middle of the round edges, so work the normals out from the shape itself.
	var back: Transform3D = place.affine_inverse()
	for i: int in range(first, _points.size()):
		var spot: Vector3 = back * _points[i]
		_normals[i] = ((spot - spot.clamp(-inner, inner)) * back.basis).normalized()
	return self


func finish() -> ArrayMesh:
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = _points
	parts[Mesh.ARRAY_NORMAL] = _normals
	parts[Mesh.ARRAY_COLOR] = _colours
	parts[Mesh.ARRAY_TEX_UV] = _tags
	parts[Mesh.ARRAY_INDEX] = _corners
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return mesh


## Loose squares for a shader to place, each with its own four dice rolls in its colour.
## With more than one step, each is a strip with UV.x running along it and UV.y from -1 to 1.
static func confetti(amount: int, steps: int = 1, last_roll := Vector2(0.0, 1.0)) -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	var toy := ToyMesh.new()
	for i: int in amount:
		var rolls := Color(dice.randf(), (i + 0.5) / amount, dice.randf(), dice.randf_range(last_roll.x, last_roll.y))
		var first: int = toy._points.size()
		for step: int in steps + 1:
			for edge: int in 2:
				toy._points.append(Vector3.ZERO)
				toy._normals.append(Vector3.BACK)
				toy._colours.append(rolls)
				var across: float = edge if steps == 1 else edge * 2.0 - 1.0
				toy._tags.append(Vector2(float(step) / steps, across))
			if step < steps:
				var here: int = first + step * 2
				toy._corners.append_array([here, here + 1, here + 2, here + 2, here + 1, here + 3])
	var mesh: ArrayMesh = toy.finish()
	# The shader moves the squares, so the real size has to be told.
	mesh.custom_aabb = AABB(Vector3.ONE * -3.0, Vector3.ONE * 6.0)
	return mesh


## Joins a sheet of points into triangles. The shape says where each point goes, from 0 to 1 both ways.
func _grid(across: int, along: int, shape: Callable) -> ToyMesh:
	var first: int = _points.size()
	var row: int = across + 1
	var spots := PackedVector3Array()
	for v: int in along + 1:
		for u: int in row:
			spots.append(place * (shape.call(float(u) / across, float(v) / along) as Vector3))
	var facing := PackedVector3Array()
	facing.resize(spots.size())
	var order: Array[int] = [0, row, 1, 1, row, row + 1]
	for v: int in along:
		for u: int in across:
			for half: int in 2:
				var a: int = v * row + u + order[half * 3]
				var b: int = v * row + u + order[half * 3 + 1]
				var c: int = v * row + u + order[half * 3 + 2]
				var flat: Vector3 = (spots[b] - spots[a]).cross(spots[c] - spots[a])
				facing[a] += flat
				facing[b] += flat
				facing[c] += flat
				_corners.append_array([first + a, first + c, first + b])
	_join_seams(spots, facing, row, along)
	for i: int in spots.size():
		_points.append(spots[i])
		_normals.append(facing[i].normalized())
		_colours.append(paint)
		_tags.append(tag)
	return self


## Points that share a spot, at a seam or a pole, get the same normal, so no crease shows.
func _join_seams(spots: PackedVector3Array, facing: PackedVector3Array, row: int, along: int) -> void:
	for v: int in along + 1:
		var left: int = v * row
		var right: int = left + row - 1
		if spots[left].is_equal_approx(spots[right]):
			var both: Vector3 = facing[left] + facing[right]
			facing[left] = both
			facing[right] = both
	for v: int in [0, along]:
		var start: int = v * row
		if spots[start].is_equal_approx(spots[start + row / 2]):
			var total := Vector3.ZERO
			for u: int in row:
				total += facing[start + u]
			for u: int in row:
				facing[start + u] = total
	var last: int = along * row
	if spots[0].is_equal_approx(spots[last]) and spots[row / 3].is_equal_approx(spots[last + row / 3]):
		for u: int in row:
			var both: Vector3 = facing[u] + facing[last + u]
			facing[u] = both
			facing[last + u] = both


func _to_edge(way: float) -> float:
	var from_middle: float = way * 2.0 - 1.0
	return signf(from_middle) * (1.0 - pow(1.0 - absf(from_middle), 1.7))


## Cuts every corner in two, keeping both ends.
func _rounded(line: PackedVector2Array) -> PackedVector2Array:
	var smooth := PackedVector2Array([line[0]])
	for i: int in line.size() - 1:
		smooth.append(line[i].lerp(line[i + 1], 0.25))
		smooth.append(line[i].lerp(line[i + 1], 0.75))
	smooth.append(line[-1])
	return smooth
