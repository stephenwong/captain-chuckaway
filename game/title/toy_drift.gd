class_name ToyDrift
extends Node3D
## The toys of the title: junk circling the core, more junk drifting past far behind, and
## now and then a golden toilet that has somewhere to be.

## A finger touched one of the things here.
signal poked

const _CORE_SCALE: float = 1.95
const _RING: int = 10
const _FAR: int = 9
## Far toys leave at the bottom and come back at the top, this many metres from the middle.
const _FAR_EDGE: float = 13.0
const _TOILET_EVERY: float = 13.0
const _TOILET_TIME: float = 6.5
## The free height that the ring needs at full size, in metres.
const _ROOM: float = 4.0
const _POKE_TIME: float = 0.9
## A finger this many pixels away still counts as a touch.
const _POKE_REACH: float = 130.0

var _age: float = 0.0
var _toys: Array[Node3D] = []
var _spins: Array[Vector3] = []
var _seeds: Array[Vector3] = []
var _core: Core
var _toilet: Treasure
var _haze: StandardMaterial3D
var _types: Array[JunkType] = []
## How far each toy is from its last poke, from 1 down to 0. The core and toilet come last.
var _pokes: Array[float] = []
## 0 while drifting, and 1 once everything has been pulled into the core.
var _pull: float = 0.0
var _size: float = 1.0
var _luck := RandomNumberGenerator.new()


func _ready() -> void:
	_luck.seed = 7
	_types = JunkType.load_all()
	for i: int in _RING + _FAR:
		var toy: Node3D = _toy(_types[i % _types.size()])
		if i >= _RING:
			_add_haze(toy)
		add_child(toy)
		_toys.append(toy)
		_spins.append(Vector3(_luck.randf_range(-1, 1), _luck.randf_range(-1, 1), _luck.randf_range(-1, 1)))
		_seeds.append(Vector3(_luck.randf(), _luck.randf(), _luck.randf()))
	_core = Core.new()
	_toilet = Treasure.new()
	for ball: Core in [_core, _toilet]:
		_make_still(ball)
		add_child(ball)
	_toilet.hide()
	_pokes.resize(_toys.size() + 2)
	_pokes.fill(0.0)
	_process(0.0)


func _process(delta: float) -> void:
	_age += minf(delta, 0.05)
	for i: int in _pokes.size():
		_pokes[i] = maxf(_pokes[i] - delta / _POKE_TIME, 0.0)
	_core.position = Vector3(0, sin(_age * 0.9) * 0.1, 0)
	_core.rotation = Vector3(_age * 0.13, _age * 0.3, 0)
	_core.visible = _age > 0.0
	var since: float = maxf(_age, 0.0)
	var arrived: float = 1.0 - exp(-since * 2.6)
	_core.scale = Vector3.ONE * _CORE_SCALE * _size * (0.001 + arrived + _wobble(_toys.size()) + _pull * 0.25)
	# At first the ring flies in from outside the screen.
	var spread: float = 1.0 + 5.0 * exp(-since * 2.4)
	for i: int in _toys.size():
		var place: Vector3 = _ring_place(i) * Vector3(spread, spread, 1.0) * _size if i < _RING else _far_place(i)
		var spin: float = _age * 0.55 + (1.0 - pow(1.0 - _pokes[i], 3.0)) * -TAU + _pull * 5.0
		_toys[i].position = place.lerp(_core.position, _pull)
		_toys[i].rotation = _seeds[i] * TAU + _spins[i] * spin
		_toys[i].scale = Vector3.ONE * (_size if i < _RING else 1.0) * (1.0 + _wobble(i)) * (1.0 - _pull * 0.95)
	_fly_toilet(fmod(_age + _TOILET_EVERY * 0.75, _TOILET_EVERY) / _TOILET_TIME)


## Keeps the ring and the core away for this many seconds.
func wait(time: float) -> void:
	_age = -time


## Makes the ring smaller when there is little height for it.
func fit(height: float) -> void:
	_size = clampf(height / _ROOM, 0.6, 1.0)


## Pulls every toy into the core, as the game itself does.
func collapse() -> void:
	create_tween().tween_property(self, "_pull", 1.0, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)


