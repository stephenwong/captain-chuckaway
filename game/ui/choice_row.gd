class_name ChoiceRow
extends PanelContainer
## One setting with a few answers side by side, of which one is always chosen.

signal picked(index: int)

const _ON := Color("2fb36b")
const _OFF := Color("fff9ec")
const _BUTTON_HEIGHT: float = 132.0

var _buttons: Array[ToyButton] = []


static func create(words: String, picture: Texture2D, colour: Color, answers: Array[String]) -> ChoiceRow:
	var row := ChoiceRow.new()
	var well: StyleBoxFlat = PanelPaint.box(PanelSheet.WELL, 48, 8, Color("dcc79c")).duplicate()
	well.set_content_margin_all(20)
	well.content_margin_bottom = 30
	row.add_theme_stylebox_override("panel", well)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 18)
	row.add_child(lines)
	lines.add_child(_make_heading(words, picture, colour))
	var side_by_side := HBoxContainer.new()
	side_by_side.add_theme_constant_override("separation", 18)
	lines.add_child(side_by_side)
	var only_one := ButtonGroup.new()
	for index: int in answers.size():
		var button: ToyButton = _make_button(answers[index])
		button.accessibility_name = "%s: %s" % [words, answers[index]]
		button.button_group = only_one
		button.pressed.connect(row.picked.emit.bind(index))
		side_by_side.add_child(button)
		row._buttons.append(button)
	return row


## Marks an answer as the chosen one, without telling anyone.
func choose(index: int) -> void:
	for other: int in _buttons.size():
		_buttons[other].set_pressed_no_signal(other == index)


func chosen() -> int:
	return _buttons.find_custom(func(button: ToyButton) -> bool: return button.button_pressed)


## The same picture and name as in a ToggleRow.
static func _make_heading(words: String, picture: Texture2D, colour: Color) -> Control:
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 30)
	var chip := PanelContainer.new()
	var paint: StyleBoxFlat = PanelPaint.box(colour, 36, 10, colour.darkened(0.28)).duplicate()
	paint.set_content_margin_all(12)
	paint.content_margin_top = 7
	paint.content_margin_bottom = 17
	chip.add_theme_stylebox_override("panel", paint)
	chip.draw.connect(func() -> void:
		chip.draw_style_box(PanelPaint.box(Color(1, 1, 1, 0.35), 4), Rect2(22, 8, 68, 7)))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon := TextureRect.new()
	icon.texture = picture
	icon.custom_minimum_size = Vector2(88, 88)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chip.add_child(icon)
	heading.add_child(chip)
	var name_of_it := Label.new()
	name_of_it.theme_type_variation = &"DarkLabel"
	name_of_it.add_theme_font_size_override("font_size", 54)
	name_of_it.text = words
	heading.add_child(name_of_it)
	return heading


static func _make_button(words: String) -> ToyButton:
	var button := ToyButton.new()
	button.toggle_mode = true
	button.text = words
	button.custom_minimum_size.y = _BUTTON_HEIGHT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 50)
	for state: String in ["normal", "hover"]:
		button.add_theme_stylebox_override(state, _face(_OFF, Color("c9b183"), 12))
	for state: String in ["pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(state, _face(_ON, _ON.darkened(0.3), 4))
	for state: String in ["font_color", "font_hover_color", "font_focus_color"]:
		button.add_theme_color_override(state, PanelSheet.INK)
	for state: String in ["font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, Color.WHITE)
	return button


## The chosen button stays pushed in, so less of its lip shows and its face sits lower.
static func _face(colour: Color, lip_colour: Color, lip: int) -> StyleBoxFlat:
	var face: StyleBoxFlat = PanelPaint.box(colour, 36, lip, lip_colour).duplicate()
	var sunk: int = 12 - lip
	face.expand_margin_top = -sunk
	face.content_margin_top = sunk
	face.content_margin_bottom = lip
	return face
