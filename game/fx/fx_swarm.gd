class_name FxSwarm
extends MultiMeshInstance3D
## A crowd of little bits drawn in one go. The shader works out where each one is from its age.

const CHIPS: Shader = preload("res://game/fx/chips.gdshader")
const SPARKS: Shader = preload("res://game/fx/sparks.gdshader")
const PUFFS: Shader = preload("res://game/fx/puffs.gdshader")

var paint := ShaderMaterial.new()


static func create(shader: Shader, shape: StringName, order: int = 0) -> FxSwarm:
	var swarm := FxSwarm.new()
	swarm.multimesh = FxShapes.swarm(shape)
	swarm.paint.shader = shader
	swarm.paint.render_priority = order
	swarm.material_override = swarm.paint
	swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The bits fly far from where the engine thinks they are.
	swarm.custom_aabb = AABB(Vector3.ONE * -12.0, Vector3.ONE * 24.0)
	swarm.hide()
	return swarm


## Gives the crowd its shape and settings, and shows it.
func dress(look: Dictionary, shape: StringName = &"") -> void:
	if shape:
		multimesh = FxShapes.swarm(shape)
	for key: String in look:
		# Lower graphics have fewer bits.
		paint.set_shader_parameter(key, look[key] * Graphics.look().sparks if key == "amount" else look[key])
	show_age(-1.0)
	show()


func show_age(age: float) -> void:
	paint.set_shader_parameter(&"age", age)
