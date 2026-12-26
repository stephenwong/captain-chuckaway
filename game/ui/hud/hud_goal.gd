class_name GoalRow
extends HBoxContainer
## One star to earn. It lights up when the goal is met and dims when it cannot be met any more.

enum Is { OPEN, MET, LOST }

const _LOOKS: Dictionary[Is, Texture2D] = {
	Is.OPEN: preload("res://game/ui/icons/hud_icon_socket.svg"),
	Is.MET: preload("res://game/ui/icons/hud_icon_star.svg"),
	Is.LOST: preload("res://game/ui/icons/hud_icon_lost.svg"),
}
const _COLOURS: Dictionary[Is, Color] = {
	Is.OPEN: Color("fff4df"), Is.MET: Color("ffd95a"), Is.LOST: Color("7f8bc0")
}

@export var words: String = "":
	set(value):
		words = value
		if is_node_ready():
			_words.text = value
## What the goal is about. It is set here, because changing the picture inside a copy of this
## scene is lost when the game is packed for the phone.
@export var picture: Texture2D

var state: Is = Is.OPEN

var _pop: Tween

@onready var _star: TextureRect = $Star
@onready var _words: Label = $Words
@onready var _picture: TextureRect = $Picture


func _ready() -> void:
	_words.text = words
	_picture.texture = picture
	_star.pivot_offset = _star.custom_minimum_size / 2.0


func mark(new_state: Is) -> void:
	if new_state == state:
		return
	state = new_state
	_star.texture = _LOOKS[state]
	_words.add_theme_color_override("font_color", _COLOURS[state])
	_picture.modulate.a = 0.4 if state == Is.LOST else 1.0
	if _pop != null:
		_pop.kill()
	_pop = create_tween().set_ignore_time_scale().set_parallel()
	var from: float = 2.6 if state == Is.MET else 1.4
	_pop.tween_property(_star, "scale", Vector2.ONE, 0.5).from(Vector2.ONE * from) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_pop.tween_property(_star, "rotation", 0.0, 0.5).from(-1.5 if state == Is.MET else 0.4) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## Where the star is on the screen, for sparks.
func star_centre() -> Vector2:
	return _star.global_position + _star.size / 2.0
