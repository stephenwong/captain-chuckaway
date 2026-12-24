class_name Hold
extends Node3D
## The open-topped box. Its collision walls carry on, unseen, above the highest drop.

const HALF_WIDTH: float = Fill.HALF_WIDTH
const HEIGHT: float = TurnRules.RIM_HEIGHT
const DROP_CLEARANCE: float = 0.4
const _UNSEEN_HEIGHT: float = 12.0
const _THICKNESS: float = 1.0
const _VISIBLE_THICKNESS: float = 0.1
const _WARNING_COLOUR := Color("ff4d4d")

var walls: Array[Node3D] = []

var _rim := Node3D.new()
var _rim_material := StandardMaterial3D.new()


func _ready() -> void:
	var width: float = HALF_WIDTH * 2.0
	_add_collider(Vector3(width + 2.0, _THICKNESS, width + 2.0), Vector3(0, -_THICKNESS / 2.0, 0))
	_add_panel(self, Vector3(width, 0.1, width), Vector3(0, -0.05, 0), Color("39424f"))
	for side: int in 4:
		var turn: Basis = Placement.view_basis(side)
		var size := Vector3(width + 2.0, _UNSEEN_HEIGHT, _THICKNESS)
		_add_collider(
			size, turn * Vector3(0, _UNSEEN_HEIGHT / 2.0, HALF_WIDTH + _THICKNESS / 2.0), turn
		)
		_add_wall(turn, width)
	_add_rim(width)


## Hides each wall the camera is on the outer side of.
func update_walls(camera_position: Vector3) -> void:
	for wall: Node3D in walls:
		wall.visible = camera_position.dot(wall.basis.z) < HALF_WIDTH


func show_warning(is_on: bool) -> void:
	_rim.visible = is_on


func is_warning() -> bool:
	return _rim.visible


func _process(_delta: float) -> void:
	if _rim.visible:
		_rim_material.albedo_color.a = 0.6 + 0.4 * sin(Time.get_ticks_msec() / 160.0)


## A red band around the top, seen from every side, that pulses when the pile is high.
func _add_rim(width: float) -> void:
	_rim_material.albedo_color = _WARNING_COLOUR
	_rim_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rim_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side: int in 4:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width + 0.2, 0.14, 0.14)
		mesh.material = _rim_material
		var edge := MeshInstance3D.new()
		edge.mesh = mesh
		edge.basis = Placement.view_basis(side)
		edge.position = edge.basis * Vector3(0, HEIGHT, HALF_WIDTH + 0.05)
		_rim.add_child(edge)
	_rim.hide()
	add_child(_rim)


func _add_wall(turn: Basis, width: float) -> void:
	var wall := Node3D.new()
	wall.basis = turn
	add_child(wall)
	walls.append(wall)
	var at := Vector3(0, HEIGHT / 2.0, HALF_WIDTH + _VISIBLE_THICKNESS / 2.0)
	_add_panel(wall, Vector3(width, HEIGHT, _VISIBLE_THICKNESS), at, Color("56616f"))
	for layer: int in range(1, Fill.LAYERS + 1):
		var line := Vector3(0, layer * Fill.LAYER_HEIGHT, HALF_WIDTH)
		_add_panel(wall, Vector3(width, 0.03, 0.02), line, Color("9fb0c4"))


func _add_panel(parent: Node3D, size: Vector3, at: Vector3, colour: Color) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	mesh.material = material
	var panel := MeshInstance3D.new()
	panel.mesh = mesh
	panel.position = at
	parent.add_child(panel)


func _add_collider(size: Vector3, at: Vector3, turn: Basis = Basis.IDENTITY) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	var body := StaticBody3D.new()
	body.collision_layer = JunkType.HOLD_LAYER
	body.collision_mask = JunkType.JUNK_LAYER
	body.transform = Transform3D(turn, at)
	body.add_child(collider)
	add_child(body)
