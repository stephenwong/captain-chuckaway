class_name CoreGame
extends Node3D
## Rough prototype. Tap touching groups of matching junk to implode them, and drop the core
## through the hatch in the floor.

enum State { FILLING, READY, IMPLODING, SETTLING, OVER }

const HALF: float = 2.0
const RIM: float = 6.0
const HATCH: float = 0.85
const CORE_RADIUS: float = 0.55
const GROUP: int = 3
## A group swells for this long before it collapses.
const SWELL: float = 0.14
const _FOV: float = 21.0
const _WALLS: int = 1
const _GRATE: int = 4
const _CORE: int = 8

## Kept between runs so "Same pile" can replay it.
static var pile_seed: int = 0
static var taps_allowed: int = 8
static var chain_group: int = 4
static var pull: float = 12.0
static var pull_reach: float = 3.5
## How much of an upward pull the core feels: 1 is all of it, 0 is none.
static var core_lift: float = 0.25
static var layers: int = 6
static var core_mass: float = 12.0
## How far the floor slopes down to the hatch, in metres.
static var slope: float = 0.7

var state: State = State.FILLING
var taps: int = 0
var chain: int = 0
var best_chain: int = 0
var won: bool = false
var core := RigidBody3D.new()
var groups: Array[Array] = []
## Every set of touching matches, including ones and twos that are too small to tap.
var clusters: Array[Array] = []
## Free shakes given because nothing could be tapped.
var shakes: int = 0

var _waited: float = 0.0
var _waiting_before: Dictionary = {}
var _pressed: Array = []
var _touched: Piece
var _shakes_in_a_row: int = 0
var _finger: int = -1
var _travel: float = 0.0
var _yaw: float = 0.6
var _pitch: float = 0.45
var _shake: float = 0.0
var _kick: float = 0.0
var _zoom: float = 1.0
var _focus := Vector3(0, 2.5, 0)
var _boom_left: float = -1.0
var _booming: Array = []
var _camera := Camera3D.new()
var _crunch := AudioStreamPlayer.new()
var _chime := AudioStreamPlayer.new()
var _hud: CoreHud


func _ready() -> void:
	if pile_seed == 0:
		pile_seed = randi_range(1, 999999)
	taps = taps_allowed
	_build_scene()
	_build_hold()
	_fill()
	_hud = CoreHud.new()
	add_child(_hud)
	_hud.same_pressed.connect(func() -> void: get_tree().reload_current_scene())
	_hud.new_pressed.connect(func() -> void:
		pile_seed = 0
		get_tree().reload_current_scene())
	_hud.show_taps(taps)


func _process(delta: float) -> void:
	_shake = maxf(_shake - delta * 0.8, 0.0)
	_camera.h_offset = randf_range(-_shake, _shake)
	_camera.v_offset = randf_range(-_shake, _shake)
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-9.0 * delta))
	_camera.fov = _FOV - _kick


func _physics_process(delta: float) -> void:
	_waited += delta
	if state != State.OVER and core.position.y < -0.05:
		_win()
	match state:
		State.FILLING:
			if (_waited > 1.0 and _is_still()) or _waited > 4.0:
				_find_groups()
				state = State.READY
				_check_stuck()
		State.IMPLODING:
			_boom_left -= delta
			if _boom_left <= 0.0:
				_boom()
		State.SETTLING:
			if (_waited > 0.35 and _is_still()) or _waited > 2.5:
				_after_settling()


func pieces() -> Array[Piece]:
	var found: Array[Piece] = []
	for child: Node in $Junk.get_children():
		if child is Piece and not child.is_queued_for_deletion() and not child.has_meta("gone"):
			found.append(child)
	return found


## Uses a tap to implode a group.
func tap(group: Array) -> void:
	if state != State.READY or group.size() < GROUP:
		return
	taps -= 1
	chain = 0
	_hud.show_taps(taps)
	_implode([group])


