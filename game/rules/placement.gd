class_name Placement
extends RefCounted
## Plain maths for moving and turning the held piece. Views are numbered 0 to 3.


static func view_basis(view: int) -> Basis:
	return _snap(Basis(Vector3.UP, view * PI / 2.0))


static func spin(turn: Basis) -> Basis:
	return _snap(Basis(Vector3.UP, -PI / 2.0) * turn)


## Tips the top of the piece away from the camera.
static func tip(turn: Basis, view: int) -> Basis:
	return _snap(Basis(view_basis(view).x, -PI / 2.0) * turn)


static func clamp_to_hold(at: Vector2, half_size: Vector3, hold_half_width: float) -> Vector2:
	var room := Vector2(hold_half_width - half_size.x, hold_half_width - half_size.z).max(Vector2.ZERO)
	return at.clamp(-room, room)


## Quarter turns only hold 0, 1 and -1, so rounding stops errors building up.
static func _snap(turn: Basis) -> Basis:
	return Basis(turn.x.round(), turn.y.round(), turn.z.round())
