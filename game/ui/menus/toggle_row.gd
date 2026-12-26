class_name ToggleRow
extends ToyButton
## One switch in the settings: a picture, a name and a chunky slider.

const _ON := Color("2fb36b")
const _OFF := Color("9a95ab")
const _TRACK := Vector2(196, 92)

var _icon: Texture2D
var _words: String
var _colour: Color
## Where the knob is, from 0 for off to 1 for on.
var _slide: float = 0.0:
	set(value):
		_slide = value
		queue_redraw()
var _slip: Tween


static func create(words: String, picture: Texture2D, colour: Color) -> ToggleRow:
	var row := ToggleRow.new()
	row._words = words
	row._icon = picture
	row._colour = colour
	row.toggle_mode = true
	row.custom_minimum_size.y = 150
	row.accessibility_name = words
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		row.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	return row


func _ready() -> void:
	super()
	toggled.connect(_slide_to)


## Moves the switch at once, without telling anyone.
func set_on(is_on: bool) -> void:
	set_pressed_no_signal(is_on)
	_slide = 1.0 if is_on else 0.0


func _slide_to(is_on: bool) -> void:
	if _slip != null:
		_slip.kill()
	_slip = create_tween().set_ignore_time_scale()
	_slip.tween_property(self, "_slide", 1.0 if is_on else 0.0, 0.28) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _draw() -> void:
	_draw_box(Rect2(Vector2.ZERO, size), PanelSheet.WELL, 48, 8, Color("dcc79c"))
	var chip := Rect2(20, 17, 112, 112)
	_draw_box(chip, _colour, 36, 10, _colour.darkened(0.28))
	_draw_box(Rect2(42, 25, 68, 7), Color(1, 1, 1, 0.35), 4)
	draw_texture_rect(_icon, Rect2(chip.position + Vector2(12, 7), Vector2(88, 88)), false)
	var font: Font = get_theme_font("font", "DarkLabel")
	draw_string(font, Vector2(162, 91), _words, HORIZONTAL_ALIGNMENT_LEFT, -1, 54, PanelSheet.INK)
	_draw_switch(Vector2(size.x - _TRACK.x - 24, 25))


func _draw_switch(at: Vector2) -> void:
	# In steps, so that only a few shades of the box are ever made.
	var on: float = snappedf(clampf(_slide, 0.0, 1.0), 0.1)
	var paint: Color = _OFF.lerp(_ON, on)
	var font: Font = get_theme_font("font", "PlayButton")
	_draw_box(Rect2(at, _TRACK), paint.darkened(0.3), 46)
	_draw_box(Rect2(at + Vector2(0, 8), _TRACK - Vector2(0, 8)), paint, 42)
	draw_string(font, at + Vector2(26, 63), "ON", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, on))
	draw_string(font, at + Vector2(104, 63), "OFF", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(1, 1, 1, 1.0 - on))
	var knob := Rect2(at + Vector2(_slide * (_TRACK.x - 92), -4), Vector2(92, 100))
	_draw_box(knob, Color.WHITE, 46, 12, Color("c9c2d6"))
	_draw_box(Rect2(knob.position + Vector2(28, 40), Vector2(36, 8)), Color("ddd6e6"), 4)
	_draw_box(Rect2(knob.position + Vector2(28, 54), Vector2(36, 8)), Color("ddd6e6"), 4)


func _draw_box(area: Rect2, colour: Color, radius: int, lip: int = 0, lip_colour := Color.BLACK) -> void:
	draw_style_box(PanelPaint.box(colour, radius, lip, lip_colour), area)
