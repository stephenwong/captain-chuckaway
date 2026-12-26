class_name Banner
extends Control
## Big bouncy words over the pile, for things that are easy to miss.

const _STAY: float = 1.3
const _FADE: float = 0.35

var _fade: Tween
var _bounce: Tween

@onready var _title: PopText = %BannerTitle
@onready var _reason: Label = %BannerReason
@onready var _pill: PanelContainer = %BannerPill
@onready var _splat: TextureRect = %BannerSplat


func _ready() -> void:
	_pill.resized.connect(func() -> void: _pill.pivot_offset = _pill.size / 2.0)


## Splat is the colour of the burst behind the words.
func pop(title: String, reason: String, title_size: int, colour: Color, splat: Color) -> void:
	_title.colour = colour
	_title.pop(title, title_size)
	_reason.text = reason
	_pill.visible = reason != ""
	_splat.modulate = splat
	modulate.a = 1.0
	pivot_offset = Vector2(size.x / 2.0, 130.0)
	for tween: Tween in [_fade, _bounce]:
		if tween != null:
			tween.kill()
	scale = Vector2.ONE
	_splat.pivot_offset = _splat.size / 2.0
	# Its bounce starts a little late, and it must not be seen until then.
	_pill.scale = Vector2.ZERO
	_bounce = create_tween().set_ignore_time_scale().set_parallel()
	_bounce.tween_property(_splat, "scale", Vector2.ONE, 0.45).from(Vector2.ONE * 0.2) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_bounce.tween_property(_splat, "rotation", -0.04, 0.45).from(0.5) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	_bounce.tween_property(_pill, "scale", Vector2.ONE, 0.3).from(Vector2.ZERO).set_delay(0.18) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_fade = create_tween()
	_fade.tween_property(self, "modulate:a", 0.0, _FADE).set_delay(_STAY)
	_fade.parallel().tween_property(self, "scale", Vector2.ONE * 1.12, _FADE).set_delay(_STAY)


func clear() -> void:
	if _fade != null:
		_fade.kill()
	modulate.a = 0.0
