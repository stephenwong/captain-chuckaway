class_name SpeechMark
extends Control
## A small bubble that floats beside whoever has something new to say.

const _SIZE: float = 84.0
const _PAPER := Color("fffaf0")
const _INK := Color("131a33")
const _LINE: float = 6.0

var _age: float = 0.0
var _mark := Label.new()


func _ready() -> void:
	# A tap goes to the room behind, which is what opens the chat.
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2.ONE * _SIZE
	pivot_offset = Vector2(0, _SIZE)
	_mark.text = "!"
	_mark.theme_type_variation = &"LoudLabel"
	_mark.add_theme_font_size_override("font_size", 64)
	_mark.add_theme_color_override("font_color", Color("e8372c"))
	_mark.add_theme_constant_override("outline_size", 0)
	_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_mark)
	_mark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## Puts the tip of its tail here, and bobs up and down.
func point_at(tip: Vector2) -> void:
	position = tip + Vector2(6, -_SIZE - 14 + sin(_age * 3.4) * 6.0)


func _process(delta: float) -> void:
	_age += delta
	# A hop every few seconds, so that it is noticed.
	var hop: float = sin(clampf(fmod(_age, 3.0) / 0.4, 0.0, 1.0) * PI)
	scale = Vector2.ONE * (1.0 + hop * 0.14)


func _draw() -> void:
	var middle := Vector2.ONE * _SIZE / 2.0
	var tail := PackedVector2Array([Vector2(8, 52), Vector2(-4, _SIZE + 10), Vector2(38, 76)])
	draw_circle(middle, _SIZE / 2.0, _INK, true, -1.0, true)
	draw_colored_polygon(tail, _INK)
	draw_circle(middle, _SIZE / 2.0 - _LINE, _PAPER, true, -1.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(16, 50), Vector2(4, _SIZE), Vector2(38, 68)]), _PAPER)
