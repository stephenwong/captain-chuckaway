class_name ViewCamera
extends Camera3D
## Swings between four side views, with a top-down view over any of them.

const SWING_TIME: float = 0.3
const _DISTANCE: float = 18.0
const _SIDE_PITCH: float = deg_to_rad(33.0)
const _TARGET := Vector3(0, 4.0, 0)

## Which side the camera is on, 0 to 3.
var view: int = 0
var is_top: bool = false

var _yaw: float = 0.0
var _pitch: float = _SIDE_PITCH
var _goal_yaw: float = 0.0
var _swing: Tween
var _shake: float = 0.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	# Fixing the width keeps the hold the same size on taller phones.
	keep_aspect = Camera3D.KEEP_WIDTH
	fov = 26.0
	_place(_yaw, _pitch)


func _process(delta: float) -> void:
	_shake = maxf(_shake - delta * 0.6, 0.0)
	h_offset = randf_range(-_shake, _shake)
	v_offset = randf_range(-_shake, _shake)


## Shakes by up to this many metres, fading out in about half a second or less.
func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func swing(steps: int) -> void:
	view = posmod(view + steps, 4)
	_goal_yaw += steps * PI / 2.0
	_animate()


func toggle_top() -> void:
	is_top = not is_top
	_animate()


## True when a touch lands on the hold or the space where the piece is held.
func is_over_hold(at: Vector2) -> bool:
	var corners := PackedVector2Array()
	for x: float in [-Hold.HALF_WIDTH, Hold.HALF_WIDTH]:
		for z: float in [-Hold.HALF_WIDTH, Hold.HALF_WIDTH]:
			for y: float in [0.0, Hold.HEIGHT + 2.0]:
				corners.append(unproject_position(Vector3(x, y, z)))
	return Geometry2D.is_point_in_polygon(at, Geometry2D.convex_hull(corners))


## Turns a finger movement into a level movement that keeps the piece under the finger.
func drag_to_world(by: Vector2, piece: Vector3) -> Vector2:
	var plane := Plane(Vector3.UP, piece)
	var screen: Vector2 = unproject_position(piece) + by
	var hit: Variant = plane.intersects_ray(
		project_ray_origin(screen), project_ray_normal(screen)
	)
	if hit == null:
		return Vector2.ZERO
	var moved: Vector3 = hit - piece
	return Vector2(moved.x, moved.z)


func _animate() -> void:
	if _swing != null:
		_swing.kill()
	var goal_pitch: float = PI / 2.0 if is_top else _SIDE_PITCH
	var from := Vector2(_yaw, _pitch)
	_swing = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_swing.tween_method(
		func(at: Vector2) -> void: _place(at.x, at.y),
		from, Vector2(_goal_yaw, goal_pitch), SWING_TIME
	)


func _place(yaw: float, pitch: float) -> void:
	_yaw = yaw
	_pitch = pitch
	basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	position = _TARGET + basis.z * _DISTANCE
