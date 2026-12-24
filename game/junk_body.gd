class_name JunkBody
extends RigidBody3D
## A dropped piece. Tracks whether it has landed and how long it has been nearly still.

const _STILL_SPEED: float = 0.1
const _STILL_TURN: float = 0.3
## Long enough that the top of a bounce does not count as still.
const _STILL_TIME: float = 0.25

var type: JunkType
var landed: bool = false

var _still_for: float = 0.0


func _ready() -> void:
	contact_monitor = true
	max_contacts_reported = 1
	body_entered.connect(_on_landed, CONNECT_ONE_SHOT)


func _physics_process(delta: float) -> void:
	var slow: bool = linear_velocity.length() < _STILL_SPEED and angular_velocity.length() < _STILL_TURN
	_still_for = _still_for + delta if slow else 0.0


func is_still() -> bool:
	return _still_for >= _STILL_TIME


## Call before removing junk nearby. Sleeping junk can otherwise hang in the air.
func wake() -> void:
	sleeping = false
	_still_for = 0.0


func top() -> float:
	var highest: float = -INF
	for point: Vector3 in type.points():
		highest = maxf(highest, (global_transform * point).y)
	return highest


## The real centre of mass. The node's own position is only the middle of its bounding box.
func centre() -> Vector3:
	return global_position + PhysicsServer3D.body_get_direct_state(get_rid()).center_of_mass


func has_escaped() -> bool:
	var at: Vector3 = centre()
	return maxf(absf(at.x), absf(at.z)) > Hold.HALF_WIDTH or at.y < 0.0


func _on_landed(_other: Node) -> void:
	landed = true
	set_deferred("contact_monitor", false)
