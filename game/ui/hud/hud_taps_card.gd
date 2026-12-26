class_name TapsCard
extends PanelContainer
## The big number of taps left. It flips when it changes and turns hot when it is nearly out.

const _URGENT: int = 2
const _INK := Color("131a33")
const _CREAM := Color("fff4df")

var _left: int = -1
var _flip: Tween
var _beat: Tween

@onready var _number: Label = %Taps
@onready var _words: Label = %TapsWords


func _ready() -> void:
	resized.connect(_centre)
	_centre()


func show_left(left: int) -> void:
	var was: int = _left
	_left = left
	if was < 0:
		_write()
		return
	if _flip != null:
		_flip.kill()
	_flip = create_tween().set_ignore_time_scale()
	_flip.tween_property(_number, "scale", Vector2(1.15, 0.0), 0.08).set_ease(Tween.EASE_IN)
	_flip.tween_callback(_write)
	_flip.tween_property(_number, "scale", Vector2.ONE, 0.4) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	_flip.parallel().tween_property(self, "scale", Vector2.ONE, 0.35) \
		.from(Vector2.ONE * 1.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_flip.parallel().tween_property(self, "rotation", 0.0, 0.35) \
		.from(-0.07).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _write() -> void:
	var is_urgent: bool = _left <= _URGENT
	_number.text = str(_left)
	_words.text = "tap left" if _left == 1 else "taps left"
	theme_type_variation = &"HotPanel" if is_urgent else &"HudPaper"
	for label: Label in [_number, _words]:
		label.add_theme_color_override("font_color", _CREAM if is_urgent else _INK)
	_set_beating(is_urgent and _left > 0)


## A heartbeat on the number, faster for the very last tap.
func _set_beating(is_on: bool) -> void:
	if _beat != null:
		_beat.kill()
		_beat = null
	if not is_on:
		return
	var pace: float = 0.32 if _left == 1 else 0.5
	_beat = create_tween().set_loops()
	_beat.tween_interval(0.5)
	_beat.tween_property(_number, "scale", Vector2.ONE * 1.14, pace * 0.4).set_ease(Tween.EASE_OUT)
	_beat.tween_property(_number, "scale", Vector2.ONE, pace).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)


func _centre() -> void:
	pivot_offset = size / 2.0
	_number.pivot_offset = _number.size / 2.0
