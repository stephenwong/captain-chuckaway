class_name FxWhirl
extends Node3D
## A whirlpool lying over the hatch, with streaks rushing round and into it.

signal done(whirl: FxWhirl)

const _SHADER: Shader = preload("res://game/fx/whirl.gdshader")

var _age: float = 0.0
var _life: float = 1.0
var _opens: float = 0.25
var _paint := ShaderMaterial.new()
var _pool := MeshInstance3D.new()
var _streaks: FxSwarm = FxSwarm.create(FxSwarm.SPARKS, &"streak", 5)


func _init() -> void:
	var card := PlaneMesh.new()
	card.size = Vector2.ONE * 2.0
	_paint.shader = _SHADER
	_paint.render_priority = 1
	card.material = _paint
	_pool.mesh = card
	_pool.position.y = 0.22
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pool)
	add_child(_streaks)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		done.emit(self)
		return
	var open: float = smoothstep(0.0, _opens, _age) * (1.0 - smoothstep(_life - 0.25, _life, _age))
	_paint.set_shader_parameter(&"open", open)
	_paint.set_shader_parameter(&"age", _age)
	_streaks.paint.set_shader_parameter(&"fade", open)
	_streaks.show_age(_age)


## Reach is how far away the streaks begin, in metres.
func spin(deep: Color, foam: Color, width: float, reach: float, life: float) -> void:
	_age = 0.0
	_life = life
	_opens = minf(0.35, life * 0.3)
	_pool.scale = Vector3(width, 1.0, width)
	for pair: Array in [["deep", deep], ["foam", foam], ["turning", 9.0], ["strength", 0.95], ["open", 0.0]]:
		_paint.set_shader_parameter(pair[0], pair[1])
	_streaks.dress({
		"amount": 90.0, "inward": reach, "life": 0.9, "swirl": 7.0, "flat_swirl": 1.0, "keep_going": 1.0,
		"tail": 0.09, "width": 0.05, "tint": foam, "power": 1.8, "lift": 0.8, "fade": 0.0,
	})
