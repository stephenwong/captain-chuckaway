class_name PanelSheet
extends Control
## A paper card that springs in over whatever is behind it. Every menu is built on one.

signal closed

const INK := Color("131a33")
const PAPER := Color("fff4df")
## A shade darker than the card, for things set into it.
const WELL := Color("f1dfbd")

const _THEME: Theme = preload("res://game/ui/theme/theme.tres")
const _DIM: Shader = preload("res://game/ui/menus/panel_dim.gdshader")
const _CROSS: Texture2D = preload("res://game/ui/icons/panel_icon_cross.svg")
const _WIDTH: float = 960.0
const _EDGE: int = 36
## How far the title plate stands above the card.
const _PLATE_RISE: int = 74

var _dim := ColorRect.new()
var _area := MarginContainer.new()
var _sheet := MarginContainer.new()
## The contents of the card. Each thing in it slides in after the one above.
var _rows := VBoxContainer.new()
var _spring: Tween
var _is_open: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = _THEME
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_frame()
	_build()
	get_viewport().size_changed.connect(_avoid_notches)
	_avoid_notches()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_open():
		_go_back()
	elif what == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		# It may have been hidden without being closed first.
		_is_open = false


func is_open() -> bool:
	return _is_open


func open() -> void:
	if is_open():
		return
	_is_open = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_prepare()
	_wind_up()
	show()
	# Drawing a menu for the first time holds the game up. Moving only after that keeps it smooth.
	for frame: int in 2:
		await get_tree().process_frame
	if is_open():
		_spring_in()


func close() -> void:
	if not is_open():
		return
	_is_open = false
	# Touches go straight to whatever is behind while the card flies off.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spring_out()
	closed.emit()


## Fills the card, once.
func _build() -> void:
	pass


## Brings the card up to date each time it opens.
func _prepare() -> void:
	pass


## The words on the plate at the top.
func _title() -> String:
	return ""


## The phone's back button.
func _go_back() -> void:
	Sound.ui_back()
	close()


## Everything that slides in one after the other.
func _entering() -> Array[Control]:
	var found: Array[Control] = []
	found.assign(_rows.get_children().filter(func(row: Control) -> bool: return row.visible))
	return found


## True for a card that uses the full height of the screen.
func _is_tall() -> bool:
	return false


func _build_frame() -> void:
	_dim.material = ShaderMaterial.new()
	(_dim.material as ShaderMaterial).shader = _DIM
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.gui_input.connect(_on_outside)
	add_child(_dim)
	_area.set_anchors_preset(Control.PRESET_FULL_RECT)
	_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_area)
	_sheet.custom_minimum_size.x = _WIDTH
	_sheet.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_sheet.size_flags_vertical = Control.SIZE_FILL if _is_tall() else Control.SIZE_SHRINK_CENTER
	_sheet.offset_transform_enabled = true
	_area.add_child(_sheet)
	_sheet.add_child(_make_card())
	_sheet.add_child(_make_plate())
	_sheet.add_child(_make_cross())


func _make_card() -> Control:
	var drop := MarginContainer.new()
	drop.add_theme_constant_override("margin_top", _PLATE_RISE)
	drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card := PanelContainer.new()
	var paper: StyleBoxFlat = _THEME.get_stylebox("panel", "PaperPanel").duplicate()
	paper.set_corner_radius_all(72)
	paper.border_width_bottom = 20
	paper.content_margin_left = 48
	paper.content_margin_right = 48
	paper.content_margin_top = 112
	paper.content_margin_bottom = 68
	paper.shadow_color = Color(0.02, 0.03, 0.09, 0.5)
	paper.shadow_size = 40
	paper.shadow_offset = Vector2(0, 26)
	card.add_theme_stylebox_override("panel", paper)
	_rows.add_theme_constant_override("separation", 26)
	card.add_child(_rows)
	drop.add_child(card)
	return drop


