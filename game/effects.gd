class_name Effects
extends Node3D
## Vibration, shake, light and sparks, with the sound that goes with them. Never decides the rules.

const _CORE_COLOUR := Color("5fe9ff")
const _GOLD := Color("ffc533")
const _WATER := Color("3f8dff")
const _DUST := Color("c3c7ea")
## Junk has to land at least this hard to raise dust.
const _HARD_LANDING: float = 5.0
## The most blasts at once. More than this is only a blur.
const _MOST_BLASTS: int = 6
## Blasts at least this big stop time for a moment.
const _STUNNING: int = 8
const _STARS: Dictionary = {
	"speed": 8.0, "gravity": 6.0, "drag": 1.8, "spin": 8.0, "lift": 0.8, "size": 1.0, "glow": 0.7,
	"roughness": 0.25, "life": 1.25,
}

## Swapped out in tests. Takes milliseconds.
var vibrate: Callable = func(milliseconds: int) -> void: Input.vibrate_handheld(milliseconds)

var _kind: String = ""
var _chain: int = 1
## The kind of junk by its colour, because a blast is only told the colour.
var _kinds: Dictionary[Color, String] = {}
var _lens: FxLens
var _dust := FxDust.new()
## Blasts that are not in use, kept so that a tap never has to build one.
var _spare: Array[FxBlast] = []
var _spare_whirls: Array[FxWhirl] = []
var _is_slowed: bool = false

@onready var _camera: ViewCamera = %Camera


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_lens = FxLens.create(_camera)
	add_child(_lens)
	add_child(_dust)
	(%Implosion as Implosion).gathering.connect(_gather)
	prewarm()


func _exit_tree() -> void:
	_end_slow_motion()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for blast: FxBlast in _spare:
			blast.free()
		for whirl: FxWhirl in _spare_whirls:
			whirl.free()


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


## Draws every effect once, far too small to see, so that the first tap does not stutter.
func prewarm() -> void:
	_camera.add_child(FxWarmUp.new())


## The sound starts with the swell, before the collapse itself.
func implosion_started(kind: String, size: int, chain: int) -> void:
	_kind = kind
	_chain = chain
	Sound.swell(kind, size, chain)


func implosion_finished(biggest: int, chain: int) -> void:
	var force: float = minf(0.4 + 0.08 * biggest + 0.15 * chain, 1.6)
	_shake(0.1 * force)
	if Settings.shake_on:
		_camera.kick(1.3 * force)
	_buzz(int(minf(60.0 + 110.0 * force, 260.0)))
	Sound.collapse(_kind, biggest, chain)


func pile_shaken() -> void:
	_shake(0.2)
	_buzz(120)
	_take_blast(Vector3(0, 0.3, 0)).quake(_DUST)
	Sound.pile_shaken()


func rescue_made() -> void:
	_buzz(80)
	_take_blast(Vector3(0, 0.6, 0)).burst(Color("dfe4ff"), 0.4, &"star", _STARS.merged({
		"shade_a": Color.WHITE, "shade_b": Color("c7ceff"), "shade_c": Color("eef0ff"), "gravity": 2.5,
	}, true))
	Sound.rescue()


## A piece of junk hit something. Called often, so keep it cheap.
func junk_landed(kind: String, speed: float, at: Vector3) -> void:
	if speed > _HARD_LANDING:
		_dust.puff(at, _DUST)
	Sound.landing(kind, speed)


func toilet_beamed(at: Vector3) -> void:
	_buzz(150)
	# A small burst now, so that the ride can be seen. The big one comes as it pops into the pod.
	_take_blast(at).burst(_GOLD, 0.0)
	_shake(0.08)
	Sound.toilet_beamed()
	var pod: Vector3 = (%Pile as Pile).beam.pod_place()
	create_tween().tween_callback(_toilet_aboard.bind(pod)).set_delay(Treasure.BEAM_TIME)


func _toilet_aboard(at: Vector3) -> void:
	_buzz(60)
	_take_blast(at).burst(_GOLD, 0.7, &"star", _STARS.merged({
		"shade_a": _GOLD, "shade_b": Color("fff0b0"), "shade_c": Color("ff9d1c"), "gravity": 2.0, "life": 1.35,
	}, true))


