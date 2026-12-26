class_name RescueBeam
extends Node3D
## The treasure's own way out: a crew pod hovers outside the left or right wall and beams it in.

## Half the width of the area the beam covers.
const _HALF: float = 0.75
const _POD_AT: float = 1.0
## Small enough to stay on the screen at any height.
const _POD_SIZE: float = 0.92
## How far the pod leans, so that its glowing belly looks into the hold.
const _LEAN: float = 0.8
const _AROUND: int = 48
const _ALONG: int = 18
const _ARRIVE_TIME: float = 1.1
## Where the pod comes from and goes to, seen from its place at the right wall. It is above the screen.
const _FAR_OFF := Vector3(-0.9, 9.5, 0)

## Height of the middle of the beam above the floor.
static var height: float = 1.6
## Half its height.
static var tall: float = 1.5
## The treasure is caught this close to the wall, on top of its own width.
static var reach: float = 0.5

var _pod := Node3D.new()
var _light := Node3D.new()
## The paints that are part of the beam, which brighten and dim together.
var _glows: Array[ShaderMaterial] = []
var _pod_paint: ShaderMaterial
var _side: int
var _time: float = 0.0
var _is_leaving: bool = false
## How far the pod still is from its place beside the wall.
var _away := Vector3.ZERO
var _arrival: Tween


## Side is -1 for the left wall and 1 for the right.
static func create(side: int) -> RescueBeam:
	var beam := RescueBeam.new()
	beam._side = side
	beam.position = Vector3(side * Hold.HALF_WIDTH, height, 0)
	beam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	beam._build()
	return beam