func _make_plate() -> Control:
	var plate := PanelContainer.new()
	var paint := StyleBoxFlat.new()
	paint.bg_color = Color("ff6b81")
	paint.border_color = Color("c43d5c")
	paint.border_width_bottom = 16
	paint.set_corner_radius_all(52)
	paint.corner_detail = 14
	paint.content_margin_left = 72
	paint.content_margin_right = 72
	paint.content_margin_top = 14
	paint.content_margin_bottom = 26
	paint.shadow_color = Color(0.1, 0.05, 0.1, 0.28)
	paint.shadow_size = 14
	paint.shadow_offset = Vector2(0, 12)
	plate.add_theme_stylebox_override("panel", paint)
	plate.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var words := Label.new()
	words.theme_type_variation = &"LoudLabel"
	words.add_theme_font_size_override("font_size", 88)
	words.add_theme_color_override("font_outline_color", Color("8f2745"))
	words.add_theme_constant_override("outline_size", 18)
	words.text = _title()
	plate.add_child(words)
	return plate


func _make_cross() -> Control:
	var cross := ToyButton.new()
	cross.is_back = true
	cross.icon = _CROSS
	cross.expand_icon = true
	cross.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cross.custom_minimum_size = Vector2(118, 118)
	cross.size_flags_horizontal = Control.SIZE_SHRINK_END
	cross.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for state: String in ["normal", "hover", "pressed"]:
		var paint: StyleBoxFlat = _THEME.get_stylebox(state, "Button").duplicate()
		paint.set_content_margin_all(18)
		paint.content_margin_bottom = 32
		cross.add_theme_stylebox_override(state, paint)
	cross.pressed.connect(close)
	return cross


func _on_outside(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.pressed and is_open():
		_go_back()


## Puts everything where it springs in from, out of sight.
func _wind_up() -> void:
	if _spring != null:
		_spring.kill()
	_set_dim(0.0)
	_sheet.modulate.a = 0.0
	_sheet.offset_transform_scale = Vector2.ONE * 0.8
	_sheet.offset_transform_position = Vector2(0, 160)
	for row: Control in _entering():
		row.offset_transform_enabled = true
		row.offset_transform_position = Vector2(0, 90)
		row.modulate.a = 0.0


func _spring_in() -> void:
	_restart_spring()
	_spring.tween_method(_set_dim, 0.0, 1.0, 0.25)
	_spring.tween_property(_sheet, "modulate:a", 1.0, 0.12)
	for part: String in ["offset_transform_scale", "offset_transform_position"]:
		var rest: Vector2 = Vector2.ONE if part.ends_with("scale") else Vector2.ZERO
		_spring.tween_property(_sheet, part, rest, 0.42) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	var wait: float = 0.08
	for row: Control in _entering():
		_spring.tween_property(row, "modulate:a", 1.0, 0.16).set_delay(wait)
		_spring.tween_property(row, "offset_transform_position", Vector2.ZERO, 0.38).set_delay(wait) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		wait += 0.045


func _spring_out() -> void:
	_restart_spring()
	_spring.tween_method(_set_dim, 1.0, 0.0, 0.2)
	_spring.tween_property(_sheet, "modulate:a", 0.0, 0.17)
	_spring.tween_property(_sheet, "offset_transform_scale", Vector2.ONE * 0.86, 0.18) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	_spring.tween_property(_sheet, "offset_transform_position", Vector2(0, 130), 0.18) \
		.set_ease(Tween.EASE_IN)
	_spring.chain().tween_callback(hide)


func _restart_spring() -> void:
	if _spring != null:
		_spring.kill()
	_spring = create_tween().set_ignore_time_scale().set_parallel()


func _set_dim(amount: float) -> void:
	(_dim.material as ShaderMaterial).set_shader_parameter("amount", amount)


## Keeps the card clear of the camera hole and the rounded corners.
func _avoid_notches() -> void:
	var top: float = 0.0
	var bottom: float = 0.0
	if OS.has_feature("mobile"):
		var safe: Rect2i = DisplayServer.get_display_safe_area()
		var window: Vector2i = DisplayServer.window_get_size()
		var to_canvas: float = get_viewport_rect().size.x / window.x
		top = safe.position.y * to_canvas
		bottom = (window.y - safe.end.y) * to_canvas
	_area.add_theme_constant_override("margin_top", _EDGE + int(top))
	_area.add_theme_constant_override("margin_bottom", _EDGE + int(bottom))
