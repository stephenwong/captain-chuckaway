class_name Effects
extends Node3D
## Sound, vibration, shake, light and sparks. Never decides the rules.

const _CORE_COLOUR := Color("ffe08a")

static var shake_on: bool = true
static var vibration_on: bool = true

## Swapped out in tests. Takes milliseconds.
var vibrate: Callable = func(milliseconds: int) -> void: Input.vibrate_handheld(milliseconds)

var _boom := AudioStreamPlayer.new()
var _chime := AudioStreamPlayer.new()

@onready var _camera: ViewCamera = %Camera


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_boom)
	add_child(_chime)


## An unlit colour. Set through to draw it in front of everything, so buried things still show.
static func glow(colour: Color, through: bool = false) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = colour
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.no_depth_test = through
	paint.render_priority = 1 if through else 0
	if colour.a < 1.0:
		paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return paint


## The sound starts with the swell, before the collapse itself.
func implosion_started(chain: int) -> void:
	_play(_boom, preload("res://game/sounds/implode.wav"), minf(1.0 + 0.09 * (chain - 1), 1.7))


func implosion_finished(biggest: int, chain: int) -> void:
	var force: float = minf(0.4 + 0.08 * biggest + 0.15 * chain, 1.6)
	_shake(0.16 * force)
	if shake_on:
		_camera.kick(1.6 * force)
	_buzz(int(minf(60.0 + 110.0 * force, 260.0)))
	if chain > 1:
		_play(_chime, preload("res://game/sounds/chain.wav"), minf(1.0 + 0.15 * (chain - 2), 2.0))


func pile_shaken() -> void:
	_shake(0.2)
	_buzz(120)
	_play(_boom, preload("res://game/sounds/crush.wav"), 0.8)


func rescue_made() -> void:
	_buzz(80)
	_play(_chime, preload("res://game/sounds/chain.wav"), 0.8)


func core_dropped() -> void:
	_camera.kick(0.0)
	_buzz(60)


func core_exploded(at: Vector3) -> void:
	blast(at, _CORE_COLOUR, 14)
	_shake(0.35)
	_buzz(400)
	_play(_chime, preload("res://game/sounds/win.wav"), 1.0)


## A dark centre with a bright shell collapses, then a ring, sparks and light burst out.
func blast(at: Vector3, colour: Color, size: int) -> void:
	var width: float = 1.4 + size * 0.22
	_grow(_add_ball(at, Color(colour.lightened(0.5), 0.6)), width, 0.05, 0.2)
	_grow(_add_ball(at, Color(0.02, 0.02, 0.04, 0.95)), 0.1, minf(width * 0.5, 1.6), 0.1, true)
	_add_ring(at, colour, width)
	_add_light(at, colour, width)
	_add_sparks(at, colour, mini(8 + size * 3, 45))


func _play(player: AudioStreamPlayer, sound: AudioStream, pitch: float) -> void:
	player.stream = sound
	player.pitch_scale = pitch
	player.play()


func _shake(amount: float) -> void:
	if shake_on:
		_camera.shake(amount)


func _buzz(milliseconds: int) -> void:
	if vibration_on:
		vibrate.call(milliseconds)


func _add_ball(at: Vector3, colour: Color) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radial_segments = 24
	ball.rings = 12
	ball.material = glow(colour, true)
	var model := MeshInstance3D.new()
	model.mesh = ball
	model.position = at
	add_child(model)
	return model


func _grow(model: MeshInstance3D, from: float, to: float, time: float, then_shrink: bool = false) -> void:
	model.scale = Vector3.ONE * from
	var change: Tween = model.create_tween()
	change.tween_property(model, "scale", Vector3.ONE * to, time) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	if then_shrink:
		change.tween_property(model, "scale", Vector3.ONE * 0.02, 0.14).set_ease(Tween.EASE_IN)
	change.tween_callback(model.queue_free)


func _add_ring(at: Vector3, colour: Color, width: float) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.44
	ring.outer_radius = 0.5
	ring.rings = 32
	ring.ring_segments = 6
	ring.material = glow(Color(colour.lightened(0.6), 0.9), true)
	var model := MeshInstance3D.new()
	model.mesh = ring
	model.transform = Transform3D(Basis(Vector3.RIGHT, 0.35).scaled(Vector3.ONE * 0.2), at)
	add_child(model)
	var spread: Tween = model.create_tween()
	spread.tween_interval(0.12)
	spread.tween_property(model, "scale", Vector3.ONE * width * 2.2, 0.35) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	spread.parallel().tween_property(ring.material, "albedo_color:a", 0.0, 0.35)
	spread.tween_callback(model.queue_free)


func _add_light(at: Vector3, colour: Color, width: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = colour.lightened(0.3)
	light.omni_range = 3.0 + width
	light.light_energy = 9.0
	light.position = at
	add_child(light)
	var dim: Tween = light.create_tween()
	dim.tween_property(light, "light_energy", 0.0, 0.4)
	dim.tween_callback(light.queue_free)


func _add_sparks(at: Vector3, colour: Color, amount: int) -> void:
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.11
	bit.material = glow(Color(colour.lightened(0.35), 0.95), true)
	var burst := CPUParticles3D.new()
	burst.mesh = bit
	burst.position = at
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.amount = amount
	burst.lifetime = 0.65
	burst.spread = 180.0
	burst.initial_velocity_min = 3.0
	burst.initial_velocity_max = 8.0
	burst.scale_amount_min = 0.4
	burst.finished.connect(burst.queue_free)
	add_child(burst)
	burst.emitting = true