## The pod swoops in first, then its beam comes on.
func _ready() -> void:
	_away = _FAR_OFF * Vector3(_side, 1, 1)
	_set_power(0.0)
	_pod.position += _away
	var trail: StarTrail = StarTrail.behind(_pod, StarTrail.GOLD)
	_arrival = create_tween()
	_arrival.tween_property(self, "_away", Vector3.ZERO, _ARRIVE_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_arrival.tween_callback(trail.stop)
	_arrival.tween_method(_set_power, 0.0, 2.0, 0.2)
	_arrival.tween_method(_set_power, 2.0, 1.0, 0.4)


func _process(delta: float) -> void:
	_time += delta
	if not _is_leaving:
		_pod.position = Vector3(_side * _POD_AT, 0.07 * sin(_time * 2.2), 0) + _away
		_pod.rotation = Vector3(0.09 * sin(_time * 1.3), 0, -_side * _LEAN + 0.07 * sin(_time * 1.7))


## True once the treasure is well inside the beam.
func catches(at: Vector3) -> bool:
	var away: Vector3 = (position - at).abs()
	return away.x < Core.RADIUS + reach and away.y < tall and away.z < _HALF


func pod_place() -> Vector3:
	return position + Vector3(_side * _POD_AT, 0, 0)


## Switches the beam off and flies away, after waiting for anything being beamed up.
func leave(wait: float) -> void:
	_is_leaving = true
	_arrival.kill()
	if wait > 0.0:
		_flash(wait)
	var away: Tween = create_tween()
	away.tween_interval(wait)
	away.tween_callback(_light.hide)
	for lean: float in [0.45, -0.4, 0.0]:
		away.tween_property(_pod, "rotation", Vector3(lean, 0, -_side * 0.25 + lean * 0.4), 0.1) \
			.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	away.tween_callback(_leave_trail)
	away.tween_property(_pod, "position", (Vector3(_POD_AT, 0, 0) + _FAR_OFF) * Vector3(_side, 1, 1), 0.65) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	away.parallel().tween_property(_pod, "scale", Vector3(0.4, 0.8, 0.4), 0.65).set_ease(Tween.EASE_IN)
	away.tween_callback(hide)


## Lights up on a catch, then closes as the treasure arrives.
func _flash(time: float) -> void:
	var blaze: Tween = create_tween()
	blaze.tween_method(_set_power, 2.6, 1.5, time * 0.75).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	blaze.tween_method(_set_power, 1.5, 0.0, time * 0.25)
	blaze.tween_method(_set_lamps, 7.0, 2.6, 0.25)


func _set_power(power: float) -> void:
	for glow: ShaderMaterial in _glows:
		glow.set_shader_parameter(&"power", power)


func _set_lamps(power: float) -> void:
	_pod_paint.set_shader_parameter(&"lamp_power", power)


func _leave_trail() -> void:
	StarTrail.behind(_pod, StarTrail.GOLD)


## How far the beam reaches in from the wall.
func _depth() -> float:
	return Core.RADIUS + reach


func _build() -> void:
	add_child(_light)
	add_child(_pod)
	_add_glow(_make_tube(_beam_ring, _ALONG), "beam", 0)
	_add_glow(_make_tube(_frame_ring, 10), "doorway", 2)
	var dust: ShaderMaterial = _add_glow(ToyMesh.confetti(34), "motes", 1)
	dust.set_shader_parameter(&"side", float(_side))
	dust.set_shader_parameter(&"pod_at", _POD_AT)
	dust.set_shader_parameter(&"depth", _depth())
	dust.set_shader_parameter(&"opening", Vector2(tall, _HALF))
	_pod.position.x = _side * _POD_AT
	_pod.scale = Vector3.ONE * _POD_SIZE
	_pod.rotation.z = -_side * _LEAN
	_pod_paint = HeroLooks.paint("toy")
	HeroLooks.show(_pod, HeroLooks.pod(), _pod_paint, true)
	HeroLooks.show(_pod, HeroLooks.dome(), HeroLooks.paint("glass", {}, 1))


func _add_glow(mesh: Mesh, shader: String, order: int) -> ShaderMaterial:
	var look: ShaderMaterial = HeroLooks.paint(shader, {}, order)
	_glows.append(look)
	HeroLooks.show(_light, mesh, look)
	return look


## Joins rings of points into a tube. The shape gives a point from how far around and along it is.
func _make_tube(shape: Callable, along: int) -> Mesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v: int in along + 1:
		for u: int in _AROUND + 1:
			surface.set_uv(Vector2(float(v) / along, float(u) / _AROUND))
			surface.add_vertex(shape.call(float(u) / _AROUND, float(v) / along))
	for v: int in along:
		for u: int in _AROUND:
			var here: int = v * (_AROUND + 1) + u
			for corner: int in [0, 1, _AROUND + 1, _AROUND + 1, 1, _AROUND + 2]:
				surface.add_index(here + corner)
	surface.generate_normals()
	return surface.commit()


## Flares out quickly from the pod to the wall, then runs nearly straight inside the hold.
func _beam_ring(around: float, along: float) -> Vector3:
	var x: float = lerpf(_POD_AT - 0.15, -_depth(), along)
	var wall: float = (_POD_AT - 0.15) / (_POD_AT - 0.15 + _depth())
	var open: float = lerpf(0.13, 0.9, smoothstep(0.0, wall, along)) + 0.1 * smoothstep(wall, 1.0, along)
	return _opening(around, open, 0.8) + Vector3(_side * x, 0, 0)


## A round-cornered frame on the wall, as big as the opening.
func _frame_ring(around: float, along: float) -> Vector3:
	var thick: float = 0.045
	var bulge: float = along * TAU
	var edge: Vector3 = _opening(around, 1.0, 0.6)
	return edge + edge.normalized() * cos(bulge) * thick + Vector3(_side * 0.03 + sin(bulge) * thick, 0, 0)


## A point on the edge of the area that is covered. Roundness goes from 0, a rectangle, to 1, an oval.
func _opening(around: float, size: float, roundness: float) -> Vector3:
	var turn: float = around * TAU
	var up: float = signf(sin(turn)) * pow(absf(sin(turn)), roundness)
	var out: float = signf(cos(turn)) * pow(absf(cos(turn)), roundness)
	# The slopes reach this high at the wall, so a low opening stops there and stays rounded.
	var bottom: float = maxf(-tall, Hold.SLOPE + 0.12 - height)
	var middle: float = (tall + bottom) / 2.0
	return Vector3(0, middle + up * (tall - middle), out * _HALF) * size
