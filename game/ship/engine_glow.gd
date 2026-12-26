class_name EngineGlow
extends Node3D
## The glow of the ship's engine, once every core is home.

const _PLACE := Vector3(-2.95, 1.1, 0.02)
const _SIZE: float = 0.5
## Over the picture of the hull.
const _ORDER: int = 3

static var _disc: GradientTexture2D

var _age: float = 0.0
var _parts: Array[MeshInstance3D] = []


func _ready() -> void:
	position = _PLACE
	_add(_SIZE * 5.0, Color(0.95, 0.32, 0.08))
	_add(_SIZE * 2.4, Color(1.0, 0.6, 0.18))
	_add(_SIZE, Color(1.0, 0.95, 0.8))


func show_count(count: int) -> void:
	visible = count >= Dumps.ALL.size()


func _process(delta: float) -> void:
	_age += delta
	for i: int in _parts.size():
		_parts[i].scale = Vector3.ONE * (1.0 + 0.07 * sin(_age * (9.0 + i * 5.0)) + 0.05 * sin(_age * 2.3))


## A white spot that fades to nothing at its edge.
static func soft_disc() -> Texture2D:
	if _disc != null:
		return _disc
	var fade := Gradient.new()
	fade.offsets = [0.0, 0.25, 0.55, 1.0] as PackedFloat32Array
	fade.colors = [Color.WHITE, Color(1, 1, 1, 0.6), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)] as PackedColorArray
	_disc = GradientTexture2D.new()
	_disc.gradient = fade
	_disc.fill = GradientTexture2D.FILL_RADIAL
	_disc.fill_from = Vector2(0.5, 0.5)
	_disc.fill_to = Vector2(0.5, 0.0)
	_disc.width = 128
	_disc.height = 128
	return _disc


func _add(size: float, colour: Color) -> void:
	var paint: StandardMaterial3D = Effects.glow(colour)
	paint.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.albedo_texture = soft_disc()
	paint.render_priority = _ORDER
	var spot := MeshInstance3D.new()
	spot.mesh = HeroLooks.square(size)
	spot.material_override = paint
	spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spot)
	_parts.append(spot)
