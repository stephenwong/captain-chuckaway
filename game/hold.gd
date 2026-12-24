class_name Hold
extends Node3D
## The box that holds the pile: walls, a floor sloping to the hatch, and the grate over it.

const HALF_WIDTH: float = 2.0
const RIM: float = 6.0
const HATCH_HALF: float = 0.85
## How far the floor slopes down to the hatch, in metres.
const _SLOPE: float = 0.7
const _EDGE_COLOUR := Color("6b7f99")


func _ready() -> void:
	# The floor is four slabs around a square hole.
	var width: float = HALF_WIDTH - HATCH_HALF
	var middle: float = HATCH_HALF + width / 2.0
	for side: float in [-1.0, 1.0]:
		_add_slab(Vector3(width, 0.4, HALF_WIDTH * 2.0), Vector3(side * middle, -0.2, 0))
		_add_slab(Vector3(HATCH_HALF * 2.0, 0.4, width), Vector3(0, -0.2, side * middle))
		_add_box(Layers.HOLD, Vector3(1, 24, 6), Vector3(side * (HALF_WIDTH + 0.5), 12, 0))
		_add_box(Layers.HOLD, Vector3(6, 24, 1), Vector3(0, 12, side * (HALF_WIDTH + 0.5)))
	for side: int in 4:
		_add_ramp(Basis(Vector3.UP, side * PI / 2.0))
	_add_hatch()
	_add_edges()


## Junk rests on the grate. Cores pass through it.
func _add_hatch() -> void:
	var width: float = HATCH_HALF * 2.0
	_add_box(Layers.GRATE, Vector3(width, 0.4, width), Vector3(0, -0.2, 0))
	_add_glow(Vector3(width, 0.02, width), Vector3(0, -0.01, 0), Color(0.2, 1.0, 0.9, 0.35))
	# A faint copy shows through the junk and floor, so you can see where to aim.
	_add_glow(Vector3(width, 0.02, width), Vector3.ZERO, Color(0.2, 1.0, 0.9, 0.3), true)


func _add_edges() -> void:
	for side: float in [-HALF_WIDTH, HALF_WIDTH]:
		for other: float in [-HALF_WIDTH, HALF_WIDTH]:
			_add_glow(Vector3(0.05, RIM, 0.05), Vector3(side, RIM / 2.0, other), _EDGE_COLOUR)
		for height: float in [0.0, RIM]:
			_add_glow(Vector3(HALF_WIDTH * 2.0, 0.05, 0.05), Vector3(0, height, side), _EDGE_COLOUR)
			_add_glow(Vector3(0.05, 0.05, HALF_WIDTH * 2.0), Vector3(side, height, 0), _EDGE_COLOUR)


## A wedge along one wall, high at the wall and level with the floor at the hatch.
func _add_ramp(turn: Basis) -> void:
	var points := PackedVector3Array()
	for corner: Vector3 in [
		Vector3(-HATCH_HALF, 0, HATCH_HALF), Vector3(HATCH_HALF, 0, HATCH_HALF),
		Vector3(HALF_WIDTH, 0, HALF_WIDTH), Vector3(-HALF_WIDTH, 0, HALF_WIDTH),
		Vector3(HALF_WIDTH, _SLOPE, HALF_WIDTH), Vector3(-HALF_WIDTH, _SLOPE, HALF_WIDTH)
	]:
		points.append(turn * corner)
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = points
	_add_body(Layers.HOLD, wedge, Vector3.ZERO)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in [0, 5, 4, 0, 4, 1]:
		surface.add_vertex(points[index])
	surface.generate_normals()
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("46525f")
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_model(surface.commit(), paint, Vector3.ZERO)


func _add_slab(size: Vector3, at: Vector3) -> void:
	_add_box(Layers.HOLD, size, at)
	var mesh := BoxMesh.new()
	mesh.size = size
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("39424f")
	_add_model(mesh, paint, at)


func _add_glow(size: Vector3, at: Vector3, colour: Color, through: bool = false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_add_model(mesh, Effects.glow(colour, through), at)


func _add_box(layer: int, size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	_add_body(layer, box, at)


func _add_body(layer: int, shape: Shape3D, at: Vector3) -> void:
	var collider := CollisionShape3D.new()
	collider.shape = shape
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = at
	body.add_child(collider)
	add_child(body)


func _add_model(mesh: Mesh, paint: Material, at: Vector3) -> void:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.material_override = paint
	model.position = at
	add_child(model)
