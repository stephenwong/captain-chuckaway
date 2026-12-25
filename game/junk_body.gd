class_name JunkBody
extends RigidBody3D
## One piece of junk in the pile. Its look shows whether it can be tapped.

## DULL cannot go off yet, READY can be tapped, and CHOSEN is about to go off.
enum Look { DULL, READY, CHOSEN }

## It hit something and lost this much speed, in metres per second.
signal landed(speed: float)

const _STILL_SPEED: float = 0.25
## Losing this much speed in one physics step counts as a landing.
const _LANDING: float = 1.5
## A change of look fades in over this many seconds.
const _FADE: float = 0.15
## How stiff and how wobbly the jelly is.
const _JELLY_PULL: float = 900.0
const _JELLY_DRAG: float = 13.0
const _MOST_SQUASH: float = 0.2
## Below 1, a piece switches to its simpler copy sooner. Ninety pieces at once need that.
const _LOD_BIAS: float = 0.55

const _CHOSEN_PAINT: Material = preload("res://game/junk/look/toy_chosen.tres")
const _OUTLINE: Material = preload("res://game/junk/look/outline.tres")
const _GHOST: Material = preload("res://game/junk/look/ghost.tres")
const _PAINT: ShaderMaterial = preload("res://game/junk/look/toy.tres")
## The paint and the glowing line of a piece that can be tapped. Each kind marks the screen with its
## own number, so that one line goes round a whole group and between groups of two kinds.
const _READY_CODE: Array[String] = [
	"""shader_type spatial;
stencil_mode write, %d;
#include "res://game/junk/look/toy.gdshaderinc"
""",
	"""shader_type spatial;
stencil_mode read, compare_not_equal, %d;
#include "res://game/junk/look/ready_line.gdshaderinc"
""",
]
## The first of those numbers. The group under the finger uses 1.
const _FIRST_MARK: int = 2

## Set by the pile. The rules know each piece by this number.
var id: int
var type: JunkType
var look: Look = Look.DULL
## True once it has been imploded, while its model is still being sucked in.
var is_gone: bool = false
var model := Node3D.new()

## Counts every piece made, so that neighbours of one kind get slightly different shades.
static var _made: int = 0
static var _is_warm: bool = false
## The paint of a piece that can be tapped, for each kind.
static var _ready_paints: Dictionary[JunkType, ShaderMaterial] = {}

var _skin := MeshInstance3D.new()
## The look on screen. A new piece is bright until the pile first settles, so this starts unset.
var _worn: int = -1
## Made the first time it is needed, since most pieces never are chosen.
var _outline: MeshInstance3D
var _flash: Tween
var _fade: Tween
var _last_velocity := Vector3.ZERO
## How far the model is squashed right now along the line of the last bump.
var _squash: float = 0.0
var _squash_speed: float = 0.0
var _bump := Vector3.UP


static func create(new_type: JunkType) -> JunkBody:
	var body := JunkBody.new()
	body.type = new_type
	body.mass = new_type.mass
	body.collision_layer = Layers.JUNK
	body.collision_mask = Layers.HOLD | Layers.JUNK | Layers.GRATE | Layers.CORE
	body.angular_damp = 0.6
	var slick := PhysicsMaterial.new()
	slick.friction = 0.35
	slick.bounce = 0.05
	body.physics_material_override = slick
	for part: JunkPart in new_type.parts:
		var collider := CollisionShape3D.new()
		collider.shape = part.shape()
		collider.position = part.offset
		body.add_child(collider)
	body._skin.mesh = new_type.model
	body._skin.lod_bias = _LOD_BIAS
	_made += 1
	body._skin.set_instance_shader_parameter(&"tone", fposmod(_made * 0.618, 1.0) - 0.5)
	body._skin.set_instance_shader_parameter(&"in_pile", 1.0)
	body._skin.set_instance_shader_parameter(&"dull", 0.0)
	body._skin.set_instance_shader_parameter(&"lit", 0.0)
	body.model.add_child(body._skin)
	body.add_child(body.model)
	return body


## Dims all the junk except the group under the finger, from 0 (not at all) to 1.
static func hush(amount: float) -> void:
	_PAINT.set_shader_parameter(&"hush", amount)
	for paint: ShaderMaterial in _ready_paints.values():
		while paint != null:
			paint.set_shader_parameter(&"hush", amount)
			paint = paint.next_pass as ShaderMaterial