func toilet_flushed(at: Vector3) -> void:
	_buzz(100)
	var hatch := Vector3(at.x * 0.3, 0.0, at.z * 0.3)
	_take_whirl(hatch).spin(Color("1450ff"), Color("dcebff"), 1.8, 2.4, 1.6)
	_take_blast(hatch).burst(_WATER, 0.7, &"drop", FxKinds.extras("toilet")[0][1].merged({"lift": 2.4, "speed": 9.5}, true))
	Sound.toilet_flushed()


func core_dropped(at: Vector3) -> void:
	if Settings.shake_on:
		_camera.kick(2.0)
	_shake(0.12)
	_buzz(200)
	_take_blast(Vector3(at.x, 0.1, at.z)).burst(_CORE_COLOUR, 1.0, &"star", _STARS.merged({
		"shade_a": _CORE_COLOUR, "shade_b": Color("d5fbff"), "shade_c": Color("2cc6e8"), "lift": 1.8, "speed": 10.0,
	}, true))
	_smear(at, 0.018)
	Sound.core_dropped()


## The pile starts to swirl away down the hatch, for the time given.
func drain_started(at: Vector3, time: float) -> void:
	_take_whirl(at).spin(Color("063a78"), _CORE_COLOUR, 2.0, 4.2, time)
	Sound.drain()


## A last, big black hole opens over the hatch just before the core goes off.
func core_gathered(at: Vector3, time: float) -> void:
	_take_blast(at).gather(_CORE_COLOUR, 14, time, 0.95)


func core_exploded(at: Vector3) -> void:
	# Nothing smaller may linger over the biggest burst of the game.
	for child: Node in get_children():
		if child is FxBlast:
			_put_back(child, _spare)
	_take_blast(at).celebrate(_CORE_COLOUR, 3.2)
	_smear(at, 0.045)
	_slow_motion()
	_shake(0.35)
	_buzz(400)
	Sound.core_exploded()


## A black hole swallows a group, then lets go in a flash, rings, sparks and toy bits.
func blast(at: Vector3, colour: Color, size: int) -> void:
	_take_blast(at).implode(_kinds.get(colour, _kind), colour, size, _chain)


## Light and streaks rush together while a group swells.
func _gather(at: Vector3, kind: String, colour: Color, size: int) -> void:
	_kinds[colour] = kind
	_take_blast(at).gather(colour, size, Implosion.SWELL)


func _on_released(made: FxBlast) -> void:
	var force: float = FxBlast.force_of(made.size, _chain)
	_shake(0.07 + 0.16 * force)
	if Settings.shake_on:
		_camera.kick(-0.7 - 1.2 * force)
	if made.size >= Game.BIG_GROUP:
		_smear(made.global_position, 0.012 + 0.02 * force)
	if made.size >= _STUNNING:
		_slow_motion()


func _smear(at: Vector3, amount: float) -> void:
	if Settings.shake_on:
		_lens.smear(at, amount)


func _shake(amount: float) -> void:
	if Settings.shake_on:
		_camera.shake(amount)


func _buzz(milliseconds: int) -> void:
	if Settings.vibration_on:
		vibrate.call(milliseconds)


## Holds the brightest moment of a big blast for a blink.
func _slow_motion() -> void:
	if Engine.time_scale != 1.0 or DisplayServer.get_name() == "headless":
		return
	_is_slowed = true
	Engine.time_scale = 0.12
	get_tree().create_timer(0.075, true, false, true).timeout.connect(_end_slow_motion)


func _end_slow_motion() -> void:
	if _is_slowed:
		_is_slowed = false
		Engine.time_scale = 1.0


func _take_blast(at: Vector3) -> FxBlast:
	var made: FxBlast
	# The lens and the dust are always there.
	if get_child_count() >= _MOST_BLASTS + 2:
		# Start the oldest one again.
		for child: Node in get_children():
			if child is FxBlast:
				_put_back(child, _spare)
				break
	if _spare.is_empty():
		made = FxBlast.new()
		made.lens = _lens
		made.done.connect(_put_back.bind(_spare))
		made.released.connect(_on_released)
	else:
		made = _spare.pop_back()
	made.position = at
	add_child(made)
	return made


func _take_whirl(at: Vector3) -> FxWhirl:
	var made: FxWhirl
	if _spare_whirls.is_empty():
		made = FxWhirl.new()
		made.done.connect(_put_back.bind(_spare_whirls))
	else:
		made = _spare_whirls.pop_back()
	made.position = at
	add_child(made)
	return made


func _put_back(used: Node3D, shelf: Array) -> void:
	remove_child(used)
	shelf.append(used)
