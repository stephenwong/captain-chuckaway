class_name CaptainTalk
extends Control
## Captain Chuckaway pops up at the bottom left of this area with a speech bubble beside them.

const _FACES: Dictionary[StringName, Texture2D] = {
	&"proud": preload("res://game/ui/captain/proud.png"),
	&"smug": preload("res://game/ui/captain/smug.png"),
	&"sheepish": preload("res://game/ui/captain/sheepish.png"),
}
const _INK := Color("131a33")
const _PAPER := Color("fffaf0")
const _LINE: float = 9.0
## The bubble's tail points at the captain's mouth, this far down the picture.
const _MOUTH: float = 0.62
const _POP: float = 0.45

@export var mood: StringName = &"proud"
@export_multiline var words: String = ""
@export var font_size: int = 40
## How far the captain stands down behind whatever is below this area.
@export var sink: float = 0.0

var _face := TextureRect.new()
var _bubble := PanelContainer.new()
var _words := Label.new()
var _tail := Control.new()
var _age: float = 0.0
var _bounce: float = 0.0
var _entry: Tween


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_face.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var paper := StyleBoxFlat.new()
	paper.bg_color = _PAPER
	paper.set_corner_radius_all(44)
	paper.set_border_width_all(int(_LINE))
	paper.border_color = _INK
	paper.anti_aliasing_size = 1.5
	paper.set_content_margin_all(34)
	paper.content_margin_top = 26
	paper.content_margin_bottom = 26
	_bubble.add_theme_stylebox_override("panel", paper)
	_words.theme_type_variation = &"DarkLabel"
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bubble.add_child(_words)
	_tail.draw.connect(_draw_tail)
	for part: Control in [_face, _bubble, _tail]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(part)
	_words.mouse_filter = MOUSE_FILTER_IGNORE
	_dress()
	resized.connect(_arrange)
	_bubble.minimum_size_changed.connect(_arrange)
	_arrange()


## Says something new after a wait.
func say(new_words: String, new_mood: StringName, wait: float) -> void:
	set_talk(new_words, new_mood)
	pop_up(wait)


func set_talk(new_words: String, new_mood: StringName) -> void:
	words = new_words
	mood = new_mood
	_dress()
	_arrange()


## The captain springs up from below, and then the bubble opens.
func pop_up(wait: float) -> void:
	if _entry != null:
		_entry.kill()
	show()
	_face.modulate.a = 0.0
	_bubble.scale = Vector2.ZERO
	_tail.scale = Vector2.ZERO
	_bounce = 1.0
	_entry = create_tween()
	_entry.tween_interval(wait)
	_entry.tween_callback(_face.set_modulate.bind(Color.WHITE))
	_entry.tween_property(self, "_bounce", 0.0, _POP).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_open_bubble()


## Carries on talking: only the bubble opens again.
func go_on() -> void:
	if _entry != null:
		_entry.kill()
	_bounce = 0.0
	_face.modulate.a = 1.0
	_bubble.scale = Vector2.ONE * 0.6
	_tail.scale = Vector2.ONE * 0.6
	_entry = create_tween()
	_open_bubble()


func _open_bubble() -> void:
	_entry.tween_property(_bubble, "scale", Vector2.ONE, _POP).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_entry.parallel().tween_property(_tail, "scale", Vector2.ONE, _POP) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## The top of the captain's cap, on the screen.
func top() -> float:
	return global_position.y


func _process(delta: float) -> void:
	_age += delta
	# A slow, self-satisfied sway.
	_face.position.y = _bounce * size.y + sink
	_face.rotation = sin(_age * 1.7) * 0.022
	_face.scale = Vector2(1.0 - sin(_age * 3.4) * 0.006, 1.0 + sin(_age * 3.4) * 0.01)


func _dress() -> void:
	_face.texture = _FACES[mood]
	_words.text = words
	_words.add_theme_font_size_override("font_size", font_size)


func _arrange() -> void:
	_face.size = Vector2(size.y, size.y)
	_face.pivot_offset = Vector2(size.y / 2.0, size.y)
	var left: float = size.y * 0.97
	var wide: float = size.x - left
	_words.custom_minimum_size.x = maxf(wide - 68.0, 10.0)
	_bubble.size = Vector2(wide, 0)
	_bubble.position = Vector2(left, maxf(size.y * _MOUTH - maxf(_bubble.size.y * 0.5, _bubble.size.y - 110.0), 0.0))
	var mouth := Vector2(left, size.y * _MOUTH)
	_bubble.pivot_offset = mouth - _bubble.position
	_tail.position = mouth
	_tail.queue_redraw()


func _draw_tail() -> void:
	var tip := Vector2(-52, 16)
	var top_end := Vector2(_LINE * 0.6, -34)
	var low_end := Vector2(_LINE * 0.6, 22)
	_tail.draw_colored_polygon(PackedVector2Array([top_end + Vector2(6, 0), tip, low_end + Vector2(6, 0)]), _PAPER)
	_tail.draw_polyline(PackedVector2Array([top_end, tip, low_end]), _INK, _LINE, true)
	_tail.draw_circle(tip, _LINE / 2.0, _INK, true, -1.0, true)
