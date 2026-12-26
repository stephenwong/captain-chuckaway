class_name JunkPaints
extends RefCounted
## The paints of a piece that can be tapped, one for each kind of junk. All the pieces share them.

const _PAINT: ShaderMaterial = preload("res://game/junk/look/toy.tres")
## The paint and the glowing line of a piece that can be tapped. Each kind marks the screen with its
## own number, so that one line goes round a whole group and between groups of two kinds.
const _READY_CODE: Array[String] = [
	"""shader_type spatial;
stencil_mode write, %d;
#include "res://game/junk/look/toy.gdshaderinc"
""",
	"""shader_type spatial;
stencil_mode read, compare_not_equal, %d;
#include "res://game/junk/look/ready_line.gdshaderinc"
""",
]
## The first of those numbers. The group under the finger uses 1.
const _FIRST_MARK: int = 2

static var _ready_paints: Dictionary[JunkType, ShaderMaterial] = {}


## Dims all the junk except the group under the finger, from 0 (not at all) to 1.
static func hush(amount: float) -> void:
	_PAINT.set_shader_parameter(&"hush", amount)
	for paint: ShaderMaterial in _ready_paints.values():
		while paint != null:
			paint.set_shader_parameter(&"hush", amount)
			paint = paint.next_pass as ShaderMaterial


## True once the paint of this kind has been made.
static func has_ready(type: JunkType) -> bool:
	return type in _ready_paints


static func ready(for_type: JunkType) -> ShaderMaterial:
	if for_type not in _ready_paints:
		var mark: int = _FIRST_MARK + _ready_paints.size()
		var paint: ShaderMaterial = _painted(_READY_CODE[0] % mark)
		var line: ShaderMaterial = _painted(_READY_CODE[1] % mark)
		line.set_shader_parameter(&"tint", tint(for_type, 0.45))
		paint.next_pass = line
		_ready_paints[for_type] = paint
	return _ready_paints[for_type]


## A bright version of the colour of a kind, mixed with white. All are about equally bright, so
## that white things do not outshine the rest.
static func tint(of_type: JunkType, white: float) -> Color:
	var bright: Color = Color.from_hsv(of_type.colour.h, of_type.colour.s, 1.0).lerp(Color.WHITE, white)
	return bright * minf(1.0, 0.72 / bright.get_luminance())


static func _painted(code: String) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = code
	return paint
