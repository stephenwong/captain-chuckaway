class_name HullMesh
extends RefCounted
## Builds chunky rounded metal parts out of many soft-edged boxes, all drawn in one go.

const _ROUND_STEPS: int = 2

var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colours := PackedColorArray()
var _order := PackedInt32Array()


## Adds a box with rounded edges. Light is 0 for painted metal and 1 for a glowing lamp.
func add_box(size: Vector3, at: Vector3, radius: float, colour: Color, light: float = 0.0) -> void:
	var half: Vector3 = size / 2.0
	var bevel: float = minf(radius, half[half.min_axis_index()] * 0.98)
	var paint := Color(colour, light)
	for axis: int in 3:
		for side: float in [-1.0, 1.0]:
			_add_face(half, at, bevel, paint, axis, side)


## Adds four boxes that make a square frame lying flat. Inner is half the width of its hole.
func add_frame(inner: float, width: float, tall: float, height: float, colour: Color, light: float = 0.0) -> void:
	var middle: float = inner + width / 2.0
	var radius: float = minf(width, tall) * 0.45
	for side: float in [-1.0, 1.0]:
		add_box(Vector3(inner * 2.0 + width * 2.0, tall, width), Vector3(0, height, side * middle), radius, colour, light)
		add_box(Vector3(width, tall, inner * 2.0 + width), Vector3(side * middle, height, 0), radius, colour, light)


func commit() -> ArrayMesh:
	var parts: Array = []
	parts.resize(Mesh.ARRAY_MAX)
	parts[Mesh.ARRAY_VERTEX] = _points
	parts[Mesh.ARRAY_NORMAL] = _normals
	parts[Mesh.ARRAY_COLOR] = _colours
	parts[Mesh.ARRAY_INDEX] = _order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, parts)
	return mesh


func _add_face(half: Vector3, at: Vector3, bevel: float, paint: Color, axis: int, side: float) -> void:
	var across: int = (axis + 1) % 3
	var up: int = (axis + 2) % 3
	var columns: PackedFloat32Array = _steps(half[across], bevel)
	var rows: PackedFloat32Array = _steps(half[up], bevel)
	var inner: Vector3 = half - Vector3.ONE * bevel
	var first: int = _points.size()
	for row: float in rows:
		for column: float in columns:
			var point := Vector3.ZERO
			point[axis] = half[axis] * side
			point[across] = column
			point[up] = row
			# Pushing the box's skin out from a smaller box inside it rounds the edges.
			var centre: Vector3 = point.clamp(-inner, inner)
			var normal: Vector3 = (point - centre).normalized()
			_points.append(at + centre + normal * bevel)
			_normals.append(normal)
			_colours.append(paint)
	_join(first, rows.size(), columns.size(), side > 0.0)


func _join(first: int, rows: int, columns: int, is_front: bool) -> void:
	for row: int in rows - 1:
		for column: int in columns - 1:
			var a: int = first + row * columns + column
			var b: int = a + 1
			var c: int = a + columns
			var d: int = c + 1
			if is_front:
				_order.append_array([a, c, b, b, c, d])
			else:
				_order.append_array([a, b, c, b, d, c])


static func _steps(half: float, bevel: float) -> PackedFloat32Array:
	var steps := PackedFloat32Array()
	for i: int in _ROUND_STEPS + 1:
		steps.append(-half + bevel * i / _ROUND_STEPS)
	for i: int in _ROUND_STEPS + 1:
		steps.append(half - bevel + bevel * i / _ROUND_STEPS)
	return steps
