class_name Finale
extends Node
## The end of a won game: the whole pile swirls away down the hatch like bathwater, then the
## core goes off underneath and the camera eases back to show the empty hold.

signal finished

const _HATCH := Vector3(0, -0.2, 0)
const _DRAIN_TIME: float = 1.45
## The last pieces are still a moment behind the first.
const _FIRST_GONE: float = 0.55
const _PAUSE: float = 0.1
## The black hole opens this long before the burst.
const _GATHER: float = 0.42
## Where a treasure comes to rest: at least this far out from the hatch, and this high.
const _LEFT_BEHIND := Vector2(1.25, 0.55)
const _EASE_BACK: float = 1.05


## One piece on its way down.
class Drip:
	var body: JunkBody
	var start: Basis
	var angle: float
	var width: float
	var height: float
	var time: float


var _drips: Array[Drip] = []
var _age: float = 0.0

@onready var _pile: Pile = %Pile
@onready var _camera: ViewCamera = %Camera
@onready var _effects: Effects = %Effects
@onready var _backdrop: Backdrop = %Backdrop


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_age += delta
	for index: int in range(_drips.size() - 1, -1, -1):
		var drip: Drip = _drips[index]
		var part: float = _age / drip.time
		if part >= 1.0:
			drip.body.queue_free()
			_drips.remove_at(index)
		else:
			_swirl(drip, part)
	if _drips.is_empty():
		set_process(false)


func play() -> void:
	for ball: Core in _pile.balls():
		ball.freeze = true
		if ball == _pile.treasure:
			_drop(ball)
	_effects.drain_started(_HATCH, _DRAIN_TIME + _PAUSE + 0.1)
	_open_drain()
	var last: Tween = create_tween()
	last.tween_interval(_DRAIN_TIME + _PAUSE - _GATHER - 0.03)
	last.tween_callback(_effects.core_gathered.bind(_HATCH + Vector3.UP * 0.5, _GATHER))
	var show: Tween = create_tween()
	show.tween_method(_camera.move_to_hatch, 0.0, 1.0, _DRAIN_TIME + _PAUSE) \
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	show.tween_callback(_burst)
	show.tween_method(_camera.move_to_hatch, 1.0, 0.0, _EASE_BACK) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	show.tween_interval(0.2)
	show.tween_callback(finished.emit)


## A treasure left behind drops to the bare floor as the pile under it goes, beside the hatch.
func _drop(ball: Core) -> void:
	# The pod gives up on it and flies off.
	_pile.beam.leave(0.0)
	var floor_place := Vector3(ball.position.x, _LEFT_BEHIND.y, ball.position.z)
	if maxf(absf(floor_place.x), absf(floor_place.z)) < _LEFT_BEHIND.x:
		floor_place.x = _LEFT_BEHIND.x * (1.0 if floor_place.x >= 0.0 else -1.0)
	var fall: Tween = ball.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fall.tween_property(ball, "position", floor_place, 0.75).set_delay(0.45) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)


func _burst() -> void:
	_backdrop.flash(Color("5fe9ff"), 1.0)
	_effects.core_exploded(_HATCH)


## Takes every piece out of the physics. The nearest to the hatch go first.
func _open_drain() -> void:
	var bodies: Array[JunkBody] = _pile.pieces()
	bodies.sort_custom(func(a: JunkBody, b: JunkBody) -> bool:
		return a.global_position.distance_to(_HATCH) < b.global_position.distance_to(_HATCH))
	for index: int in bodies.size():
		var body: JunkBody = bodies[index]
		# Gone first, so that it shines without the line of a piece that can be tapped.
		body.is_gone = true
		body.show_look(JunkBody.Look.READY)
		body.freeze = true
		body.collision_layer = 0
		body.collision_mask = 0
		body.model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		body.model.top_level = true
		var drip := Drip.new()
		drip.body = body
		drip.start = body.model.global_basis
		drip.angle = atan2(body.global_position.z, body.global_position.x)
		drip.width = Vector2(body.global_position.x, body.global_position.z).length()
		drip.height = body.global_position.y
		drip.time = lerpf(_FIRST_GONE, _DRAIN_TIME, index / float(bodies.size()))
		_drips.append(drip)
	_age = 0.0
	set_process(true)


## Pieces turn faster, close in and shrink as they near the hatch.
func _swirl(drip: Drip, part: float) -> void:
	var angle: float = 1.1 * _age * _age + 4.5 * part * part * part
	var height: float = lerpf(drip.height, _HATCH.y, part * part)
	var width: float = drip.width * (1.0 - pow(part, 2.4))
	var place := Vector3(cos(drip.angle + angle) * width, height, sin(drip.angle + angle) * width)
	var turn := Basis(Vector3.UP, -angle) * Basis(Vector3.RIGHT, part * part * 2.5)
	drip.body.model.global_transform = Transform3D(
		(turn * drip.start).scaled(Vector3.ONE * lerpf(1.0, 0.25, part * part * part)), place)
