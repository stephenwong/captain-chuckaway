class_name GroupPill
extends PanelContainer
## Says what is under the finger, such as "6 crates". Big groups are bigger and hotter.

const _BIG: int = 6
const _HUGE: int = 10
const _PICTURES: Dictionary[String, Texture2D] = {
	"crate": preload("res://game/ui/icons/hud_icon_crate.svg"),
	"toilet": preload("res://game/ui/icons/hud_icon_toilet.svg"),
	"helmet": preload("res://game/ui/icons/hud_icon_helmet.svg"),
	"rocket": preload("res://game/ui/icons/hud_icon_rocket.svg"),
	"sofa": preload("res://game/ui/icons/hud_icon_sofa.svg"),
}

var _pop: Tween

@onready var _picture: TextureRect = $Row/Picture
@onready var _count: Label = $Row/Count
@onready var _words: Label = $Row/Words


func _ready() -> void:
	resized.connect(func() -> void: pivot_offset = size / 2.0)
	hide()


func show_group(count: int, kind: String) -> void:
	if _pop != null:
		_pop.kill()
	_pop = create_tween().set_ignore_time_scale()
	if count <= 0:
		_pop.tween_property(self, "scale", Vector2.ZERO, 0.1).set_ease(Tween.EASE_IN)
		_pop.tween_callback(hide)
		return
	_picture.texture = _PICTURES.get(kind)
	_count.text = str(count)
	_words.text = kind + "s"
	theme_type_variation = &"HotPanel" if count >= _BIG else &"HudPaper"
	var ink := Color("fff4df") if count >= _BIG else Color("131a33")
	for label: Label in [_count, _words]:
		label.add_theme_color_override("font_color", ink)
	var big: float = 1.2 if count >= _HUGE else 1.1 if count >= _BIG else 1.0
	show()
	reset_size()
	_pop.tween_property(self, "scale", Vector2.ONE * big, 0.3).from(Vector2.ONE * 0.4) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	if count >= _BIG:
		_pop.set_parallel()
		_pop.tween_property(self, "rotation", 0.0, 0.4).from(0.12) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