static func _ready_paint(for_type: JunkType) -> ShaderMaterial:
	if for_type not in _ready_paints:
		var mark: int = _FIRST_MARK + _ready_paints.size()
		var paint: ShaderMaterial = _painted(_READY_CODE[0] % mark)
		var line: ShaderMaterial = _painted(_READY_CODE[1] % mark)
		line.set_shader_parameter(&"tint", _tint(for_type, 0.45))
		paint.next_pass = line
		_ready_paints[for_type] = paint
	return _ready_paints[for_type]


static func _painted(code: String) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = Shader.new()
	paint.shader.code = code
	return paint


## A bright version of the colour of a kind, mixed with white. All are about equally bright, so
## that white things do not outshine the rest.
static func _tint(of_type: JunkType, white: float) -> Color:
	var bright: Color = Color.from_hsv(of_type.colour.h, of_type.colour.s, 1.0).lerp(Color.WHITE, white)
	return bright * minf(1.0, 0.72 / bright.get_luminance())


func _ready() -> void:
	if type not in _ready_paints:
		_warm_up([_ready_paint(type)])
	if not _is_warm:
		_is_warm = true
		_warm_up([_CHOSEN_PAINT, _OUTLINE, _GHOST])


func _physics_process(delta: float) -> void:
	var lost: float = (_last_velocity - linear_velocity).length()
	if lost > _LANDING and _last_velocity.length() > linear_velocity.length() and not is_gone:
		landed.emit(lost)
		_bump_jelly(_last_velocity - linear_velocity)
	_last_velocity = linear_velocity
	if _squash != 0.0 or _squash_speed != 0.0:
		_wobble_jelly(delta)


func is_still() -> bool:
	return linear_velocity.length() < _STILL_SPEED


func show_look(new_look: Look) -> void:
	look = new_look
	if new_look == Look.DULL:
		_skin.material_overlay = null
		if _flash != null:
			_flash.kill()
			model.scale = Vector3.ONE
	_dress(new_look)
	_show_outline(new_look == Look.CHOSEN)


## Pulses a few times to point this piece out, even when it is buried. A faint copy then
## shows through the pile until the next implosion.
func flash() -> void:
	_skin.material_overlay = _GHOST
	_flash = create_tween()
	for pulse: int in 4:
		_flash.tween_callback(_dress.bind(Look.CHOSEN))
		_flash.tween_property(model, "scale", Vector3.ONE * 1.2, 0.15).set_ease(Tween.EASE_OUT)
		_flash.tween_callback(func() -> void: _dress(look))
		_flash.tween_property(model, "scale", Vector3.ONE, 0.25).set_ease(Tween.EASE_IN)


func swell(time: float) -> void:
	if _flash != null:
		_flash.kill()
	_dress(look)
	var growth: Tween = create_tween()
	growth.tween_property(model, "scale", Vector3.ONE * 1.18, time) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## Leaves the pile at once, while the model swirls into a point.
func suck_into(point: Vector3, time: float) -> void:
	is_gone = true
	freeze = true
	collision_layer = 0
	collision_mask = 0
	if _flash != null:
		_flash.kill()
	_show_outline(false)
	# It moves between physics steps from here on, and would stutter on a quick screen.
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var camera: Camera3D = get_viewport().get_camera_3d()
	var swirl: Vector3 = camera.global_basis.z if camera != null else Vector3.UP
	var tumble := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1.1)).normalized()
	var suck: Tween = create_tween()
	suck.tween_method(_swirl_in.bind(model.global_transform, point, swirl, tumble), 0.0, 1.0, time)
	suck.tween_callback(queue_free)


## Lights up and shakes, to answer a tap that cannot do anything.
func wobble() -> void:
	_dress(Look.CHOSEN)
	var shiver: Tween = create_tween()
	for lean: float in [0.25, -0.25, 0.15, 0.0]:
		shiver.tween_property(model, "rotation:z", lean, 0.08)
	shiver.tween_interval(0.5)
	# It may have joined a group in the meantime, so go back to however it should look now.
	shiver.tween_callback(func() -> void: _dress(look))


