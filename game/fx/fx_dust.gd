class_name FxDust
extends FxSwarm
## Small puffs of dust where junk lands hard. Only a few at once, all drawn in one go.

const _SPOTS: int = 6
const _EACH: int = 6
const _LIFE: float = 0.5
const _SHADER: Shader = preload("res://game/fx/dust.gdshader")

var _spots: PackedVector4Array = PackedVector4Array()
var _next: int = 0
var _clock: float = 100.0


func _init() -> void:
	multimesh = FxShapes.swarm(&"ball")
	paint.shader = _SHADER
	material_override = paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3.ONE * -12.0, Vector3.ONE * 24.0)
	for spot: int in _SPOTS:
		_spots.append(Vector4.ZERO)
	paint.set_shader_parameter(&"each", _EACH)
	paint.set_shader_parameter(&"life", _LIFE)
	hide()


func _process(delta: float) -> void:
	_clock += delta
	if not visible:
		return
	paint.set_shader_parameter(&"clock", _clock)
	var newest: float = _spots[posmod(_next - 1, _SPOTS)].w
	visible = _clock - newest < _LIFE


## Does nothing if every puff is still in the air.
func puff(at: Vector3, tint: Color) -> void:
	if _clock - _spots[_next].w < _LIFE:
		return
	_spots[_next] = Vector4(at.x, at.y, at.z, _clock)
	_next = (_next + 1) % _SPOTS
	paint.set_shader_parameter(&"spots", _spots)
	paint.set_shader_parameter(&"tint", tint)
	paint.set_shader_parameter(&"clock", _clock)
	show()
