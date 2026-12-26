class_name CoreSockets
extends Node3D
## The twelve sockets on the engine room's wall, and a glowing core in each one that has been filled.
## Matching parts are drawn together, so all of them cost only a few draws.

const _COLUMNS: Array[float] = [-2.3, -1.85, -0.15, 0.3]
const _ROWS: Array[float] = [1.2, 0.8, 0.4]
const _DEPTH: float = -1.5
const _SIZE: float = 0.3
const _HEART: float = 0.105
const _GLOW_SIZE: float = 0.64
const _GLOW := Color(0.1, 0.75, 1.0)
## A new core falls in through the ceiling, in front of the wall.
const _FALL_FROM := Vector3(-0.9, 2.9, -0.75)
const _LAND_TIME: float = 0.3

var _sockets: MultiMesh
var _hearts: MultiMesh
var _cages: MultiMesh
var _glows: MultiMesh
var _fall: Tween


func _ready() -> void:
	_sockets = _crowd(_make_socket(), HeroLooks.paint("toy", {&"roughness": 0.35}))
	_hearts = _crowd(ToyMesh.new().ball(_HEART, 16).finish(), HeroLooks.paint("plasma", {
		# Brighter than in play, because these are small and far away.
		&"deep": Color("0a8fd6"), &"bright": Color("6bffff"),
	}))
	_cages = _crowd(_make_cage(), HeroLooks.paint("toy", {&"roughness": 0.3}))
	_glows = _crowd(HeroLooks.square(_GLOW_SIZE), _make_glow())
	for i: int in _sockets.instance_count:
		_sockets.set_instance_transform(i, Transform3D(Basis.IDENTITY, place_of(i)))
	show_count(0)


## Where a socket is. They fill row by row, from the top left.
static func place_of(index: int) -> Vector3:
	return Vector3(_COLUMNS[index % _COLUMNS.size()], _ROWS[index / _COLUMNS.size()], _DEPTH)


## How many sockets glow.
func filled() -> int:
	return _hearts.visible_instance_count


## Fills this many sockets at once.
func show_count(count: int) -> void:
	if _fall != null:
		_fall.kill()
	for crowd: MultiMesh in [_hearts, _cages, _glows]:
		crowd.visible_instance_count = count
	for i: int in count:
		_put(i, place_of(i), 1.0, 1.0)


## Fills this many sockets. The last core falls into place, and the caller is told when it lands.
func drop(count: int, landed: Callable, time: float) -> void:
	show_count(count)
	var newest: int = count - 1
	_put(newest, _FALL_FROM, 1.4, 1.0)
	_fall = create_tween()
	_fall.tween_method(_fly.bind(newest), 0.0, 1.0, time)
	_fall.tween_callback(landed)
	# The glow swells for a moment as it clicks in.
	_fall.tween_method(func(part: float) -> void:
		_put(newest, place_of(newest), 1.0 + 0.25 * sin(part * PI), 1.0 + 1.6 * (1.0 - part)), 0.0, 1.0, _LAND_TIME)


func _fly(part: float, index: int) -> void:
	var at: Vector3 = _FALL_FROM.lerp(place_of(index), part)
	# Falls slowly at first, while it slides sideways at a steady speed.
	at.y = lerpf(_FALL_FROM.y, place_of(index).y, part * part)
	_put(index, at, lerpf(1.4, 1.0, part), 1.0)


func _put(index: int, at: Vector3, size: float, glow: float) -> void:
	# Each one is turned its own way, so they do not look like copies.
	var turn := Basis.from_euler(Vector3(0.45, index * 1.3, 0.3)).scaled(Vector3.ONE * size)
	# A little nearer to the eye, so each one still shows in the middle of its socket.
	var front: Vector3 = at.direction_to(ShipView.EYE) * 0.07
	_hearts.set_instance_transform(index, Transform3D(turn, at + front))
	_cages.set_instance_transform(index, Transform3D(turn, at + front))
	# Behind the socket, so its gold ring stays gold.
	_glows.set_instance_transform(index, Transform3D(Basis.from_scale(Vector3.ONE * glow), at - front * 0.7))


func _crowd(mesh: Mesh, paint: Material) -> MultiMesh:
	var crowd := MultiMesh.new()
	crowd.transform_format = MultiMesh.TRANSFORM_3D
	crowd.mesh = mesh
	crowd.instance_count = _COLUMNS.size() * _ROWS.size()
	# They stay on one wall, so there is no need to work out what is in sight each time one moves.
	crowd.custom_aabb = AABB(Vector3(-3, 0, -1.7), Vector3(4, 3.5, 1.5))
	var model := MultiMeshInstance3D.new()
	model.multimesh = crowd
	model.material_override = paint
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(model)
	return crowd


## A gold ring around a dark dish, standing flat against the wall.
func _make_socket() -> Mesh:
	var toy := ToyMesh.new()
	toy.painted(Color("141a33")).at(Vector3(0, 0, -0.03), Vector3(90, 0, 0), Vector3(1, 0.35, 1)).ball(_SIZE * 0.44, 14)
	toy.painted(Color("f2b52e")).at(Vector3.ZERO, Vector3(90, 0, 0)).ring(_SIZE * 0.44, _SIZE * 0.075, 22, 6)
	return toy.finish()


## A small, plain copy of the cage around the game's core.
func _make_cage() -> Mesh:
	var toy := ToyMesh.new().painted(Color("1b2547"))
	for turn: Vector3 in [Vector3.ZERO, Vector3(90, 0, 0), Vector3(0, 0, 90)]:
		toy.at(Vector3.ZERO, turn).ring(_HEART * 1.1, 0.01, 24, 6)
	return toy.finish()


func _make_glow() -> Material:
	var paint: StandardMaterial3D = Effects.glow(_GLOW)
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_texture = EngineGlow.soft_disc()
	return paint
