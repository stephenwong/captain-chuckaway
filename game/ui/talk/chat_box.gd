class_name ChatBox
extends Control
## Shows the crew's chats one line at a time. The speaker stands behind a bar with their name on it.
## A heading above them says which dump the chat is about.
## A tap that no button wants shows the next line, so whoever owns this need not pass taps on.

## Someone new is speaking, or the same one has gone on.
signal line_shown(who: StringName)
signal closed

const HEIGHT: float = 512.0

const _THEME: Theme = preload("res://game/ui/theme/theme.tres")
const _ARROW: Texture2D = preload("res://game/ui/icons/panel_icon_next.svg")
const _INK := Color("131a33")
const _GREEN := Color("54cf5d")
const _BLUE := Color("2b3a78")
const _BAR: float = 132.0
const _LIP: int = 12
const _GLOSS := Color(1, 1, 1, 0.22)
const _CHIP: float = 76.0
const _HEADING: float = 80.0
## How far a speaker may spring up above this area before being cut off.
const _HEADROOM: float = 70.0
## Speakers come in faster than in the menus, so that nobody waits for the next line.
const _HURRY: float = 1.7
## Taps this soon after a line appears are ignored, so that a double tap never skips one.
const _LEAST_READ: int = 250
## The arrow waits this long for the bubble to open.
const _ARROW_WAIT: int = 650

var _lines: Array[Dictionary] = []
var _at: int = 0
var _is_open: bool = false
var _shown_at: int = 0
var _age: float = 0.0
## Portraits that are kept ready, so that none is loaded in the middle of a chat.
var _faces: Array[Texture2D] = []
var _slide: Tween

var _heading := Label.new()
var _talk := CaptainTalk.new()
var _bar := Panel.new()
var _plate := Label.new()
var _dots := PanelDots.new()
var _skip := ToyButton.new()
## A bobbing arrow on the bubble while there is more to come.
var _more := Panel.new()


func _ready() -> void:
	theme = _THEME
	custom_minimum_size.y = HEIGHT
	mouse_filter = MOUSE_FILTER_IGNORE
	for who: StringName in CaptainTalk.NAMES:
		_faces.append_array(CaptainTalk.faces_of(who))
	_build_talk()
	_build_bar()
	_build_arrow()
	_build_heading()
	hide()
	set_process(false)


## Shows a chat from its first line. A chat with no lines does nothing.
func open(chat: Dictionary) -> void:
	var lines: Array = chat.get("lines", [])
	if lines.is_empty():
		return
	_lines.assign(lines)
	_at = 0
	var was_open: bool = _is_open
	_is_open = true
	if not was_open:
		_slide_in()
	_dots.visible = _lines.size() > 1
	_dots.setup(_lines.size())
	_heading.text = chat.get("heading", "")
	_heading.visible = _heading.text != ""
	_show_line(not was_open)


## Shows one line by itself.
func say(line: Dictionary) -> void:
	if not line.is_empty():
		open({"lines": [line]})


## Shows the next line, or closes after the last one.
func next() -> void:
	if not _is_open:
		return
	if _at == _lines.size() - 1:
		close()
		return
	_at += 1
	_show_line(false)


func close() -> void:
	if not _is_open:
		return
	_is_open = false
	_slide_out()
	closed.emit()


func is_open() -> bool:
	return _is_open


## Still true just after closing, which tells a chat heard to its end from one that was skipped.
func is_at_end() -> bool:
	return _at >= _lines.size() - 1


func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null or not touch.pressed or not _is_open:
		return
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() - _shown_at >= _LEAST_READ:
		Sound.ui_tap()
		next()


func _process(delta: float) -> void:
	_age += delta
	# The speech area covers this one exactly, so the bubble's place is the same in both.
	var corner: Vector2 = _talk.bubble_place().end
	_more.position = corner - Vector2(_CHIP * 0.95 - sin(_age * 6.0) * 5.0, _CHIP * 0.62)
	if Time.get_ticks_msec() - _shown_at > _ARROW_WAIT:
		_more.modulate.a = move_toward(_more.modulate.a, 1.0, delta * 6.0)


func _show_line(is_first: bool) -> void:
	var line: Dictionary = _lines[_at]
	var who: StringName = line.who
	var is_same: bool = who == _talk.who and not is_first
	_talk.set_talk(line.words, line.mood, who)
	if is_same:
		_talk.go_on()
	else:
		_talk.pop_up(0.0, _HURRY)
	# Without a portrait the name is in the bubble.
	_plate.visible = _talk.has_face()
	_plate.text = CaptainTalk.NAMES.get(who, "")
	var paint: Color = CaptainTalk.COLOURS.get(who, _INK)
	_plate.add_theme_stylebox_override("normal", _name_box(paint))
	var is_last: bool = _at == _lines.size() - 1
	_skip.text = "Close" if is_last else "Skip"
	_more.visible = not is_last
	_more.modulate.a = 0.0
	_dots.show_page(_at)
	_shown_at = Time.get_ticks_msec()
	line_shown.emit(who)


