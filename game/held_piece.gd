class_name HeldPiece
extends Node3D
## The piece being placed, plus its landing outline. It has no physics body until dropped.

const _TURN_SPEED: float = 20.0
## Keeps the piece just off the walls so it does not scrape down them.
const _WALL_GAP: float = 0.01
const _CAST_DISTANCE: float = 12.0
## How close a wall or object must be for the piece to slide against it.
const _SNAP_REACH: float = 0.35
const _FALL_GRAVITY: float = 9.8
## Stops the fall just short, so the piece never starts inside what it lands on.
const _TOUCHDOWN_GAP: float = 0.005
const _SAFE_COLOUR := Color(0.4, 1.0, 0.8, 0.35)
const _TIP_COLOUR := Color(1.0, 0.5, 0.1, 0.6)
## Checks this many spots along each side of the piece for something underneath.
const _SUPPORT_SPOTS: int = 10
const _SUPPORT_LIFT: float = 0.03
## Junk this far below still counts, because a piece can settle onto it with a slight lean.
const _SUPPORT_REACH: float = 0.1
## An off-balance piece only tips if it can lean this far without meeting something.
const _TIP_ANGLE: float = deg_to_rad(8.0)
const _TIP_CLEARANCE: float = 0.03
## A wall beside the piece does not hold it up, because the piece slides back as it leans.
const _TIP_SLIDE: float = 0.1
## Lifts the piece off whatever it rests on while looking sideways.
const _SNAP_LIFT: float = 0.05

var type: JunkType
var turn: Basis = Basis.IDENTITY
var outline := Node3D.new()
## True when the piece looks likely to tip over after landing where the outline shows.
var will_tip: bool = false
## Speed during the drop, which landing feedback uses.
var fall_speed: float = 0.0


var _judged_at: Transform3D
var _model := Node3D.new()
var _shapes: Array[Shape3D] = []
var _outline_material := StandardMaterial3D.new()


func _ready() -> void:
	# Moved by code every frame, so physics interpolation would only add lag.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_model)
	outline.top_level = true
	add_child(outline)
	_outline_material.albedo_color = _SAFE_COLOUR
	_outline_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_outline_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Stays visible through the pile, and through the piece itself in the top view.
	_outline_material.no_depth_test = true


func _process(delta: float) -> void:
	var eased: float = 1.0 - exp(-_TURN_SPEED * delta)
	_model.quaternion = _model.quaternion.slerp(turn.get_rotation_quaternion(), eased)
	_model.position = _model.position.lerp(Vector3.ZERO, eased)


func _physics_process(_delta: float) -> void:
	if visible and type != null:
		_update_outline()
		_update_warning()


func show_type(new_type: JunkType) -> void:
	type = new_type
	turn = Basis.IDENTITY
	_model.transform = Transform3D.IDENTITY
	for old: Node in _model.get_children() + outline.get_children():
		old.free()
	type.add_meshes(_model)
	type.add_meshes(outline, _outline_material)
	_shapes.clear()
	for part: JunkPart in type.parts:
		_shapes.append(part.shape())
	position = Vector3.ZERO
	fall_speed = 0.0
	_stay_inside()
	_update_outline()
	_judged_at = Transform3D()
	outline.show()
	show()


func slide(by: Vector2) -> void:
	position += Vector3(by.x, 0, by.y)
	_stay_inside()


func spin() -> void:
	turn = Placement.spin(turn)
	_stay_inside()
	snap()


func tip(view: int) -> void:
	turn = Placement.tip(turn, view)
	_stay_inside()
	snap()


## Slides the piece flush against the nearest wall or object on each axis, if one is close.
func snap() -> void:
	var before: Vector3 = position
	for axis: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		_update_outline()
		var landing: Transform3D = outline.global_transform.translated(Vector3.UP * _SNAP_LIFT)
		var forward: float = _clear_share(landing, axis * _SNAP_REACH)
		var backward: float = _clear_share(landing, -axis * _SNAP_REACH)
		var nearest: float = minf(forward, backward)
		if nearest < 1.0:
			var side: Vector3 = axis if forward < backward else -axis
			position += side * maxf(nearest * _SNAP_REACH - _WALL_GAP, 0.0)
			_stay_inside()
	_update_outline()
	# The piece moves at once. Only its picture glides, so the player can follow it.
	_model.position += before - position


## Moves the piece down the path the outline checked. Returns true once it touches down.
func fall(delta: float) -> bool:
	outline.hide()
	_update_outline()
	fall_speed += _FALL_GRAVITY * delta
	var room: float = maxf(position.y - outline.global_position.y - _TOUCHDOWN_GAP, 0.0)
	position.y -= minf(fall_speed * delta, room)
	return fall_speed * delta >= room