func _implode(chosen: Array) -> void:
	state = State.IMPLODING
	chain += 1
	best_chain = maxi(best_chain, chain)
	# Groups already waiting do not go off by themselves. Only new matches do.
	_waiting_before.clear()
	for group: Array in groups:
		if group not in chosen:
			for piece: Piece in group:
				_waiting_before[piece.get_instance_id()] = true
	_booming = chosen
	_boom_left = SWELL
	for piece: Piece in pieces():
		piece.show_ready(false)
	for group: Array in chosen:
		for piece: Piece in group:
			piece.show_ready(true, true)
			var swell: Tween = piece.create_tween()
			swell.tween_property(piece.model, "scale", Vector3.ONE * 1.18, SWELL).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_crunch.stream = preload("res://sounds/implode.wav")
	_crunch.pitch_scale = minf(1.0 + 0.09 * (chain - 1), 1.7)
	_crunch.play()


## The moment of collapse: the group vanishes into a point and everything nearby is dragged in.
func _boom() -> void:
	var biggest: int = 0
	for group: Array in _booming:
		biggest = maxi(biggest, group.size())
		var middle := Vector3.ZERO
		for piece: Piece in group:
			middle += piece.global_position / group.size()
		for piece: Piece in group:
			piece.set_meta("gone", true)
			piece.freeze = true
			piece.collision_layer = 0
			piece.collision_mask = 0
			_suck_in(piece, middle, 0.16)
		_flash(middle, Piece.COLOURS[(group[0] as Piece).kind], group.size())
		_pull_in(middle, group.size())
	_booming = []
	var force: float = minf(0.4 + 0.08 * biggest + 0.15 * chain, 1.6)
	_shake = maxf(_shake, 0.16 * force)
	_kick = 1.6 * force
	Input.vibrate_handheld(int(minf(60.0 + 110.0 * force, 260.0)))
	if chain > 1:
		_chime.pitch_scale = minf(1.0 + 0.15 * (chain - 2), 2.0)
		_chime.play()
		_hud.show_chain(chain)
	state = State.SETTLING
	_waited = 0.0