## Makes the thing under a finger jump and spin.
func poke(camera: Camera3D, finger: Vector2) -> void:
	var things: Array[Node3D] = _toys.duplicate()
	things.append_array([_core, _toilet])
	var best: int = -1
	var nearest: float = _POKE_REACH
	for i: int in things.size():
		var away: float = camera.unproject_position(things[i].global_position).distance_to(finger)
		if things[i].visible and away < nearest:
			nearest = away
			best = i
	if best < 0:
		return
	_pokes[best] = 1.0
	poked.emit()
	if things[best] == _core:
		Sound.press(6)
	elif things[best] == _toilet:
		Sound.toilet_flushed()
	else:
		Sound.landing(_types[best % _types.size()].name.to_lower(), 6.0)


## A quick swell that dies away after a poke.
func _wobble(i: int) -> float:
	return sin((1.0 - _pokes[i]) * PI * 4.0) * _pokes[i] * 0.22


## An oval around the core, leaning towards the viewer, so toys pass in front and behind.
func _ring_place(i: int) -> Vector3:
	var turn: float = float(i) / _RING * TAU + _age * 0.16
	var wide: float = 2.75 + (_seeds[i].x - 0.5) * 0.9
	var bob: float = sin(_age * 0.7 + i * 1.9) * 0.1 + (_seeds[i].y - 0.5) * 0.5
	return Vector3(cos(turn) * wide, sin(turn) * -1.45 + bob, sin(turn) * 2.6)


func _far_place(i: int) -> Vector3:
	var speed: float = 0.22 + _seeds[i].y * 0.2
	var fall: float = fposmod(_seeds[i].x * _FAR_EDGE * 2.0 - _age * speed, _FAR_EDGE * 2.0)
	var side: float = lerpf(-5.6, 5.6, (float(i - _RING) + 0.5) / _FAR)
	return Vector3(side + sin(_age * 0.2 + i) * 0.3, _FAR_EDGE - fall, -7.0 - _seeds[i].z * 5.0)


## Part is 0 when it comes in on the left and 1 when it is gone on the right.
func _fly_toilet(part: float) -> void:
	_toilet.visible = part < 1.0
	if not _toilet.visible:
		return
	_toilet.position = Vector3(lerpf(-5.0, 5.0, part), (1.55 + sin(part * PI) * 0.5) * _size, 1.2)
	_toilet.rotation = Vector3(0.35, part * 7.0 - 1.5, sin(part * TAU) * 0.45)
	_toilet.scale = Vector3.ONE * _size * (1.15 + _wobble(_toys.size() + 1))


func _make_still(ball: Core) -> void:
	ball.freeze = true
	ball.collision_layer = 0
	ball.collision_mask = 0
	for model: Node in ball.get_children():
		if model is MeshInstance3D and _shows_through(model as MeshInstance3D):
			(model as MeshInstance3D).hide()


## In a pile, a faint copy of the core shows through the junk. Out in the open it looks wrong.
func _shows_through(model: MeshInstance3D) -> bool:
	var paint: Material = model.get_active_material(0)
	if paint is ShaderMaterial:
		return (paint as ShaderMaterial).shader.resource_path.contains("ghost")
	return paint is BaseMaterial3D and (paint as BaseMaterial3D).no_depth_test


## A veil in the colour of space, so that far toys look far.
func _add_haze(toy: Node3D) -> void:
	if _haze == null:
		_haze = Effects.glow(Color(0.13, 0.09, 0.32, 0.55))
	for piece: MeshInstance3D in toy.get_children():
		piece.material_overlay = _haze
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _toy(type: JunkType) -> Node3D:
	var toy := Node3D.new()
	var whole: Mesh = type.get(&"model") as Mesh
	if whole != null:
		var model := MeshInstance3D.new()
		model.mesh = whole
		toy.add_child(model)
		return toy
	var paint := StandardMaterial3D.new()
	paint.albedo_color = type.colour
	paint.roughness = 0.35
	for part: JunkPart in type.parts:
		var piece := MeshInstance3D.new()
		piece.mesh = part.mesh
		piece.position = part.offset
		piece.material_override = paint
		toy.add_child(piece)
	return toy
