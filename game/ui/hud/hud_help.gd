class_name HelpHint
extends Control
## Shows a new player where to tap: a hand and a ring over a real group that can go off.

const _HAND: Texture2D = preload("res://game/ui/icons/hud_icon_hand.svg")
const _HAND_SIZE := Vector2(190, 190)
## Where the fingertip is in the picture, from 0 to 1.
const _FINGERTIP := Vector2(0.45, 0.1)
const _BEAT: float = 1.3
## How many pixels the fingertip keeps from the middle of the core and the golden toilet.
const _KEEP_OFF: float = 110.0

var _time: float = 0.0
var _at := Vector2.ZERO
var _is_ready: bool = false
var _is_leaving: bool = false
## The piece that the hand points at.
var _piece: JunkBody

@onready var _game: Game = owner as Game
@onready var _face: TextureRect = $HelpFace
@onready var _words: Label = $HelpPill/Words


func _ready() -> void:
	set_process(visible)


func start() -> void:
	_show_teacher(CaptainTalk.find_face(&"pip", CrewLines.hint(&"hint_tap").mood))
	modulate.a = 0.0
	show()
	set_process(true)
	create_tween().tween_property(self, "modulate:a", 1.0, 0.4).set_delay(0.6)


## Pip teaches. Until she has a portrait, the captain says his own words.
func _show_teacher(pip: Texture2D) -> void:
	if pip == null:
		return
	_face.texture = pip
	_words.text = CrewLines.hint(&"hint_tap").words


func finish() -> void:
	if not visible or _is_leaving:
		return
	_is_leaving = true
	var fade: Tween = create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.25)
	fade.tween_callback(hide)
	fade.tween_callback(set_process.bind(false))


func _process(delta: float) -> void:
	_time += delta
	var was_ready: bool = _is_ready
	_is_ready = _game != null and _game.state == Game.State.READY and not _game.groups.is_empty()
	if _is_ready and not _is_leaving:
		var to: Vector2 = _find_place()
		_at = to if not was_ready else _at.lerp(to, 1.0 - exp(-8.0 * delta))
	queue_redraw()


## Where a tap would set off the group that is easiest to see. Of equals, the one nearest the core.
func _find_place() -> Vector2:
	var camera: ViewCamera = _game.camera
	if _piece != null and is_instance_valid(_piece):
		var still: Vector2 = camera.unproject_position(_piece.global_position)
		if camera.piece_at(still) == _piece and _is_clear(still):
			return still
	var place: Vector2 = _at
	var most: float = 0.0
	for group: Array in _game.groups:
		var seen: Array[JunkBody] = _game.pile.pick(group).filter(func(body: JunkBody) -> bool:
			var at: Vector2 = camera.unproject_position(body.global_position)
			return camera.piece_at(at) == body and _is_clear(at))
		if seen.is_empty():
			continue
		var distance: float = seen[0].position.distance_to(_game.pile.core.position)
		var score: float = seen.size() + 1.0 / (1.0 + distance)
		if score > most:
			most = score
			_piece = seen[0]
			place = camera.unproject_position(_piece.global_position)
	return place


## The core and the golden toilet are drawn over the junk, so a finger there would seem to mean them.
func _is_clear(on_screen: Vector2) -> bool:
	for ball: Core in [_game.pile.core, _game.pile.treasure]:
		if ball != null and on_screen.distance_to(_game.camera.unproject_position(ball.position)) < _KEEP_OFF:
			return false
	return true


func _draw() -> void:
	if not _is_ready:
		return
	var beat: float = fposmod(_time, _BEAT) / _BEAT
	var press: float = pow(maxf(sin(beat * PI), 0.0), 3.0)
	for ring: int in 2:
		var t: float = fposmod(beat - 0.45 - ring * 0.18, 1.0)
		var fade: float = (1.0 - t) * (1.0 - t)
		draw_arc(_at, 30.0 + t * 130.0, 0.0, TAU, 48, Color(1, 1, 1, fade), 12.0 * fade + 2.0, true)
	var grow: float = 1.12 - press * 0.16
	var shift := Vector2(34, 46) * (1.0 - press)
	draw_set_transform(_at + shift, -0.25, Vector2.ONE * grow)
	draw_texture_rect(_HAND, Rect2(-_HAND_SIZE * _FINGERTIP, _HAND_SIZE), false)
	draw_set_transform(Vector2.ZERO)
