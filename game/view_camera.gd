class_name ViewCamera
extends Camera3D
## Turns one finger into taps and looking around. Also shakes and zooms for effect.

## The junk under a finger that just came down, or null.
signal touched(piece: JunkBody)
## The touch became a drag, so it can no longer be a tap.
signal dragged
signal tapped(piece: JunkBody)

const _FOV: float = 21.0
const _DISTANCE: float = 18.0
const _FOCUS := Vector3(0, 2.5, 0)
const _HATCH_FOCUS := Vector3(0, 0.6, 0)
const _HATCH_ZOOM: float = 0.62
## A finger that moves this many pixels is looking around, not tapping.
const _DRAG_LIMIT: float = 30.0
const _NO_FINGER: int = -1

var _yaw: float = 0.6
var _pitch: float = 0.45
## 0 shows the whole hold and 1 is close up on the hatch.
var _closeness: float = 0.0
var _shake: float = 0.0
var _kick: float = 0.0
var _finger: int = _NO_FINGER
var _travel: float = 0.0
var _piece: JunkBody


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Fixing the width keeps the hold the same size on taller phones.
	keep_aspect = Camera3D.KEEP_WIDTH
	fov = _FOV
	_place()


func _process(delta: float) -> void:
	_shake = maxf(_shake - delta * 0.8, 0.0)
	h_offset = randf_range(-_shake, _shake)
	v_offset = randf_range(-_shake, _shake)
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-9.0 * delta))
	fov = _FOV - _kick


## Shakes by up to this many metres, then fades out.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


## Jumps closer by this many degrees, then eases back.
func kick(amount: float) -> void:
	_kick = amount


func move_to_hatch(closeness: float) -> void:
	_closeness = closeness
	_place()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag and event.index == _finger:
		_on_drag(event)


func _on_touch(event: InputEventScreenTouch) -> void:
	if event.pressed and _finger == _NO_FINGER:
		_finger = event.index
		_travel = 0.0
		_piece = _piece_at(event.position)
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
	_travel += event.relative.length()
	if _travel < _DRAG_LIMIT:
		return
	if was_tap:
		dragged.emit()
	_yaw -= event.relative.x * 0.006
	_pitch = clampf(_pitch + event.relative.y * 0.005, 0.05, 1.45)
	_place()


func _piece_at(at: Vector2) -> JunkBody:
	var from: Vector3 = project_ray_origin(at)
	var query := PhysicsRayQueryParameters3D.create(
		from, from + project_ray_normal(at) * 60.0, Layers.JUNK
	)
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider") as JunkBody


func _place() -> void:
	var turn := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -_pitch)
	var distance: float = _DISTANCE * lerpf(1.0, _HATCH_ZOOM, _closeness)
	transform = Transform3D(turn, _FOCUS.lerp(_HATCH_FOCUS, _closeness) + turn.z * distance)
