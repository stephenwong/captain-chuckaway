class_name PanelBlock
extends RefCounted
## Makes a box with soft, rounded edges, which catch the light better than sharp ones.

const _BEND: int = 4


static func make(size: Vector3, radius: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for axis: int in 3:
		for side: float in [-1.0, 1.0]:
			_add_face(surface, size / 2.0, radius, axis, side)
	return surface.commit()


## Each face is a grid that is only fine near its edges, where it bends.
static func _add_face(surface: SurfaceTool, half: Vector3, radius: float, axis: int, side: float) -> void:
	var across: int = (axis + 1) % 3
	var up: int = (axis + 2) % 3
	var xs: PackedFloat32Array = _marks(half[across], radius)
	var ys: PackedFloat32Array = _marks(half[up], radius)
	for i: int in xs.size() - 1:
		for j: int in ys.size() - 1:
			var corners: Array[Vector2] = [
				Vector2(xs[i], ys[j]), Vector2(xs[i + 1], ys[j]), Vector2(xs[i + 1], ys[j + 1]), Vector2(xs[i], ys[j + 1])
			]
			for corner: int in ([0, 2, 1, 0, 3, 2] if side > 0.0 else [0, 1, 2, 0, 2, 3]):
				var at := Vector3.ZERO
				at[axis] = half[axis] * side
				at[across] = corners[corner].x
				at[up] = corners[corner].y
				var inner: Vector3 = at.clamp(-half + Vector3.ONE * radius, half - Vector3.ONE * radius)
				var way: Vector3 = (at - inner).normalized()
				surface.set_normal(way)
				surface.add_vertex(inner + way * radius)


static func _marks(half: float, radius: float) -> PackedFloat32Array:
	var marks := PackedFloat32Array()
	for step: int in _BEND + 1:
		marks.append(-half + radius * (1.0 - tan(PI / 4.0 * (1.0 - float(step) / _BEND))))
	for step: int in _BEND + 1:
		marks.append(half - radius * (1.0 - tan(PI / 4.0 * step / _BEND)))
	return marks