func _suck_in(piece: Piece, middle: Vector3, time: float) -> void:
	var suck: Tween = piece.create_tween()
	suck.tween_property(piece.model, "global_position", middle, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	suck.parallel().tween_property(piece.model, "scale", Vector3.ONE * 0.08, time).set_ease(Tween.EASE_IN)
	suck.tween_callback(piece.queue_free)


## The implosion drags everything nearby towards it, the core included.
func _pull_in(middle: Vector3, size: int) -> void:
	var reach: float = pull_reach + 0.15 * size
	var near: Array[RigidBody3D] = [core]
	near.append_array(pieces())
	for body: RigidBody3D in near:
		var toward: Vector3 = middle - body.global_position
		body.sleeping = false
		if toward.length() < reach:
			var tug: Vector3 = toward.normalized() * pull * (1.0 - toward.length() / reach)
			if body == core and tug.y > 0.0:
				tug.y *= core_lift
			body.linear_velocity += tug


func _after_settling() -> void:
	if state == State.OVER:
		return
	_find_groups()
	print("seed=%d taps=%d chain=%d core=%.1f pieces=%d fps=%d shakes=%d" % [pile_seed, taps, chain, core.position.y, pieces().size(), Engine.get_frames_per_second(), shakes])
	var fresh: Array = groups.filter(func(group: Array) -> bool:
		return group.size() >= chain_group and not group.any(
			func(piece: Piece) -> bool: return _waiting_before.has(piece.get_instance_id())))
	if not fresh.is_empty():
		_implode(fresh)
		return
	state = State.READY
	_check_stuck()


func _check_stuck() -> void:
	if won:
		return
	if taps <= 0:
		_lose()
	elif groups.is_empty():
		_shake_pile()
	else:
		_shakes_in_a_row = 0


## Nothing can be tapped, so jolt the pile for free until something can.
func _shake_pile() -> void:
	shakes += 1
	_shakes_in_a_row += 1
	if _shakes_in_a_row > 2 and not _make_match():
		_lose()
		return
	_hud.show_message("No groups left. Shaking the pile!")
	_waiting_before.clear()
	# Whatever the shake forms is for the player to tap, so none of it goes off by itself.
	for piece: Piece in pieces():
		_waiting_before[piece.get_instance_id()] = true
		piece.sleeping = false
		piece.linear_velocity += Vector3(randf_range(-2.5, 2.5), randf_range(1.5, 4.0), randf_range(-2.5, 2.5))
	_shake = 0.2
	_crunch.stream = preload("res://sounds/crush.wav")
	_crunch.pitch_scale = 0.8
	_crunch.play()
	Input.vibrate_handheld(120)
	state = State.SETTLING
	_waited = 0.0


## Last resort: turns the pieces nearest the core into one kind. False if too few are left.
func _make_match() -> bool:
	var near: Array[Piece] = pieces()
	if near.size() < GROUP:
		return false
	near.sort_custom(func(a: Piece, b: Piece) -> bool:
		return a.position.distance_to(core.position) < b.position.distance_to(core.position))
	for i: int in range(1, mini(near.size(), 5)):
		var old: Piece = near[i]
		var swapped: Piece = Piece.create(near[0].kind)
		swapped.transform = old.transform
		old.set_meta("gone", true)
		old.queue_free()
		$Junk.add_child(swapped)
	return true


## Slow motion as the core drops out, then the whole pile collapses after it.
func _win() -> void:
	won = true
	state = State.OVER
	print("over won=true taps=%d best_chain=%d" % [taps, best_chain])
	Engine.time_scale = 0.18
	Input.vibrate_handheld(60)
	_kick = 0.0
	_hud.hide_play()
	var show: Tween = create_tween().set_ignore_time_scale()
	show.tween_method(_follow_core, 0.0, 1.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	show.tween_callback(_collapse_everything)
	show.tween_interval(1.1)
	show.tween_callback(func() -> void:
		_hud.show_result(true, 1 + int(taps >= 3) + int(best_chain >= 3), taps, best_chain))


func _follow_core(share: float) -> void:
	_focus = Vector3(0, 2.5, 0).lerp(Vector3(0, 0.6, 0), share)
	_zoom = lerpf(1.0, 0.62, share)
	_place_camera()


func _collapse_everything() -> void:
	Engine.time_scale = 1.0
	core.freeze = true
	var point: Vector3 = core.global_position
	for piece: Piece in pieces():
		piece.set_meta("gone", true)
		piece.freeze = true
		piece.collision_layer = 0
		piece.show_ready(true)
		# The nearest go first, so the pile seems to drain through the hatch.
		_suck_in(piece, point, 0.2 + 0.09 * piece.global_position.distance_to(point))
	_flash(point, Color("ffe08a"), 14)
	_shake = 0.35
	_chime.stream = preload("res://sounds/win.wav")
	_chime.pitch_scale = 1.0
	_chime.play()
	Input.vibrate_handheld(400)
	var back: Tween = create_tween()
	back.tween_method(_follow_core, 1.0, 0.0, 0.7).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)


func _lose() -> void:
	state = State.OVER
	print("over won=false taps=%d best_chain=%d" % [taps, best_chain])
	_hud.show_result(false, 0, taps, best_chain)


## Slow motion belongs to the whole engine, so never leave it on.
func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _is_still() -> bool:
	if core.linear_velocity.length() > 0.2:
		return false
	return pieces().all(func(piece: Piece) -> bool: return piece.linear_velocity.length() < 0.25)


## Finds every set of three or more touching pieces of the same kind.
func _find_groups() -> void:
	groups.clear()
	clusters.clear()
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var seen: Dictionary = {}
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = Piece.JUNK_LAYER
	for first: Piece in pieces():
		if seen.has(first):
			continue
		seen[first] = true
		var group: Array = [first]
		var next: int = 0
		while next < group.size():
			var piece: Piece = group[next]
			next += 1
			query.shape = piece.make_shape(1.08)
			query.transform = piece.global_transform
			for hit: Dictionary in space.intersect_shape(query, 24):
				var other: Piece = hit.collider as Piece
				if other != null and other.kind == piece.kind and not seen.has(other):
					seen[other] = true
					group.append(other)
		clusters.append(group)
		if group.size() >= GROUP:
			groups.append(group)
	_colour_groups()


## Shows why a dull piece cannot go off yet.
func explain(piece: Piece) -> void:
	for cluster: Array in clusters:
		if piece in cluster and cluster.size() < GROUP:
			for match_piece: Piece in cluster:
				match_piece.wobble()
			var more: int = GROUP - cluster.size()
			_hud.show_message("Needs %d more matching piece%s touching" % [more, "" if more == 1 else "s"])
			return


func _colour_groups() -> void:
	for piece: Piece in pieces():
		piece.show_ready(false)
	for group: Array in groups:
		for piece: Piece in group:
			piece.show_ready(true, group == _pressed)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
			_travel = 0.0
			_touched = _piece_at(event.position)
			_press(_group_of(_touched))
		elif not event.pressed and event.index == _finger:
			_finger = -1
			var chosen: Array = _pressed
			_press([])
			if _travel < 30.0 and state == State.READY:
				if not chosen.is_empty():
					tap(chosen)
				elif is_instance_valid(_touched):
					explain(_touched)
	elif event is InputEventScreenDrag and event.index == _finger:
		_travel += event.relative.length()
		if _travel >= 30.0:
			_press([])
			_yaw -= event.relative.x * 0.006
			_pitch = clampf(_pitch + event.relative.y * 0.005, 0.05, 1.45)
			_place_camera()


func _press(group: Array) -> void:
	if state == State.READY and group != _pressed:
		_pressed = group
		_colour_groups()
	elif state != State.READY:
		_pressed = []


func _piece_at(at: Vector2) -> Piece:
	var from: Vector3 = _camera.project_ray_origin(at)
	var query := PhysicsRayQueryParameters3D.create(
		from, from + _camera.project_ray_normal(at) * 60.0, Piece.JUNK_LAYER
	)
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider") as Piece


func _group_of(piece: Piece) -> Array:
	for group: Array in groups:
		if piece in group:
			return group
	return []


func _place_camera() -> void:
	var turn := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, -_pitch)
	_camera.transform = Transform3D(turn, _focus + turn * Vector3(0, 0, 18.0 * _zoom))


