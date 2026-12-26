class_name ViewCamera
extends Camera3D
## Turns one finger into taps and looking around. Also shakes and zooms for effect.

## The junk under a finger that just came down, or null.
signal touched(piece: JunkBody)
## The touch became a drag, so it can no longer be a tap.
signal dragged
signal tapped(piece: JunkBody)

const _FOV: float = 21.0
const _DISTANCE: float = 18.6
## A little under the middle of the hold, which leaves room for the score above it.
const _FOCUS := Vector3(0, 2.72, 0)
const _HATCH_FOCUS := Vector3(0, 1.05, 0)
const _HATCH_ZOOM: float = 0.84
const _HATCH_PITCH: float = 0.74
## How far the view circles round while it closes in on the hatch.
const _HATCH_TURN: float = 0.4
## A finger that moves this many pixels is looking around, not tapping.
const _DRAG_LIMIT: float = 30.0
const _NO_FINGER: int = -1
## The opening swoop is over before the pile can be tapped.
const _ARRIVE_TIME: float = 0.95
## Nobody has touched the screen for this long, so the view begins to breathe.
const _IDLE: float = 2.5

var _yaw: float = 0.6
var _pitch: float = 0.45
## 0 shows the whole hold and 1 is close up on the hatch.
var _closeness: float = 0.0
var _shake: float = 0.0
var _shake_clock: float = 0.0
var _roll: float = 0.0
var _kick: float = 0.0
var _kick_speed: float = 0.0
var _finger: int = _NO_FINGER
## Where the finger is from where it came down, and the furthest it has been.
var _slip := Vector2.ZERO
var _travel: float = 0.0
var _piece: JunkBody
var _touched_at := Vector2.ZERO
## How far the drag turned the view since the last frame, and how fast it still glides.
var _turned := Vector2.ZERO
var _glide := Vector2.ZERO
var _arriving: float = _ARRIVE_TIME
## 1 at the start of the opening swoop and 0 at the end.
var _arrival: float = 0.0
var _rested: float = 0.0
var _breath := Vector2.ZERO
## Which way the swoop and the finale circle. It must not change half way, or the view jumps.
var _way: float = 1.0
var _noise := FastNoiseLite.new()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Fixing the width keeps the hold the same size on taller phones.
	keep_aspect = Camera3D.KEEP_WIDTH
	fov = _FOV
	_noise.frequency = 1.0
	_place()
	arrive()


func _process(delta: float) -> void:
	_rattle(delta)
	_spring_back(delta)
	_glide_on(delta)
	_breathe(delta)
	# The swoop waits for the hatch to open, or most of it would never be seen.
	if not Curtain.is_shut():
		_arriving = minf(_arriving + minf(delta, 0.05), _ARRIVE_TIME)
	_arrival = pow(1.0 - _arriving / _ARRIVE_TIME, 3.0)
	_place()


## Swoops down to the hold from above. Fingers work as usual all the while.
func arrive() -> void:
	_arriving = 0.0


## Shakes by up to this many metres, then fades out.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Jumps closer by this many degrees, then springs back. Below 0 it is knocked away instead.
func kick(amount: float) -> void:
	_kick = amount
	_kick_speed = 0.0


## Starts from the other side, so that something at the left wall is in front.
func mirror() -> void:
	_yaw = -_yaw
	_way = -_way
	_place()


func move_to_hatch(closeness: float) -> void:
	if _closeness == 0.0:
		_way = -1.0 if _yaw < 0.0 else 1.0
	_closeness = closeness
	_place()


## A finger that lifts while the game is paused is never seen, so let go of it now.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and _finger != _NO_FINGER:
		_finger = _NO_FINGER
		dragged.emit()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag and event.index == _finger:
		_on_drag(event)


func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed and _finger == _NO_FINGER:
		_finger = event.index
		_slip = Vector2.ZERO
		_travel = 0.0
		_glide = Vector2.ZERO
		_turned = Vector2.ZERO
		_touched_at = event.position
		_piece = piece_at(event.position)
		touched.emit(_piece)
	elif not event.pressed and event.index == _finger:
		_finger = _NO_FINGER
		if _travel >= _DRAG_LIMIT:
			return
		if event.canceled:
			dragged.emit()
		else:
			tapped.emit(_piece if is_instance_valid(_piece) else null)


