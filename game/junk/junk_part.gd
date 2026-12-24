class_name JunkPart
extends Resource
## One convex piece of an object. The mesh is used for looks and for collision.

@export var mesh: Mesh
@export var offset: Vector3


## True round shapes, so that pieces roll. Scale it up a little to find what is touching.
func shape(scale_by: float = 1.0) -> Shape3D:
	if mesh is BoxMesh:
		var box := BoxShape3D.new()
		box.size = (mesh as BoxMesh).size * scale_by
		return box
	if mesh is SphereMesh:
		var ball := SphereShape3D.new()
		ball.radius = (mesh as SphereMesh).radius * scale_by
		return ball
	if mesh is CapsuleMesh:
		var pill := CapsuleShape3D.new()
		pill.radius = (mesh as CapsuleMesh).radius * scale_by
		pill.height = (mesh as CapsuleMesh).height * scale_by
		return pill
	var tube := mesh as CylinderMesh
	assert(tube != null and tube.top_radius == tube.bottom_radius, "This mesh needs a collision shape")
	var cylinder := CylinderShape3D.new()
	cylinder.radius = tube.top_radius * scale_by
	cylinder.height = tube.height * scale_by
	return cylinder
