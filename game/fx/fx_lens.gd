class_name FxLens
extends CanvasLayer
## Bends the finished picture around black holes and shockwaves. It costs nothing while idle,
## and only High graphics has it.

const _MOST: int = 4
const _WAVE_TIME: float = 0.5

var _camera: Camera3D
var _paint := ShaderMaterial.new()
var _cover := ColorRect.new()
var _holes: PackedVector4Array = PackedVector4Array()
var _waves: PackedVector4Array = PackedVector4Array()
var _tints: PackedColorArray = PackedColorArray()
var _used: int = 0
## Starts just above nothing, so that the first frames draw it once and the phone has it ready.
var _smear: float = 0.004
var _smear_from := Vector2(0.5, 1.0)


static func create(camera: Camera3D) -> FxLens:
	var lens := FxLens.new()
	lens._camera = camera
	return lens


func _init() -> void:
	# Above the 3D picture and below the score.
	layer = -1
	_holes.resize(_MOST)
	_waves.resize(_MOST)
	_tints.resize(_MOST)
	_paint.shader = preload("res://game/fx/lens.gdshader")
	_cover.material = _paint
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_cover)
	# After every blast has said what it needs this frame.
	process_priority = 100


func _process(delta: float) -> void:
	if not Graphics.look().ripples:
		_used = 0
		_cover.hide()
		return
	_smear *= exp(-9.0 * delta)
	if _smear < 0.0015:
		_smear = 0.0
	_cover.visible = _used > 0 or _smear > 0.0
	if not _cover.visible:
		return
	for index: int in range(_used, _MOST):
		_holes[index] = Vector4.ZERO
		_waves[index] = Vector4(0, 1, 0, 0)
	_used = 0
	var size: Vector2 = get_viewport().get_visible_rect().size
	_paint.set_shader_parameter(&"holes", _holes)
	_paint.set_shader_parameter(&"waves", _waves)
	_paint.set_shader_parameter(&"tints", _tints)
	_paint.set_shader_parameter(&"tall", size.y / size.x)
	_paint.set_shader_parameter(&"smear", _smear)
	_paint.set_shader_parameter(&"smear_from", _smear_from)


## Splits the colours at the edges of the screen for a moment, away from a place in the pile.
func smear(at: Vector3, amount: float) -> void:
	if not Graphics.look().ripples:
		return
	_smear = maxf(_smear, amount)
	_smear_from = _on_screen(at)


## Called by each blast every frame. Hole is in metres, and since counts from when it let go.
func show_blast(blast: Node3D, hole: float, spun: float, tint: Color, since: float, force: float) -> void:
	var is_waving: bool = since > 0.0 and since < _WAVE_TIME
	if _used >= _MOST or (hole < 0.01 and not is_waving):
		return
	var middle: Vector2 = _on_screen(blast.global_position)
	var metre: float = _on_screen(blast.global_position + _camera.global_basis.x).distance_to(middle)
	_holes[_used] = Vector4(middle.x, middle.y, hole * metre, spun)
	var part: float = clampf(since / _WAVE_TIME, 0.0, 1.0)
	var out: float = (2.2 + 2.6 * force) * (1.0 - pow(1.0 - part, 3.0))
	var push: float = (0.035 + 0.05 * force) * (1.0 - part) * (1.0 - part) if is_waving else 0.0
	_waves[_used] = Vector4(out * metre, (0.22 + 0.2 * force) * metre * (0.5 + part), push, 1.0 if hole > 0.01 else 0.0)
	_tints[_used] = tint.lightened(0.1)
	_used += 1


## A place in the world, in screen widths from the top left.
func _on_screen(at: Vector3) -> Vector2:
	return _camera.unproject_position(at) / get_viewport().get_visible_rect().size.x