func _on_drag(event: InputEventScreenDrag) -> void:
	var was_tap: bool = _travel < _DRAG_LIMIT
	# A resting finger trembles, so only the distance from where it began counts.
	_slip += event.relative
	_travel = maxf(_travel, _slip.length())
	if _travel < _DRAG_LIMIT:
		return
	if was_tap:
		dragged.emit()
	var turn := Vector2(-event.relative.x * 0.006, event.relative.y * 0.005)
	_turned += turn
	_look(turn)
	_place()


func _look(turn: Vector2) -> void:
	_yaw += turn.x
	_pitch = clampf(_pitch + turn.y, 0.05, 1.45)


## The junk that is now under a finger that is still down and has not dragged, or null.
func held_piece() -> JunkBody:
	if _finger == _NO_FINGER or _travel >= _DRAG_LIMIT:
		return null
	# The pile may have moved since the finger came down.
	_piece = piece_at(_touched_at)
	return _piece


## The core or golden toilet under the last touch, or null. Both show through the junk in front.
func touched_ball() -> Core:
	return _hit_at(_touched_at, Layers.CORE) as Core


## The junk that a tap here would hit, or null. Junk right behind the core cannot be hit.
func piece_at(at: Vector2) -> JunkBody:
	return _hit_at(at, Layers.JUNK | Layers.CORE) as JunkBody


func _hit_at(at: Vector2, layers: int) -> Object:
	var from: Vector3 = project_ray_origin(at)
	var query := PhysicsRayQueryParameters3D.create(from, from + project_ray_normal(at) * 60.0, layers)
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider")


## Smooth noise feels like a heavy knock, where random jumps look like a fault.
func _rattle(delta: float) -> void:
	_shake_clock += delta * 17.0
	h_offset = _noise.get_noise_2d(_shake_clock, 3.7) * _shake * 2.2
	v_offset = _noise.get_noise_2d(_shake_clock, 47.3) * _shake * 2.2
	_roll = _noise.get_noise_2d(_shake_clock, 91.1) * _shake * 0.16
	_shake = maxf(_shake * exp(-4.5 * delta) - delta * 0.02, 0.0)


func _spring_back(delta: float) -> void:
	# Long frames are cut up, or the spring would overshoot and grow.
	var left: float = minf(delta, 0.1)
	while left > 0.0:
		var step: float = minf(left, 0.008)
		_kick_speed += (-170.0 * _kick - 17.0 * _kick_speed) * step
		_kick += _kick_speed * step
		left -= step
	fov = _FOV - _kick


## After a drag the view slides on for a moment, like something heavy on a turntable.
func _glide_on(delta: float) -> void:
	if _finger != _NO_FINGER:
		if delta > 0.0:
			_glide = _glide.lerp(_turned / delta, 0.35).limit_length(5.0)
		_turned = Vector2.ZERO
		return
	_look(_glide * delta)
	_glide *= exp(-5.5 * delta)


func _breathe(delta: float) -> void:
	_rested = 0.0 if _finger != _NO_FINGER or _closeness > 0.0 else _rested + delta
	var wide: float = smoothstep(_IDLE, _IDLE + 3.0, _rested)
	var goal := Vector2(sin((_rested - _IDLE) * 0.45) * 0.045, sin((_rested - _IDLE) * 0.31) * 0.016) * wide
	_breath = _breath.lerp(goal, 1.0 - exp(-3.0 * delta))


func _place() -> void:
	var yaw: float = _yaw + _breath.x + _way * (_arrival * 1.3 + _closeness * _HATCH_TURN)
	var pitch: float = lerpf(_pitch, _HATCH_PITCH, _closeness) + _breath.y + _arrival * 0.55
	var turn := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -minf(pitch, 1.5))
	var distance: float = _DISTANCE * lerpf(1.0, _HATCH_ZOOM, _closeness) * (1.0 + 0.45 * _arrival)
	var focus: Vector3 = _FOCUS.lerp(_HATCH_FOCUS, _closeness)
	transform = Transform3D(turn * Basis(Vector3.BACK, _roll), focus + turn.z * distance)
