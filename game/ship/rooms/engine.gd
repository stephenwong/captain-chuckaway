extends MovingRoom
## The engine room. Its three little fans turn.

const _SPIN: Shader = preload("res://game/ship/rooms/engine.gdshader")
const _FANS: Array[Vector2] = [Vector2(116.5, 147), Vector2(117, 259), Vector2(117, 370.5)]
const _REACH: float = 26.0


func _add_motion() -> void:
	var parts: Array[Rect2] = []
	for hub: Vector2 in _FANS:
		parts.append(Rect2(hub - Vector2.ONE * _REACH, Vector2.ONE * _REACH * 2.0))
	_paint_over(_SPIN, parts)
	_motion.set_shader_parameter(&"reach", _REACH)
