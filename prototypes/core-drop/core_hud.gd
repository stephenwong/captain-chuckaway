class_name CoreHud
extends CanvasLayer
## Taps left, chain marker and the result.

signal same_pressed
signal new_pressed

var _taps: Label = _make_label(76, 130)
var _hint: Label = _make_label(38, 240)
var _chain: Label = _make_label(200, 420)
var _message: Label = _make_label(46, 370)
var _fade: Tween
var _result := ColorRect.new()


func _ready() -> void:
	for label: Label in [_taps, _hint, _chain, _message]:
		add_child(label)
	_hint.text = "Tap bright groups. Drop the core through the hatch.\nDrag to look around."
	_chain.add_theme_color_override("font_color", Color("ff9f43"))
	_result.color = Color(0.03, 0.04, 0.06, 0.6)
	_result.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result.hide()
	add_child(_result)


func show_taps(left: int) -> void:
	_taps.text = "%d tap%s left" % [left, "" if left == 1 else "s"]


func hide_play() -> void:
	for label: Label in [_taps, _hint, _message]:
		label.hide()


func show_message(text: String) -> void:
	_message.text = text
	_message.modulate.a = 1.0
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_message, "modulate:a", 0.0, 0.4).set_delay(1.6)


func show_chain(chain: int) -> void:
	_chain.text = "x%d" % chain
	_chain.modulate.a = 1.0
	create_tween().tween_property(_chain, "modulate:a", 0.0, 0.5).set_delay(0.5)


func show_result(won: bool, stars: int, taps: int, best_chain: int) -> void:
	_hint.hide()
	var title: Label = _make_label(100, 620)
	title.text = "Core out!\n" + "★".repeat(stars) + "☆".repeat(3 - stars) if won else "Core stuck!"
	var detail: Label = _make_label(48, 900)
	detail.text = "Taps left %d\nBest chain x%d" % [taps, best_chain]
	_result.add_child(title)
	_result.add_child(detail)
	_result.add_child(_make_button("Same pile again", 1120, same_pressed))
	_result.add_child(_make_button("New pile", 1310, new_pressed))
	_result.modulate.a = 0.0
	_result.show()
	create_tween().tween_property(_result, "modulate:a", 1.0, 0.4).set_delay(0.5)


func _make_button(text: String, top: float, pressed: Signal) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 54)
	var solid := StyleBoxFlat.new()
	solid.bg_color = Color("33506e")
	solid.set_corner_radius_all(18)
	for style: String in ["normal", "hover", "pressed"]:
		button.add_theme_stylebox_override(style, solid)
	button.position = Vector2(240, top)
	button.size = Vector2(600, 160)
	button.pressed.connect(func() -> void: pressed.emit())
	return button


static func _make_label(size: int, top: float) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_constant_override("outline_size", 14)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.offset_top = top
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