func _name_box(paint: Color) -> StyleBoxFlat:
	var box: StyleBoxFlat = PanelPaint.box(paint, 28, 7, paint.darkened(0.35)).duplicate()
	box.content_margin_left = 26
	box.content_margin_right = 26
	box.content_margin_top = 8
	box.content_margin_bottom = 15
	return box


func _slide_in() -> void:
	show()
	set_process(true)
	_start_slide()
	modulate.a = 1.0
	_bar.offset_transform_position = Vector2(0, 90)
	_slide.tween_property(_bar, "offset_transform_position", Vector2.ZERO, 0.35) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_slide.tween_property(_bar, "modulate:a", 1.0, 0.12).from(0.0)


func _slide_out() -> void:
	_start_slide()
	_slide.tween_property(self, "modulate:a", 0.0, 0.18)
	_slide.chain().tween_callback(hide)
	_slide.tween_callback(set_process.bind(false))


func _start_slide() -> void:
	if _slide != null:
		_slide.kill()
	_slide = create_tween().set_parallel()


func _build_talk() -> void:
	# Cuts off a speaker who is still on the way up, so nothing shows below the bar.
	var window := Control.new()
	window.clip_contents = true
	window.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(window)
	window.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	window.offset_left = -_HEADROOM
	window.offset_top = -_HEADROOM
	window.offset_right = _HEADROOM
	window.offset_bottom = -_BAR / 2.0
	_talk.font_size = 46
	_talk.sink = 24.0
	window.add_child(_talk)
	_talk.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_talk.offset_left = _HEADROOM
	_talk.offset_top = _HEADROOM
	_talk.offset_right = -_HEADROOM
	_talk.offset_bottom = -_BAR / 2.0


func _build_bar() -> void:
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_bar.offset_transform_enabled = true
	_bar.add_theme_stylebox_override("panel", PanelPaint.box(_BLUE, 44, _LIP, _BLUE.darkened(0.4)))
	add_child(_bar)
	_bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_bar.offset_top = -_BAR
	# A bright line along the top edge, as on the buttons.
	var shine := Panel.new()
	shine.mouse_filter = MOUSE_FILTER_IGNORE
	shine.add_theme_stylebox_override("panel", PanelPaint.box(_GLOSS, 4))
	_bar.add_child(shine)
	shine.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	shine.offset_left = 38
	shine.offset_right = -38
	shine.offset_top = 6
	shine.offset_bottom = 12
	# The dots stay in one place, whoever is speaking.
	_bar.add_child(_dots)
	_dots.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_dots.offset_left = 450
	_dots.offset_right = -230
	_dots.offset_bottom = -_LIP
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	_bar.add_child(row)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.offset_left = 22
	row.offset_right = -14
	row.offset_top = 15
	row.offset_bottom = -_LIP - 3
	_plate.theme_type_variation = &"LoudLabel"
	_plate.add_theme_font_size_override("font_size", 42)
	_plate.add_theme_constant_override("outline_size", 0)
	_plate.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(_plate)
	var space := Control.new()
	space.mouse_filter = MOUSE_FILTER_IGNORE
	space.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(space)
	_skip.is_back = true
	_skip.theme_type_variation = &"HudButton"
	_skip.custom_minimum_size.x = 206
	_skip.pressed.connect(close)
	row.add_child(_skip)


## Sits on the top edge of this area, where no bubble reaches.
func _build_heading() -> void:
	var box: StyleBoxFlat = PanelPaint.box(_BLUE, int(_HEADING / 2.0), 7, _BLUE.darkened(0.4)).duplicate()
	box.content_margin_left = 34
	box.content_margin_right = 34
	box.content_margin_bottom = 7
	_heading.add_theme_stylebox_override("normal", box)
	_heading.add_theme_font_size_override("font_size", 44)
	_heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_heading.mouse_filter = MOUSE_FILTER_IGNORE
	_heading.custom_minimum_size.y = _HEADING
	add_child(_heading)
	_heading.set_anchors_and_offsets_preset(PRESET_CENTER_TOP)
	_heading.grow_horizontal = GROW_DIRECTION_BOTH
	_heading.offset_top = -_HEADING * 0.6
	_heading.offset_bottom = _HEADING * 0.4


func _build_arrow() -> void:
	_more.mouse_filter = MOUSE_FILTER_IGNORE
	_more.size = Vector2(_CHIP, _CHIP)
	_more.add_theme_stylebox_override("panel", PanelPaint.box(_GREEN, int(_CHIP / 2.0), 8, _GREEN.darkened(0.35)))
	add_child(_more)
	var arrow := TextureRect.new()
	arrow.texture = _ARROW
	arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arrow.mouse_filter = MOUSE_FILTER_IGNORE
	arrow.self_modulate = _INK
	_more.add_child(arrow)
	arrow.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 16)
	arrow.offset_bottom = -22
	arrow.offset_top = 10
