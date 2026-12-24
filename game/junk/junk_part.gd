class_name JunkPart
extends Resource
## One convex piece of an object. The mesh is used for looks, collision and fill checks.

@export var mesh: PrimitiveMesh
@export var offset: Vector3

var _planes: Array[Plane] = []


func shape() -> Shape3D:
	if mesh is BoxMesh:
		var box := BoxShape3D.new()
		box.size = (mesh as BoxMesh).size
		return box
	return mesh.create_convex_shape()


## The part as plain planes, placed where the whole object is.
func solid(object_at: Transform3D) -> Fill.Solid:
	if _planes.is_empty():
		_planes = _find_planes()
	var at: Transform3D = object_at.translated_local(offset)
	var result := Fill.Solid.new()
	result.bounds = at * mesh.get_aabb()
	for plane: Plane in _planes:
		result.planes.append(at * plane)
	return result


func _find_planes() -> Array[Plane]:
	var corners: PackedVector3Array = mesh.get_faces()
	var middle := Vector3.ZERO
	for corner: Vector3 in corners:
		middle += corner / corners.size()
	var found: Array[Plane] = []
	for i: int in range(0, corners.size(), 3):
		var plane := Plane(corners[i], corners[i + 1], corners[i + 2])
		if plane.normal.is_zero_approx():
			continue
		if plane.is_point_over(middle):
			plane = -plane
		if not found.any(func(other: Plane) -> bool: return other.is_equal_approx(plane)):
			found.append(plane)
	return found