func _stay_inside() -> void:
	var half: Vector3 = type.half_size(turn)
	var at: Vector2 = Placement.clamp_to_hold(
		Vector2(position.x, position.z), half, Hold.HALF_WIDTH - _WALL_GAP
	)
	position = Vector3(at.x, Hold.HEIGHT + Hold.DROP_CLEARANCE + half.y, at.y)


func _update_outline() -> void:
	var start := Transform3D(turn, global_position)
	var fall: float = _clear_share(start, Vector3.DOWN * _CAST_DISTANCE)
	outline.global_transform = start.translated(Vector3.DOWN * _CAST_DISTANCE * fall)


## The share of a movement, from 0 to 1, the piece can make before touching something.
func _clear_share(from: Transform3D, motion: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = JunkType.HOLD_LAYER | JunkType.JUNK_LAYER
	query.motion = motion
	var nearest: float = 1.0
	for i: int in _shapes.size():
		query.shape = _shapes[i]
		query.transform = from.translated_local(type.parts[i].offset)
		nearest = minf(nearest, space.cast_motion(query)[0])
	return nearest


func _update_warning() -> void:
	if outline.global_transform.is_equal_approx(_judged_at):
		return
	_judged_at = outline.global_transform
	var centre: Vector3 = _judged_at * type.centre()
	var flat_centre := Vector2(centre.x, centre.z)
	var support: PackedVector2Array = _find_support(_judged_at)
	will_tip = support.is_empty() or (
		Balance.is_off_balance(support, flat_centre)
		and _has_room_to_tip(_judged_at, Balance.pivot(support, flat_centre), flat_centre)
	)
	_outline_material.albedo_color = _TIP_COLOUR if will_tip else _SAFE_COLOUR


## Spots, seen from above, where the landed piece would rest on the floor or the pile.
func _find_support(landing: Transform3D) -> PackedVector2Array:
	var found := PackedVector2Array()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var solids: Array[Fill.Solid] = type.solids(landing)
	var half: Vector3 = type.half_size(turn) * 0.98
	for i: int in _SUPPORT_SPOTS:
		for j: int in _SUPPORT_SPOTS:
			var x: float = landing.origin.x + half.x * (2.0 * i / (_SUPPORT_SPOTS - 1) - 1.0)
			var z: float = landing.origin.z + half.z * (2.0 * j / (_SUPPORT_SPOTS - 1) - 1.0)
			var bottom: float = _underside(solids, x, z)
			if bottom == INF:
				continue
			var query := PhysicsRayQueryParameters3D.create(
				Vector3(x, bottom + _SUPPORT_LIFT, z), Vector3(x, bottom - _SUPPORT_REACH, z),
				JunkType.HOLD_LAYER | JunkType.JUNK_LAYER
			)
			if not space.intersect_ray(query).is_empty():
				found.append(Vector2(x, z))
	return found


func _underside(solids: Array[Fill.Solid], x: float, z: float) -> float:
	var bottom: float = INF
	for solid: Fill.Solid in solids:
		bottom = minf(bottom, solid.underside(x, z))
	return bottom


## Leans the landed piece around its pivot and checks whether anything would prop it up.
func _has_room_to_tip(landing: Transform3D, pivot: Vector2, centre: Vector2) -> bool:
	var bottom: float = _underside(type.solids(landing), pivot.x, pivot.y)
	if bottom == INF:
		bottom = landing.origin.y - type.half_size(turn).y
	var around := Vector3(pivot.x, bottom, pivot.y)
	var lean: Vector2 = (centre - pivot).normalized()
	# Balanced on its pivot, it could go either way.
	var directions: Array[Vector2] = [lean]
	if centre.distance_to(pivot) < 0.02:
		directions = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]
	for direction: Vector2 in directions:
		var toward := Vector3(direction.x, 0, direction.y)
		for slide: Vector3 in [Vector3.ZERO, -toward * _TIP_SLIDE]:
			if (
				_is_lean_clear(landing, around, toward, _TIP_ANGLE / 2.0, slide / 2.0)
				and _is_lean_clear(landing, around, toward, _TIP_ANGLE, slide)
			):
				return true
	return false


func _is_lean_clear(
	landing: Transform3D, around: Vector3, toward: Vector3, angle: float, slide: Vector3
) -> bool:
	var lean := Basis(Vector3.UP.cross(toward).normalized(), angle)
	var spot: Vector3 = around + lean * (landing.origin - around) + slide + Vector3.UP * _TIP_CLEARANCE
	var pose := Transform3D(lean * landing.basis, spot)
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = JunkType.HOLD_LAYER | JunkType.JUNK_LAYER
	for i: int in _shapes.size():
		query.shape = _shapes[i]
		query.transform = pose.translated_local(type.parts[i].offset)
		if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
			return false
	return true
