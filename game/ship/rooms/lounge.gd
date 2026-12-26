extends MovingRoom
## The lounge. The old telly flickers, and lights up the wall around it.

const _TELLY: Shader = preload("res://game/ship/rooms/lounge.gdshader")
const _PLACE := Rect2(784, 262, 320, 268)


func _add_motion() -> void:
	_paint_over(_TELLY, [_PLACE])
