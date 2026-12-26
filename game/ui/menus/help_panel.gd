class_name HelpPanel
extends PanelSheet
## Pip shows how to play in three acted-out steps. Swipe or press Next to go on.

const _STEPS: Array[String] = [
	"Tap 3 or more matching pieces that touch",
	"Pull the glowing core down through the hatch",
	"Bonus: pull the golden toilet into the beam",
]
## What the captain adds to each step if Pip has no portraits. The useful part comes first, then the bragging.
const _TALK: Array[String] = [
	"Glowing junk is ready.\nDull junk isn't. I threw\nit all in here myself!",
	"Hold a group to see which way it pulls. The arrow was my idea.",
	"Drag to look around\nfor it. And yes, that\ntoilet is mine.",
]
const _MOODS: Array[StringName] = [&"proud", &"smug", &"sheepish"]
const _NEXT: Texture2D = preload("res://game/ui/icons/panel_icon_next.svg")
## A finger has to move this far sideways to turn the page.
const _SWIPE: float = 110.0

var _page: int = 0
var _stage := PanelStage.new()
var _number := Label.new()
var _words := Label.new()
var _talk := CaptainTalk.new()
var _pip: Array[Texture2D] = CaptainTalk.faces_of(&"pip")
var _has_pip: bool = not _pip.is_empty()
var _dots := PanelDots.new()
var _next := ToyButton.new()
var _touch_from := Vector2.INF
var _turn: Tween


func _title() -> String:
	return "How to play"


func _build() -> void:
	_stage.custom_minimum_size = Vector2(0, 660)
	_rows.add_child(_stage)
	# The toys stay until the card is out of sight.
	hidden.connect(_stage.stop)
	_rows.add_child(_make_step())
	_dots.setup(_STEPS.size())
	_rows.add_child(_dots)
	_talk.custom_minimum_size.y = 340
	_talk.font_size = 44
	# The button hides the cut-off edge of the picture.
	_talk.sink = 30.0
	_rows.add_child(_talk)
	_next.custom_minimum_size.y = 170
	_next.theme_type_variation = &"GoButton"
	_next.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_next.add_theme_constant_override("icon_max_width", 64)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		_next.add_theme_color_override("icon_%s_color" % state, INK)
	_next.add_theme_font_size_override("font_size", 76)
	_next.pressed.connect(_on_next)
	_rows.add_child(_next)


func _prepare() -> void:
	_show_page(0)
	_talk.pop_up(0.45)


func close() -> void:
	if not is_open():
		return
	# Whoever opened this may need to know that it was the first time, so it is marked as seen last.
	super()
	Settings.seen_help = true
	Settings.save()


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null or not is_open():
		return
	if touch.pressed:
		# Only swipes across the picture count, so they never mix with a press of the button.
		var is_on_stage: bool = _stage.get_global_rect().has_point(touch.position)
		_touch_from = touch.position if is_on_stage else Vector2.INF
	elif _touch_from != Vector2.INF:
		var moved: Vector2 = touch.position - _touch_from
		_touch_from = Vector2.INF
		if absf(moved.x) > _SWIPE and absf(moved.x) > absf(moved.y):
			_turn_page(-int(signf(moved.x)))


func _on_next() -> void:
	if _page == _STEPS.size() - 1:
		close()
	else:
		_turn_page(1)


## Way is 1 for the next page and -1 for the one before.
func _turn_page(way: int) -> void:
	var page: int = clampi(_page + way, 0, _STEPS.size() - 1)
	if page == _page:
		return
	_show_page(page)
	_talk.go_on()
	if _turn != null:
		_turn.kill()
	_turn = create_tween().set_ignore_time_scale().set_parallel()
	for part: Control in [_stage, _words.get_parent_control()]:
		part.offset_transform_position = Vector2(150.0 * way, 0)
		part.modulate.a = 0.0
		_turn.tween_property(part, "modulate:a", 1.0, 0.2)
		_turn.tween_property(part, "offset_transform_position", Vector2.ZERO, 0.4) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _show_page(page: int) -> void:
	_page = page
	_number.text = str(page + 1)
	_words.text = _STEPS[page]
	if _has_pip:
		var line: Dictionary = CrewLines.hint("help_%d" % (page + 1))
		_talk.set_talk(line.words, line.mood, line.who)
	else:
		_talk.set_talk(_TALK[page], _MOODS[page])
	_dots.show_page(page)
	_stage.play(page)
	var is_last: bool = page == _STEPS.size() - 1
	_next.text = "Got it!" if is_last else "Next"
	_next.icon = null if is_last else _NEXT


func _make_step() -> Control:
	var line := HBoxContainer.new()
	line.custom_minimum_size.y = 170
	line.add_theme_constant_override("separation", 32)
	_number.theme_type_variation = &"LoudLabel"
	_number.add_theme_font_size_override("font_size", 84)
	_number.add_theme_constant_override("outline_size", 0)
	_number.custom_minimum_size = Vector2(132, 132)
	_number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_number.add_theme_stylebox_override("normal", PanelPaint.box(Color("ff6b81"), 66, 12, Color("c43d5c")))
	line.add_child(_number)
	_words.theme_type_variation = &"DarkLabel"
	_words.add_theme_font_size_override("font_size", 56)
	_words.add_theme_constant_override("line_spacing", -4)
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(_words)
	return line
