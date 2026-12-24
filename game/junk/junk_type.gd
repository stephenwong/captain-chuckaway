class_name JunkType
extends Resource
## Everything that defines one kind of junk. Add a .tres file here to add a type.

const FOLDER: String = "res://game/junk/"
const HOLD_LAYER: int = 1
const JUNK_LAYER: int = 2

@export var name: String
@export var mass: float = 1.0
@export var value: int = 1
@export var colour: Color
@export var landing_sound: AudioStream
@export var parts: Array[JunkPart]

var _points := PackedVector3Array()


static func load_all() -> Array[JunkType]:
	var types: Array[JunkType] = []
	for file: String in ResourceLoader.list_directory(FOLDER):
		if file.ends_with(".tres"):
			types.append(load(FOLDER + file))
	return types


## Every corner of the object, each listed once.
func points() -> PackedVector3Array:
	if _points.is_empty():
		var unique: Dictionary = {}
		for part: JunkPart in parts:
			for point: Vector3 in part.mesh.get_faces():
				unique[point + part.offset] = true
		_points = PackedVector3Array(unique.keys())
	return _points


func solids(at: Transform3D) -> Array[Fill.Solid]:
	var result: Array[Fill.Solid] = []
	for part: JunkPart in parts:
		result.append(part.solid(at))
	return result


## Distance from the centre to each side of the piece once turned.
func half_size(turn: Basis) -> Vector3:
	var half := Vector3.ZERO
	for point: Vector3 in points():
		half = half.max((turn * point).abs())
	return half


## Centre of mass, found by splitting each part into thin pyramids around the origin.
func centre() -> Vector3:
	var total: float = 0.0
	var moment := Vector3.ZERO
	for part: JunkPart in parts:
		var corners: PackedVector3Array = part.mesh.get_faces()
		for i: int in range(0, corners.size(), 3):
			var a: Vector3 = corners[i] + part.offset
			var b: Vector3 = corners[i + 1] + part.offset
			var c: Vector3 = corners[i + 2] + part.offset
			var volume: float = a.dot(b.cross(c))
			total += volume
			moment += (a + b + c) / 4.0 * volume
	return moment / total


func add_meshes(parent: Node3D, material: Material = null) -> void:
	if material == null:
		var plain := StandardMaterial3D.new()
		plain.albedo_color = colour
		material = plain
	for part: JunkPart in parts:
		var model := MeshInstance3D.new()
		model.mesh = part.mesh
		model.position = part.offset
		model.material_override = material
		parent.add_child(model)


func build_body() -> JunkBody:
	var body := JunkBody.new()
	body.type = self
	body.mass = mass
	body.collision_layer = JUNK_LAYER
	body.collision_mask = HOLD_LAYER | JUNK_LAYER
	for part: JunkPart in parts:
		var collider := CollisionShape3D.new()
		collider.shape = part.shape()
		collider.position = part.offset
		body.add_child(collider)
	add_meshes(body)
	return body
