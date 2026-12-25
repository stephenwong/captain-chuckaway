class_name ResultStar
extends VBoxContainer
## One big star on the results card, or its empty place, with the name of its goal below.

signal landed(at: Vector2)

@export var words: String = ""
@export var star_size: float = 230.0

var _is_earned: bool = false

@onready var _socket: TextureRect = $Place/Socket
@onready var _star: TextureRect = $Place/Socket/Star
@onready var _words: Label = $Words


func _ready() -> void:
	($Place as Control).custom_minimum_size.y = 280.0
	_socket.size = Vector2.ONE * star_size
	_star.size = _socket.size
	_socket.pivot_offset = _socket.size / 2.0
	_star.pivot_offset = _star.size / 2.0
	_words.text = words
	_star.hide()
	resized.connect(_place)
	_place()


func set_words(new_words: String) -> void:
	words = new_words
	_words.text = new_words


## The star flies in from in front of the screen and slams into its place.
func slam(delay: float) -> void:
	_is_earned = true
	_star.show()
	_star.modulate.a = 0.0
	_star.scale = Vector2.ONE * 3.0
	var fly: Tween = create_tween()
	fly.tween_interval(delay)
	fly.tween_property(_star, "scale", Vector2.ONE * 0.92, 0.26).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	fly.parallel().tween_property(_star, "modulate:a", 1.0, 0.12)
	fly.parallel().tween_property(_star, "rotation", 0.0, 0.26).from(-1.2)
	fly.tween_callback(_land)


## Dims a goal that was missed.
func miss() -> void:
	_words.modulate.a = 0.7


func _land() -> void:
	landed.emit(_socket.global_position + _socket.size / 2.0)
	var settle: Tween = create_tween().set_parallel()
	settle.tween_property(_star, "scale", Vector2.ONE, 0.5).from(Vector2(1.28, 0.82)) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	settle.tween_property(_star, "modulate", Color.WHITE, 0.3).from(Color(2.2, 2.2, 2.2))
	settle.chain().tween_callback(_twinkle)


## A small lazy sway, so the finished card is never quite still.
func _twinkle() -> void:
	var sway: Tween = create_tween().set_loops()
	sway.tween_property(_star, "rotation", 0.05, 1.1).set_trans(Tween.TRANS_SINE)
	sway.tween_property(_star, "rotation", -0.05, 1.1).set_trans(Tween.TRANS_SINE)


func _place() -> void:
	_socket.position = Vector2((size.x - star_size) / 2.0, (280.0 - star_size) / 2.0)
