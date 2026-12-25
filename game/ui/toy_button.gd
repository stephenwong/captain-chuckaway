class_name ToyButton
extends Button
## A chunky button that sinks and squashes when pressed, with a click and a tiny buzz.

const _BUZZ: int = 12
## How much of the lip still shows while the button is held down.
const _LIP_LEFT: int = 4
const _GLOSS := Color(1, 1, 1, 0.3)

static var _shine: StyleBoxFlat

@export var is_back: bool = false

var _squash: Tween


func _ready() -> void:
	# The offset transform leaves scale and position free for other animations.
	offset_transform_enabled = true
	offset_transform_visual_only = true
	button_down.connect(_on_down)
	button_up.connect(_scale_to.bind(1.0, 0.35))
	pressed.connect(func() -> void: Sound.ui_back() if is_back else Sound.ui_tap())
	_make_press_sink()


## A bright line along the top edge, like light on plastic.
func _draw() -> void:
	var face := get_theme_stylebox("normal") as StyleBoxFlat
	if disabled or face == null or face.border_width_bottom == 0:
		return
	if _shine == null:
		_shine = StyleBoxFlat.new()
		_shine.bg_color = _GLOSS
		_shine.set_corner_radius_all(6)
	var inset: float = minf(face.corner_radius_top_left * 0.75, size.x * 0.24)
	var sunk: float = face.border_width_bottom - _LIP_LEFT if is_pressed() else 0.0
	draw_style_box(_shine, Rect2(inset, 9.0 + sunk, size.x - inset * 2.0, 8.0))


func _on_down() -> void:
	_scale_to(0.95, 0.06)
	buzz(_BUZZ)


static func buzz(milliseconds: int) -> void:
	if Settings.vibration_on:
		Input.vibrate_handheld(milliseconds)


## While held, the face of the button moves down onto its lip.
func _make_press_sink() -> void:
	var normal := get_theme_stylebox("normal") as StyleBoxFlat
	var held := get_theme_stylebox("pressed") as StyleBoxFlat
	if normal == null or held == null or held.border_width_bottom <= _LIP_LEFT:
		return
	# Leave a button alone if it already has its own pressed-in shape.
	if held.border_width_bottom != normal.border_width_bottom:
		return
	var sunk: StyleBoxFlat = held.duplicate()
	var drop: int = held.border_width_bottom - _LIP_LEFT
	sunk.border_width_bottom = _LIP_LEFT
	sunk.expand_margin_top = -drop
	sunk.content_margin_top += drop
	sunk.content_margin_bottom -= drop
	add_theme_stylebox_override("pressed", sunk)


func _scale_to(amount: float, time: float) -> void:
	if _squash != null:
		_squash.kill()
	_squash = create_tween().set_ignore_time_scale()
	_squash.tween_property(self, "offset_transform_scale", Vector2.ONE * amount, time) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK if amount == 1.0 else Tween.TRANS_QUAD)