func _build_scene() -> void:
	var sky := Environment.new()
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("0d1018")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("c5d2ea")
	sky.ambient_light_energy = 0.6
	var world := WorldEnvironment.new()
	world.environment = sky
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-60, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	_camera.keep_aspect = Camera3D.KEEP_WIDTH
	_camera.fov = _FOV
	_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_camera)
	_place_camera()
	_crunch.stream = preload("res://sounds/implode.wav")
	_chime.stream = preload("res://sounds/chain.wav")
	add_child(_crunch)
	add_child(_chime)


func _build_hold() -> void:
	# The floor is four slabs around a square hole.
	var side: float = (HALF - HATCH) / 2.0
	for sign_by: float in [-1.0, 1.0]:
		_add_slab(Vector3(HALF - HATCH, 0.4, HALF * 2.0), Vector3(sign_by * (HATCH + side), -0.2, 0))
		_add_slab(Vector3(HATCH * 2.0, 0.4, HALF - HATCH), Vector3(0, -0.2, sign_by * (HATCH + side)))
		_add_box(_WALLS, Vector3(1, 24, 6), Vector3(sign_by * (HALF + 0.5), 12, 0))
		_add_box(_WALLS, Vector3(6, 24, 1), Vector3(0, 12, sign_by * (HALF + 0.5)))
	if slope > 0.0:
		for side_number: int in 4:
			_add_ramp(Basis(Vector3.UP, side_number * PI / 2.0))
	# Junk rests on this force field. The core passes through it.
	_add_box(_GRATE, Vector3(HATCH * 2.0, 0.4, HATCH * 2.0), Vector3(0, -0.2, 0))
	_add_glow(Vector3(HATCH * 2.0, 0.02, HATCH * 2.0), Vector3(0, -0.01, 0), Color(0.2, 1.0, 0.9, 0.35))
	# A faint copy shows through the junk and floor, so you can see where to aim.
	_add_glow(Vector3(HATCH * 2.0, 0.02, HATCH * 2.0), Vector3.ZERO, Color(0.2, 1.0, 0.9, 0.3), true)
	for x: float in [-HALF, HALF]:
		for z: float in [-HALF, HALF]:
			_add_glow(Vector3(0.05, RIM, 0.05), Vector3(x, RIM / 2.0, z), Color("6b7f99"))
	for sign_by: float in [-1.0, 1.0]:
		for height: float in [0.0, RIM]:
			_add_glow(Vector3(HALF * 2.0, 0.05, 0.05), Vector3(0, height, sign_by * HALF), Color("6b7f99"))
			_add_glow(Vector3(0.05, 0.05, HALF * 2.0), Vector3(sign_by * HALF, height, 0), Color("6b7f99"))


