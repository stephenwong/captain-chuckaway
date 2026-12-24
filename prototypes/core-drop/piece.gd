class_name Piece
extends RigidBody3D
## One lump of junk. Each kind has its own colour and shape, so matches are easy to see.

const JUNK_LAYER: int = 2
const COLOURS: Array[Color] = [
	Color("ffb52e"), Color("35c46a"), Color("3d9bff"), Color("ff5470"), Color("b07cff")
]

var kind: int
var is_ready: bool = false
var look := StandardMaterial3D.new()
var model := MeshInstance3D.new()


static func create(new_kind: int) -> Piece:
	var piece := Piece.new()
	piece.kind = new_kind
	piece.mass = 1.0
	piece.collision_layer = JUNK_LAYER
	piece.collision_mask = 1 | JUNK_LAYER | 4 | 8
	piece.angular_damp = 0.6
	var slick := PhysicsMaterial.new()
	slick.friction = 0.35
	slick.bounce = 0.05
	piece.physics_material_override = slick
	var collider := CollisionShape3D.new()
	collider.shape = piece.make_shape(1.0)
	piece.add_child(collider)
	piece.model.mesh = _make_mesh(new_kind)
	piece.look.roughness = 0.5
	piece.model.material_override = piece.look
	piece.add_child(piece.model)
	piece.show_ready(false)
	return piece


## The same shape a little larger is used to find which pieces are touching.
func make_shape(scale_by: float) -> Shape3D:
	match kind:
		0:
			var box := BoxShape3D.new()
			box.size = Vector3.ONE * 0.8 * scale_by
			return box
		1:
			var drum := CylinderShape3D.new()
			drum.radius = 0.45 * scale_by
			drum.height = 0.85 * scale_by
			return drum
		2:
			var ball := SphereShape3D.new()
			ball.radius = 0.5 * scale_by
			return ball
		3:
			var pill := CapsuleShape3D.new()
			pill.radius = 0.36 * scale_by
			pill.height = 1.2 * scale_by
			return pill
	var gem := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for point: Vector3 in _gem_corners():
		points.append(point * scale_by)
	gem.points = points
	return gem


## Pieces in a group you can tap are bright. The rest are dull.
func show_ready(now_ready: bool, is_pressed: bool = false) -> void:
	is_ready = now_ready
	_paint(now_ready, is_pressed)


func _paint(is_bright: bool, is_pressed: bool) -> void:
	var colour: Color = COLOURS[kind]
	look.albedo_color = colour if is_bright else colour.darkened(0.62)
	look.emission_enabled = is_bright
	look.emission = Color.WHITE if is_pressed else colour
	look.emission_energy_multiplier = 0.6 if is_pressed else 0.25


## Lights up and shakes, to answer a tap that cannot do anything.
func wobble() -> void:
	_paint(true, true)
	var shiver: Tween = create_tween()
	for lean: float in [0.25, -0.25, 0.15, 0.0]:
		shiver.tween_property(model, "rotation:z", lean, 0.08)
	shiver.tween_interval(0.5)
	# It may have joined a group in the meantime, so go back to however it should look now.
	shiver.tween_callback(func() -> void: _paint(is_ready, false))


static func _gem_corners() -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(0.6, 0, 0), Vector3(-0.6, 0, 0), Vector3(0, 0.6, 0),
		Vector3(0, -0.6, 0), Vector3(0, 0, 0.6), Vector3(0, 0, -0.6)
	])


static func _make_mesh(for_kind: int) -> Mesh:
	match for_kind:
		0:
			var box := BoxMesh.new()
			box.size = Vector3.ONE * 0.8
			return box
		1:
			var drum := CylinderMesh.new()
			drum.top_radius = 0.45
			drum.bottom_radius = 0.45
			drum.height = 0.85
			drum.radial_segments = 20
			return drum
		2:
			var ball := SphereMesh.new()
			ball.radius = 0.5
			ball.height = 1.0
			ball.radial_segments = 20
			ball.rings = 10
			return ball
		3:
			var pill := CapsuleMesh.new()
			pill.radius = 0.36
			pill.height = 1.2
			pill.radial_segments = 16
			pill.rings = 4
			return pill
	var c: PackedVector3Array = _gem_corners()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for x: int in [0, 1]:
		for y: int in [2, 3]:
			for z: int in [4, 5]:
				var face: Array[Vector3] = [c[x], c[y], c[z]]
				# Godot draws the side where corners run clockwise.
				if (face[1] - face[0]).cross(face[2] - face[0]).dot(face[0] + face[1] + face[2]) > 0.0:
					face.reverse()
				for corner: Vector3 in face:
					tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()
