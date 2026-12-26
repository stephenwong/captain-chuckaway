extends MovingRoom
## The bridge. The bulbs around its doorway, along the floor and on the desk take turns to go out.

const _BLINK: Shader = preload("res://game/ship/rooms/bridge.gdshader")
## One side of the doorway, from the floor to the top. The other side is its mirror image.
const _DOOR: Array[Vector2] = [
	Vector2(692, 590), Vector2(692, 549), Vector2(692, 507), Vector2(692, 465), Vector2(692, 423),
	Vector2(691, 381), Vector2(692, 339), Vector2(692, 297), Vector2(692, 256), Vector2(695, 214),
	Vector2(707, 173), Vector2(728, 138), Vector2(758, 109), Vector2(795, 89), Vector2(835, 78),
]
const _DOOR_MIDDLE: float = 856.5
const _FLOOR_Y: float = 757.0
const _FLOOR_X: Array[float] = [245.0, 391.0, 537.0, 684.0, 831.0, 977.0, 1124.0, 1271.0]
const _DESK: Array[Vector2] = [Vector2(337, 425), Vector2(591, 425), Vector2(590, 447)]


func _add_motion() -> void:
	var parts: Array[Rect2] = []
	for bulb: Vector2 in _DOOR:
		parts.append(_around(bulb, 23))
	for i: int in range(_DOOR.size() - 1, -1, -1):
		parts.append(_around(Vector2(_DOOR_MIDDLE * 2.0 - _DOOR[i].x, _DOOR[i].y), 23))
	for x: float in _FLOOR_X:
		parts.append(_around(Vector2(x, _FLOOR_Y), 24))
	for button: Vector2 in _DESK:
		parts.append(_around(button, 18))
	_paint_over(_BLINK, parts)


func _around(middle: Vector2, reach: float) -> Rect2:
	return Rect2(middle - Vector2.ONE * reach, Vector2.ONE * reach * 2.0)