func _fill() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = pile_seed
	var junk := Node3D.new()
	junk.name = "Junk"
	add_child(junk)
	@warning_ignore("integer_division")
	var core_layer: int = layers * 2 / 3
	var kinds: Array[int] = []
	for layer: int in layers:
		for x: int in 4:
			for z: int in 4:
				if layer == core_layer and x in [1, 2] and z in [1, 2]:
					continue
				if kinds.is_empty():
					for i: int in 20:
						kinds.append(i % Piece.COLOURS.size())
				var piece: Piece = Piece.create(kinds.pop_at(dice.randi_range(0, kinds.size() - 1)))
				piece.position = Vector3(x - 1.5, 0.7 + layer * 1.25, z - 1.5)
				piece.rotation = Vector3(dice.randf() * TAU, dice.randf() * TAU, 0)
				junk.add_child(piece)
	core.mass = core_mass
	var slick := PhysicsMaterial.new()
	slick.friction = 0.1
	core.physics_material_override = slick
	core.collision_layer = _CORE
	core.collision_mask = _WALLS | Piece.JUNK_LAYER
	core.position = Vector3(0, 0.7 + core_layer * 1.25, 0)
	var ball := SphereShape3D.new()
	ball.radius = CORE_RADIUS
	var collider := CollisionShape3D.new()
	collider.shape = ball
	core.add_child(collider)
	core.add_child(_core_model(Color("fff3c4"), 1.0, false))
	# A faint copy shows through the junk, so you always know where the core is.
	core.add_child(_core_model(Color(1.0, 0.95, 0.7, 0.4), 1.0, true))
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffe08a")
	glow.omni_range = 3.0
	glow.light_energy = 2.0
	core.add_child(glow)
	add_child(core)


func _core_model(colour: Color, scale_by: float, through: bool) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radius = CORE_RADIUS * scale_by
	ball.height = CORE_RADIUS * 2.0 * scale_by
	ball.material = _glow_material(colour)
	(ball.material as StandardMaterial3D).no_depth_test = through
	var model := MeshInstance3D.new()
	model.mesh = ball
	return model