func _dress(as_look: Look) -> void:
	if as_look == _worn:
		return
	_worn = as_look
	if _fade != null:
		_fade.kill()
	_fade = create_tween().set_parallel()
	_fade.tween_property(_skin, "instance_shader_parameters/dull", float(as_look == Look.DULL), _FADE)
	_fade.tween_property(_skin, "instance_shader_parameters/lit", float(as_look == Look.CHOSEN), _FADE)


## Draws each of the rarer paints once, too small to see, while the pile falls in. Otherwise
## the phone would stop for a moment to prepare them at the first tap.
func _warm_up(paints: Array[Material]) -> void:
	for paint: Material in paints:
		var speck := MeshInstance3D.new()
		speck.mesh = type.model
		speck.material_override = paint
		speck.scale = Vector3.ONE * 0.01
		model.add_child(speck)
		get_tree().create_timer(1.0).timeout.connect(speck.queue_free)


func _show_outline(is_shown: bool) -> void:
	if is_shown:
		_skin.material_override = _CHOSEN_PAINT
	else:
		_skin.material_override = _ready_paint(type) if look == Look.READY and not is_gone else null
	if _outline == null:
		if not is_shown:
			return
		_outline = MeshInstance3D.new()
		_outline.mesh = type.model
		# The halo draws this many times over, so it uses the same simple copy as the piece.
		_outline.lod_bias = _LOD_BIAS
		_outline.material_override = _OUTLINE
		_outline.set_instance_shader_parameter(&"tint", _tint(type, 0.45))
		_outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_skin.add_child(_outline)
	elif _outline.visible == is_shown:
		return
	_outline.visible = is_shown
	if is_shown:
		_outline.set_instance_shader_parameter(&"grown", 0.0)
		create_tween().tween_property(_outline, "instance_shader_parameters/grown", 1.0, _FADE) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## One moment of being sucked in, from 0 to 1: around and down like water in a drain,
## stretched along the way it is going, and glowing hot at the end.
func _swirl_in(
	done: float, from: Transform3D, point: Vector3, swirl: Vector3, tumble: Vector3
) -> void:
	var pulled: float = done * done * (3.0 * done - 2.0 * done * done)
	var arm: Vector3 = (from.origin - point).rotated(swirl, pulled * 2.6) * (1.0 - pulled)
	var ahead: Vector3 = (swirl.cross(arm) * 0.7 - arm).normalized()
	var size: float = lerpf(1.0, 0.08, done * done)
	var stretch: float = 1.0 + 1.3 * sin(PI * minf(done * 1.15, 1.0))
	var turned: Basis = Basis(tumble, done * done * 5.0) * from.basis
	if ahead != Vector3.ZERO:
		turned = _stretched(ahead, size * stretch, size / sqrt(stretch)) * turned
	else:
		turned = turned.scaled(Vector3.ONE * size)
	model.global_transform = Transform3D(turned, point + arm)
	_skin.set_instance_shader_parameter(&"heat", smoothstep(0.35, 1.0, done))


func _bump_jelly(knock: Vector3) -> void:
	_bump = (knock * global_basis).normalized()
	_squash_speed = minf(_squash_speed + knock.length() * 0.9, _MOST_SQUASH * sqrt(_JELLY_PULL))


## A spring that swings the squash back to nothing. Only the looks change, never the physics.
func _wobble_jelly(delta: float) -> void:
	# A longer step, as when tests run at high speed, would make the spring swing wider and wider.
	var step: float = minf(delta, 0.02)
	_squash_speed -= (_squash * _JELLY_PULL + _squash_speed * _JELLY_DRAG) * step
	_squash += _squash_speed * step
	if absf(_squash) < 0.002 and absf(_squash_speed) < 0.05:
		_squash = 0.0
		_squash_speed = 0.0
		_skin.basis = Basis.IDENTITY
		return
	_skin.basis = _stretched(_bump, 1.0 - _squash, 1.0 + _squash * 0.5)


## Scales by one amount along a line, and by another across it.
static func _stretched(line: Vector3, along: float, across: float) -> Basis:
	var more: Vector3 = line * (along - across)
	return Basis(
		Vector3.RIGHT * across + more * line.x,
		Vector3.UP * across + more * line.y,
		Vector3.BACK * across + more * line.z
	)
