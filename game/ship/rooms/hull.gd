extends MovingRoom
## The outside of the ship. Once every core is home, flames shoot out of its engine.

const _FLAMES: Shader = preload("res://game/ship/rooms/hull.gdshader")
const _PLACE := Rect2(-340, 1640, 440, 420)
const _IGNITE_TIME: float = 0.7

var _ignite: Tween
var _is_burning: bool = false


func _add_motion() -> void:
	_paint_over(_FLAMES, [_PLACE])


## The last core comes after the hull's own lights, so the flames have a fade of their own.
func show_count(count: int) -> void:
	var is_first_look: bool = _level < 0
	super(count)
	if _mover == null:
		return
	var is_on: bool = count >= Dumps.ALL.size()
	if is_on == _is_burning:
		return
	_is_burning = is_on
	if _ignite != null:
		_ignite.kill()
	if is_on and not is_first_look:
		_ignite = create_tween()
		_ignite.tween_method(_burn, 0.0, 1.0, _IGNITE_TIME).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	else:
		_burn(1.0 if is_on else 0.0)


func _show_motion(_amount: float) -> void:
	pass


func _burn(amount: float) -> void:
	super._show_motion(amount)