## A dark core with a bright shell collapses, then a ring, sparks and light burst out.
func _flash(at: Vector3, colour: Color, size: int) -> void:
	var width: float = 1.4 + size * 0.22
	_grow(_ball(at, Color(colour.lightened(0.5), 0.6)), width, 0.05, 0.2)
	_grow(_ball(at, Color(0.02, 0.02, 0.04, 0.95)), 0.1, minf(width * 0.5, 1.6), 0.1, true)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.44
	ring.outer_radius = 0.5
	ring.rings = 32
	ring.ring_segments = 6
	ring.material = _glow_material(Color(colour.lightened(0.6), 0.9), true)
	var wave := MeshInstance3D.new()
	wave.mesh = ring
	wave.position = at
	wave.basis = Basis(Vector3.RIGHT, 0.35)
	add_child(wave)
	wave.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	wave.scale = Vector3.ONE * 0.2
	var spread: Tween = wave.create_tween()
	spread.tween_interval(0.12)
	spread.tween_property(wave, "scale", Vector3.ONE * width * 2.2, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	spread.parallel().tween_property(ring.material, "albedo_color:a", 0.0, 0.35)
	spread.tween_callback(wave.queue_free)
	var light := OmniLight3D.new()
	light.light_color = colour.lightened(0.3)
	light.omni_range = 3.0 + width
	light.light_energy = 9.0
	light.position = at
	add_child(light)
	var dim: Tween = light.create_tween()
	dim.tween_property(light, "light_energy", 0.0, 0.4)
	dim.tween_callback(light.queue_free)
	_sparks(at, colour, mini(8 + size * 3, 45))


func _ball(at: Vector3, colour: Color) -> MeshInstance3D:
	var ball := SphereMesh.new()
	ball.radial_segments = 24
	ball.rings = 12
	ball.material = _glow_material(colour, true)
	var model := MeshInstance3D.new()
	model.mesh = ball
	model.position = at
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(model)
	return model


func _grow(model: MeshInstance3D, from: float, to: float, time: float, then_shrink: bool = false) -> void:
	model.scale = Vector3.ONE * from
	var change: Tween = model.create_tween()
	change.tween_property(model, "scale", Vector3.ONE * to, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	if then_shrink:
		change.tween_property(model, "scale", Vector3.ONE * 0.02, 0.14).set_ease(Tween.EASE_IN)
	change.tween_callback(model.queue_free)


func _sparks(at: Vector3, colour: Color, amount: int) -> void:
	var bit := BoxMesh.new()
	bit.size = Vector3.ONE * 0.11
	bit.material = _glow_material(Color(colour.lightened(0.35), 0.95), true)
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


## A wedge along one wall, high at the wall and level with the floor at the hatch.
func _add_ramp(turn: Basis) -> void:
	var points := PackedVector3Array()
	for corner: Vector3 in [
		Vector3(-HATCH, 0, HATCH), Vector3(HATCH, 0, HATCH),
		Vector3(HALF, 0, HALF), Vector3(-HALF, 0, HALF),
		Vector3(HALF, slope, HALF), Vector3(-HALF, slope, HALF)
	]:
		points.append(turn * corner)
	var wedge := ConvexPolygonShape3D.new()
	wedge.points = points
	var collider := CollisionShape3D.new()
	collider.shape = wedge
	var body := StaticBody3D.new()
	body.collision_layer = _WALLS
	body.add_child(collider)
	add_child(body)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in [0, 5, 4, 0, 4, 1]:
		tool.add_vertex(points[index])
	tool.generate_normals()
	var look := StandardMaterial3D.new()
	look.albedo_color = Color("46525f")
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	var model := MeshInstance3D.new()
	model.mesh = tool.commit()
	model.material_override = look
	add_child(model)


func _add_slab(size: Vector3, at: Vector3) -> void:
	_add_box(_WALLS, size, at)
	var mesh := BoxMesh.new()
	mesh.size = size
	var look := StandardMaterial3D.new()
	look.albedo_color = Color("39424f")
	mesh.material = look
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.position = at
	add_child(model)


func _add_box(layer: int, size: Vector3, at: Vector3) -> void:
	var box := BoxShape3D.new()
	box.size = size
	var collider := CollisionShape3D.new()
	collider.shape = box
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = at
	body.add_child(collider)
	add_child(body)


func _add_glow(size: Vector3, at: Vector3, colour: Color, through: bool = false) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _glow_material(colour)
	(mesh.material as StandardMaterial3D).no_depth_test = through
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.position = at
	add_child(model)


## Set through to draw it in front of everything, so buried effects still show.
func _glow_material(colour: Color, through: bool = false) -> StandardMaterial3D:
	var look := StandardMaterial3D.new()
	look.no_depth_test = through
	look.render_priority = 1 if through else 0
	look.albedo_color = colour
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if colour.a < 1.0:
		look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return look
