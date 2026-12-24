class_name Feedback
extends Node3D
## Sound, vibration, shake and particles. Listens to the game and never decides the rules.

## A layer this full would be crushed in a chain, so the glow marks layers worth setting off.
const NEARLY_FULL: float = TurnRules.CHAIN_POINT
const _HEAVY: float = 120.0
const _PLATE_COLOUR := Color("f2a03d")

static var shake_on: bool = true
static var vibration_on: bool = true

## Swapped out in tests. Takes milliseconds and a strength from 0 to 1.
var vibrate: Callable = Input.vibrate_handheld

var _landing := AudioStreamPlayer.new()
var _crush := AudioStreamPlayer.new()
var _chain := AudioStreamPlayer.new()
var _hum := AudioStreamPlayer.new()

@onready var _game: Game = get_parent()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_crush.stream = preload("res://game/sounds/crush.wav")
	_chain.stream = preload("res://game/sounds/chain.wav")
	var hum: AudioStreamWAV = preload("res://game/sounds/hum.wav")
	hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
	hum.loop_end = int(hum.get_length() * hum.mix_rate)
	_hum.stream = hum
	for player: AudioStreamPlayer in [_landing, _crush, _chain, _hum]:
		add_child(player)
	_game.landed.connect(on_landed)
	_game.measured.connect(on_measured)
	_game.crush_started.connect(on_crush_started)
	_game.crushed.connect(on_crushed)


func on_landed(type: JunkType, speed: float, at: Vector3) -> void:
	var weight: float = clampf(type.mass / _HEAVY, 0.2, 1.0)
	_landing.stream = type.landing_sound
	_landing.pitch_scale = lerpf(1.4, 0.8, weight)
	# A fall into an empty hold reaches about 11 m/s.
	_landing.volume_db = linear_to_db(clampf(speed / 11.0, 0.3, 1.0) * lerpf(0.5, 0.9, weight))
	_landing.play()
	_buzz(int(lerpf(15.0, 35.0, weight)), lerpf(0.3, 0.6, weight))
	_burst(at, Color(0.7, 0.72, 0.75, 0.6), 10, 0.09, 1.2)


func on_measured(fills: Array[float]) -> void:
	var fullest: float = fills.max()
	if fullest < NEARLY_FULL or fullest >= TurnRules.CRUSH_POINT:
		_hum.stop()
		return
	var closeness: float = inverse_lerp(NEARLY_FULL, TurnRules.CRUSH_POINT, fullest)
	_hum.volume_db = lerpf(-24.0, -14.0, closeness)
	_hum.pitch_scale = lerpf(0.9, 1.15, closeness)
	if not _hum.playing:
		_hum.play()


func is_humming() -> bool:
	return _hum.playing


func hum_sound() -> AudioStream:
	return _hum.stream


## Two plates slam together across each full layer during the pause before the crush.
func on_crush_started(layers: Array[int]) -> void:
	_hum.stop()
	for layer: int in layers:
		for side: float in [-1.0, 1.0]:
			var plate := MeshInstance3D.new()
			plate.mesh = _make_box(Vector3(0.15, Fill.LAYER_HEIGHT * 0.94, 3.96), _PLATE_COLOUR)
			var height: float = (layer + 0.5) * Fill.LAYER_HEIGHT
			plate.position = Vector3(side * 1.92, height, 0)
			add_child(plate)
			var slam: Tween = plate.create_tween()
			slam.tween_property(plate, "position:x", side * 0.08, Game.CRUSH_PAUSE) \
				.set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
			slam.tween_property(plate, "position:x", side * 1.92, 0.25)
			slam.tween_callback(plate.queue_free)


## Pieces are dictionaries holding the "at" and "colour" of each crushed object.
func on_crushed(_layers: Array[int], pieces: Array[Dictionary], chain: int) -> void:
	_crush.pitch_scale = minf(1.0 + 0.12 * (chain - 1), 1.8)
	_crush.play()
	if chain > 1:
		_chain.pitch_scale = minf(1.0 + 0.15 * (chain - 2), 2.0)
		_chain.play()
	_buzz(mini(90 + 50 * chain, 350), 1.0)
	if shake_on:
		_game.camera.shake(minf(0.1 + 0.06 * chain, 0.35))
	for piece: Dictionary in pieces:
		_burst(piece.at, piece.colour, 7, 0.13, 4.0)


func _buzz(milliseconds: int, strength: float) -> void:
	if vibration_on:
		vibrate.call(milliseconds, strength)


func _burst(at: Vector3, colour: Color, amount: int, size: float, speed: float) -> void:
	var burst := CPUParticles3D.new()
	burst.mesh = _make_box(Vector3.ONE * size, colour)
	burst.position = at
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = amount
	burst.lifetime = 0.7
	burst.direction = Vector3.UP
	burst.spread = 80.0
	burst.initial_velocity_min = speed * 0.5
	burst.initial_velocity_max = speed
	burst.scale_amount_min = 0.5
	burst.finished.connect(burst.queue_free)
	add_child(burst)
	burst.emitting = true


func _make_box(size: Vector3, colour: Color) -> BoxMesh:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	if colour.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	return mesh
