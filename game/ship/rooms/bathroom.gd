extends MovingRoom
## The bathroom. Steam rises from the hot tap and past the mirror.

const _STEAM: Shader = preload("res://game/ship/rooms/bathroom.gdshader")
const _PLACE := Rect2(5, 0, 190, 262)


func _add_motion() -> void:
	_paint_over(_STEAM, [_PLACE])
