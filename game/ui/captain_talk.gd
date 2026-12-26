class_name CaptainTalk
extends Control
## One of the crew pops up at the bottom left of this area with a speech bubble beside them.
## It is Captain Chuckaway unless someone else is named.

const NAMES: Dictionary[StringName, String] = {
	&"captain": "Captain Chuckaway", &"pip": "Pip", &"clause": "Clause",
}
const MOODS: Dictionary[StringName, Array] = {
	&"captain": [&"proud", &"smug", &"sheepish"],
	&"pip": [&"tired", &"amused", &"alarmed"],
	&"clause": [&"blank", &"suspicious", &"delighted"],
}
## The colour of each one's clothes, dark enough to read on the bubble.
const COLOURS: Dictionary[StringName, Color] = {
	&"captain": Color("c42a45"), &"pip": Color("b85a00"), &"clause": Color("6a3fc4"),
}
const _CAPTAIN: Dictionary[StringName, Texture2D] = {
	&"proud": preload("res://game/ui/captain/proud.png"),
	&"smug": preload("res://game/ui/captain/smug.png"),
	&"sheepish": preload("res://game/ui/captain/sheepish.png"),
}
const _INK := Color("131a33")
const _PAPER := Color("fffaf0")
const _LINE: float = 9.0
## The bubble's tail points at the speaker's mouth, this far down the picture.
const _MOUTH: float = 0.62
## Room for the tail, however short the words are.
const _LEAST_TALL: float = 150.0
const _POP: float = 0.45

@export var who: StringName = &"captain"
@export var mood: StringName = &"proud"
@export_multiline var words: String = ""
@export var font_size: int = 40
## How far the speaker stands down behind whatever is below this area.
@export var sink: float = 0.0

var _face := TextureRect.new()
var _bubble := PanelContainer.new()
## Only shown when there is no portrait.
var _name := Label.new()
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
	_name.theme_type_variation = &"LoudLabel"
	_name.add_theme_constant_override("outline_size", 0)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lines := VBoxContainer.new()
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_child(_name)
	lines.add_child(_words)
	_bubble.add_child(lines)
	_bubble.custom_minimum_size.y = _LEAST_TALL
	_tail.draw.connect(_draw_tail)
	for part: Control in [_face, _bubble, _tail]:
		add_child(part)
	for part: Control in [_face, _bubble, _tail, lines, _name, _words]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
	_dress()
	resized.connect(_arrange)
	_bubble.minimum_size_changed.connect(_arrange)
	_arrange()


## The portrait of one of the crew, or null if there is none yet.
static func find_face(of: StringName, in_mood: StringName) -> Texture2D:
	if of == &"captain":
		return _CAPTAIN.get(in_mood)
	var path: String = "res://game/ui/%s/%s.webp" % [of, in_mood]
	return load(path) if ResourceLoader.exists(path) else null


## Every portrait of one of the crew. Keep these to stop the game loading them while it is being played.
static func faces_of(of: StringName) -> Array[Texture2D]:
	var faces: Array[Texture2D] = []
	for in_mood: StringName in MOODS.get(of, []):
		var face: Texture2D = find_face(of, in_mood)
		if face != null:
			faces.append(face)
	return faces


## Says something new after a wait.
func say(new_words: String, new_mood: StringName, wait: float, new_who: StringName = &"captain") -> void:
	set_talk(new_words, new_mood, new_who)
	pop_up(wait)


func set_talk(new_words: String, new_mood: StringName, new_who: StringName = &"captain") -> void:
	who = new_who
	words = new_words
	mood = new_mood
	_dress()
	_arrange()


func has_face() -> bool:
	return _face.texture != null


## Where the bubble is within this area once it is fully open.
func bubble_place() -> Rect2:
	return Rect2(_bubble.position, _bubble.size)


## The speaker springs up from below, and then the bubble opens.
func pop_up(wait: float, speed: float = 1.0) -> void:
	if _entry != null:
		_entry.kill()
	show()
	_face.modulate.a = 0.0
	_bubble.scale = Vector2.ZERO
	_tail.scale = Vector2.ZERO
	_bounce = 1.0
	_entry = create_tween().set_speed_scale(speed)
	_entry.tween_interval(wait)
	if has_face():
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


## The top of the speaker's portrait, on the screen.
func top() -> float:
	return global_position.y


func _process(delta: float) -> void:
	_age += delta
	# A slow, self-satisfied sway.
	_face.position.y = _bounce * size.y + sink
	_face.rotation = sin(_age * 1.7) * 0.022
	_face.scale = Vector2(1.0 - sin(_age * 3.4) * 0.006, 1.0 + sin(_age * 3.4) * 0.01)


func _dress() -> void:
	_face.texture = find_face(who, mood)
	_face.visible = has_face()
	_tail.visible = has_face()
	_name.visible = not has_face()
	_name.text = NAMES.get(who, String(who).capitalize())
	_name.add_theme_font_size_override("font_size", font_size)
	_name.add_theme_color_override("font_color", COLOURS.get(who, _INK))
	# An invisible mark after each hyphen stops a word like "clear-out" being split over two lines.
	_words.text = words.replace("-", "-\u2060")
	_words.add_theme_font_size_override("font_size", font_size)


func _arrange() -> void:
	_face.size = Vector2(size.y, size.y)
	_face.pivot_offset = Vector2(size.y / 2.0, size.y)
	var left: float = size.y * 0.97 if has_face() else 0.0
	var wide: float = size.x - left
	_words.custom_minimum_size.x = floorf(maxf(wide - 68.0, 10.0))
	_bubble.size = Vector2(wide, 0)
	_bubble.position = Vector2(left, maxf(size.y * _MOUTH - maxf(_bubble.size.y * 0.5, _bubble.size.y - 110.0), 0.0))
	var mouth := Vector2(left, size.y * _MOUTH)
	_bubble.pivot_offset = mouth - _bubble.position if has_face() else _bubble.size / 2.0
	_tail.position = mouth
	_tail.queue_redraw()


func _draw_tail() -> void:
	var tip := Vector2(-52, 16)
	var top_end := Vector2(_LINE * 0.6, -34)
	var low_end := Vector2(_LINE * 0.6, 22)
	_tail.draw_colored_polygon(PackedVector2Array([top_end + Vector2(6, 0), tip, low_end + Vector2(6, 0)]), _PAPER)
	_tail.draw_polyline(PackedVector2Array([top_end, tip, low_end]), _INK, _LINE, true)
	_tail.draw_circle(tip, _LINE / 2.0, _INK, true, -1.0, true)
