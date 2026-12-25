class_name PopText
extends Label
## Loud text whose letters bounce in one after another. Set the text with pop().

const _INK := Color("131a33")
const _STAGGER: float = 0.035
const _GROW: float = 0.3
const _MAX_STAGGER: float = 0.3

## Each letter leans this much, in turn, for a hand-lettered look.
@export var lean: float = 0.05
@export var colour := Color("fff4df"):
	set(value):
		colour = value
		queue_redraw()
## How far the dark side below the letters reaches, as a part of the letter size.
@export var depth: float = 0.07

var _time: float = 0.0
var _starts: PackedFloat32Array = []
var _widths: PackedFloat32Array = []
var _step: float = _STAGGER


func _ready() -> void:
	# The letters are drawn here one by one, so the label's own drawing is hidden.
	visible_characters = 0
	material = material.duplicate()
	set_process(false)


func pop(words: String, size_px: int = 0, delay: float = 0.0) -> void:
	text = words
	if size_px > 0:
		add_theme_font_size_override("font_size", size_px)
	_measure()
	_time = -delay
	_step = minf(_STAGGER, _MAX_STAGGER / maxf(words.length(), 1.0))
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	# Slow motion must not slow the words down.
	_time += delta / maxf(Engine.time_scale, 0.05)
	queue_redraw()
	if _time > _step * text.length() + _GROW * 2.0:
		set_process(false)


func _measure() -> void:
	var font: Font = get_theme_font("font")
	var font_size: int = get_theme_font_size("font_size")
	_starts.resize(text.length())
	_widths.resize(text.length())
	var before: float = 0.0
	for i: int in text.length():
		var after: float = font.get_string_size(text.left(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_starts[i] = before
		_widths[i] = after - before
		before = after
	(material as ShaderMaterial).set_shader_parameter("letter_size", font_size)


func _draw() -> void:
	if _starts.size() != text.length() or text.is_empty():
		return
	var font: Font = get_theme_font("font")
	var font_size: int = get_theme_font_size("font_size")
	var outline: int = int(font_size * 0.2)
	var whole: float = _starts[-1] + _widths[-1]
	var left: float = (size.x - whole) / 2.0
	var middle: float = size.y / 2.0
	var base: float = (font.get_ascent(font_size) - font.get_descent(font_size)) / 2.0
	for layer: int in 3:
		for i: int in text.length():
			var grown: float = _grown(i)
			if grown <= 0.0 or text[i] == " ":
				continue
			var turn: float = lean * (1.0 if i % 2 == 0 else -1.0) + (1.0 - grown) * 0.5
			var at := Vector2(left + _starts[i] + _widths[i] / 2.0, middle + (1.0 - grown) * font_size * 0.4)
			if layer == 0:
				at.y += font_size * depth
			draw_set_transform(at, turn, Vector2.ONE * grown)
			var corner := Vector2(-_widths[i] / 2.0, base)
			if layer < 2:
				draw_char_outline(font, corner, text[i], font_size, outline, _INK)
			else:
				draw_char(font, corner, text[i], font_size, colour)
	draw_set_transform(Vector2.ZERO)


## From 0 to 1 with a bounce past 1 on the way.
func _grown(letter: int) -> float:
	var t: float = clampf((_time - letter * _step) / _GROW, 0.0, 1.0)
	var back: float = t - 1.0
	return 0.0 if t <= 0.0 else 1.0 + back * back * (3.6 * back + 2.6)
