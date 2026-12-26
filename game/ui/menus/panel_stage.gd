class_name PanelStage
extends SubViewportContainer
## A tiny 3D theatre with the game's own toys. It acts out one step of how to play, over and over.

const _ROUND: Shader = preload("res://game/ui/menus/panel_round.gdshader")
const _SOFT: Texture2D = preload("res://game/ui/menus/panel_glow.tres")
const _FINGER: Texture2D = preload("res://game/ui/icons/panel_icon_finger.svg")
## Where the fingertip is in the picture of the hand, as a share of its size.
const _TIP := Vector2(0.35, 0.08)
const _FINGER_SIZE := Vector2(230, 230)
const _CYAN := Color("4ff5e6")
const _HATCH: float = 0.85
const _BENCH: float = 2.6
## How long the toys stand there before the finger comes, and how long after that they collapse.
const _LOOK_TIME: float = 0.75
const _COLLAPSE_AFTER: float = 1.25
## The pod has to fly in and switch its beam on first.
const _POD_TIME: float = 2.4
## Where the camera looks in each step, and from how far.
const _VIEWS: Array[Vector4] = [
	Vector4(0, 0.85, 0, 10.0), Vector4(0, 1.05, 0, 10.8), Vector4(0.42, 1.1, 0, 11.4),
]

## Every kind of junk by name. Kept for good, so that no scene has to load the models twice.
static var _types: Dictionary[String, JunkType] = {}

var _view := SubViewport.new()
var _camera := Camera3D.new()
var _finger := TextureRect.new()
## Everything belonging to the step being shown.
var _actors: Node3D
var _step: int = 0
var _time: float = 0.0


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := ShaderMaterial.new()
	frame.shader = _ROUND
	material = frame
	resized.connect(func() -> void: frame.set_shader_parameter("size", size))
	for type: JunkType in JunkType.load_all():
		_types[type.name] = type
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_view)
	_add_surroundings()
	_camera.fov = 24.0
	_view.add_child(_camera)
	_finger.texture = _FINGER
	_finger.size = _FINGER_SIZE
	_finger.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_finger.pivot_offset = _FINGER_SIZE * _TIP
	_view.add_child(_finger)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	var turn := Basis(Vector3.UP, 0.45 + 0.13 * sin(_time * 0.7)) * Basis(Vector3.RIGHT, -0.36)
	var look: Vector4 = _VIEWS[_step]
	_camera.transform = Transform3D(turn, Vector3(look.x, look.y, look.z) + turn.z * look.w)


## Shows step 0, 1 or 2 from its beginning.
func play(step: int) -> void:
	_step = step
	_restart()


func stop() -> void:
	if _actors != null:
		_actors.free()
		_actors = null


func _restart() -> void:
	# The old toys go last. The new ones can then share what they are made of, which is quicker.
	var old: Node3D = _actors
	_actors = Node3D.new()
	_view.add_child(_actors)
	_finger.modulate.a = 0.0
	match _step:
		0: _act_match()
		1: _act_core()
		2: _act_toilet()
	if old != null:
		old.free()


## Three touching crates are tapped and collapse.
func _act_match() -> void:
	_add_bench(0.0)
	var crates: Array[JunkBody] = [
		_add_junk("Crate", Vector3(-0.62, 0.5, 0.1), 0.2, 0.0),
		_add_junk("Crate", Vector3(0.52, 0.5, 0.25), -0.15, 0.08),
		_add_junk("Crate", Vector3(-0.05, 1.5, 0.15), 0.5, 0.16),
	]
	_add_junk("Helmet", Vector3(1.75, 0.5, -0.3), -0.6, 0.24).show_look(JunkBody.Look.DULL)
	_add_junk("Rocket", Vector3(-1.75, 0.5, -0.3), 0.5, 0.3).show_look(JunkBody.Look.DULL)
	_tap_and_collapse(crates, Vector3(0, 0.9, 0.2), _LOOK_TIME)
	_play_again_after(3.7)


## Sofas under the core collapse, so that it falls through the hatch.
func _act_core() -> void:
	_add_bench(_HATCH)
	var sofas: Array[JunkBody] = [
		_add_junk("Sofa", Vector3(-0.42, 0.45, 0.2), 0.35, 0.0),
		_add_junk("Sofa", Vector3(0.62, 0.45, -0.1), -1.1, 0.08),
		_add_junk("Sofa", Vector3(0.05, 1.2, 0.0), 0.1, 0.16),
	]
	_add_junk("Crate", Vector3(-1.85, 0.5, -0.4), 0.4, 0.24).show_look(JunkBody.Look.DULL)
	_add_junk("Toilet", Vector3(1.9, 0.55, -0.5), -0.6, 0.3).show_look(JunkBody.Look.DULL)
	var core := Core.new()
	_place(core, Vector3(0.05, 2.2, 0.0), 0.0, 0.2)
	_tap_and_collapse(sofas, Vector3(0.05, 0.4, 0.0), _LOOK_TIME)
	var fall: Tween = _make_tween()
	fall.tween_interval(_LOOK_TIME + _COLLAPSE_AFTER)
	fall.tween_property(core, "position", Vector3(0, -1.9, 0), 0.62) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	fall.parallel().tween_callback(_burst.bind(Vector3(0, 0.0, 0), _CYAN)).set_delay(0.42)
	fall.tween_callback(core.hide)
	_play_again_after(4.1)


## Helmets collapse beside the golden toilet, which is pulled into the beam.
func _act_toilet() -> void:
	_add_bench(0.0)
	var pod := RescueBeam.create(1)
	pod.position = Vector3(1.55, 1.35, 0)
	_actors.add_child(pod)
	_add_junk("Rocket", Vector3(-1.9, 0.5, -0.5), 0.5, 0.0).show_look(JunkBody.Look.DULL)
	_add_junk("Crate", Vector3(-1.0, 0.5, -0.1), 0.3, 0.06).show_look(JunkBody.Look.DULL)
	var helmets: Array[JunkBody] = [
		_add_junk("Helmet", Vector3(0.1, 0.5, 0.35), -0.4, 0.12),
		_add_junk("Helmet", Vector3(0.95, 0.5, -0.15), -0.8, 0.18),
		_add_junk("Helmet", Vector3(0.35, 1.3, 0.1), -0.2, 0.24),
	]
	var toilet := Treasure.new()
	_place(toilet, Vector3(-0.85, 1.6, 0.1), 0.35, 0.2)
	_tap_and_collapse(helmets, Vector3(0.75, 1.1, 0.1), _POD_TIME)
	var ride: Tween = _make_tween()
	ride.tween_interval(_POD_TIME + _COLLAPSE_AFTER)
	ride.tween_property(toilet, "position", Vector3(0.75, 1.35, 0), 0.45) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	ride.parallel().tween_property(toilet, "rotation:z", -0.5, 0.45)
	ride.tween_interval(0.1)
	ride.tween_callback(toilet.leave_by.bind(pod))
	_play_again_after(6.5)


## The finger comes in and taps, the pieces light up, then they are sucked into a point.
func _tap_and_collapse(pieces: Array[JunkBody], centre: Vector3, wait: float) -> void:
	var act: Tween = _make_tween()
	act.tween_interval(wait)
	act.tween_method(_move_finger.bind(centre), 1.0, 0.0, 0.4) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	act.tween_callback(func() -> void:
		for piece: JunkBody in pieces:
			piece.show_look(JunkBody.Look.CHOSEN))
	act.tween_property(_finger, "scale", Vector2.ONE * 0.84, 0.09)
	act.tween_property(_finger, "scale", Vector2.ONE, 0.2).set_ease(Tween.EASE_OUT)
	act.tween_interval(0.12)
	act.tween_callback(func() -> void:
		for piece: JunkBody in pieces:
			piece.swell(0.2))
	act.parallel().tween_method(_move_finger.bind(centre), 0.0, 1.0, 0.3) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	act.tween_callback(func() -> void:
		for piece: JunkBody in pieces:
			piece.suck_into(centre, 0.17))
	act.tween_interval(0.15)
	act.tween_callback(_burst.bind(centre, pieces[0].type.colour))


## Away is 0 with the fingertip on the target and 1 with the hand out of sight.
func _move_finger(away: float, target: Vector3) -> void:
	var tip: Vector2 = _camera.unproject_position(target + Vector3(0, 0.1, 0.5))
	_finger.position = tip + Vector2(260, 330) * away - _FINGER_SIZE * _TIP
	_finger.rotation = -0.25 + away * 0.5
	_finger.modulate.a = 1.0 - away * away


func _play_again_after(seconds: float) -> void:
	var wait: Tween = _make_tween()
	wait.tween_interval(seconds)
	wait.tween_callback(_restart.call_deferred)


## Stops by itself when the step ends.
func _make_tween() -> Tween:
	return _actors.create_tween().set_ignore_time_scale()


func _add_junk(kind: String, at: Vector3, turn: float, wait: float) -> JunkBody:
	var piece := JunkBody.create(_types[kind])
	piece.show_look(JunkBody.Look.READY)
	_place(piece, at, turn, wait)
	return piece


## Puts a toy on the stage, where it pops up to its full size. Nothing here is moved by physics.
func _place(toy: RigidBody3D, at: Vector3, turn: float, wait: float) -> void:
	toy.freeze = true
	toy.collision_layer = 0
	toy.collision_mask = 0
	toy.position = at
	toy.rotation.y = turn
	_actors.add_child(toy)
	toy.scale = Vector3.ONE * 0.01
	_make_tween().tween_property(toy, "scale", Vector3.ONE, 0.4).set_delay(wait) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## The floor. Hole is half the width of the hatch in it, or 0 for none.
func _add_bench(hole: float) -> void:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("272f6c")
	paint.roughness = 0.6
	paint.metallic_specular = 0.25
	if hole == 0.0:
		_add_block(Vector3(_BENCH * 2.0, 0.5, _BENCH * 1.4), Vector3(0, -0.25, 0), paint)
		return
	var depth: float = _BENCH * 0.7
	for side: float in [-1.0, 1.0]:
		var beside := Vector3(side * (_BENCH + hole) / 2.0, -0.25, 0)
		var behind := Vector3(0, -0.25, side * (depth + hole) / 2.0)
		_add_block(Vector3(_BENCH - hole, 0.5, depth * 2.0), beside, paint)
		_add_block(Vector3(hole * 2.0, 0.5, depth - hole), behind, paint)
		var light: Material = Effects.glow(_CYAN)
		_add_block(Vector3(0.09, 0.09, hole * 2.0 + 0.09), Vector3(side * hole, 0.03, 0), light)
		_add_block(Vector3(hole * 2.0 + 0.09, 0.09, 0.09), Vector3(0, 0.03, side * hole), light)


func _add_block(block_size: Vector3, at: Vector3, paint: Material) -> void:
	_add_model(PanelBlock.make(block_size, 0.04 if block_size.y < 0.2 else 0.12), at).material_override = paint


func _add_model(mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = mesh
	model.position = at
	_actors.add_child(model)
	return model


## A flash, a ring and bits flying out.
func _burst(at: Vector3, colour: Color) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.455
	ring.outer_radius = 0.5
	var glow: StandardMaterial3D = Effects.glow(Color(colour.lightened(0.6), 0.95), true)
	ring.material = glow
	var hoop: MeshInstance3D = _add_model(ring, at)
	hoop.rotation.x = 0.35
	hoop.scale = Vector3.ONE * 0.2
	var white: StandardMaterial3D = Effects.glow(Color(colour.lightened(0.6), 0.99), true)
	white.albedo_texture = _SOFT
	white.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	white.billboard_keep_scale = true
	white.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var card := QuadMesh.new()
	card.material = white
	var flash: MeshInstance3D = _add_model(card, at)
	flash.scale = Vector3.ONE * 0.6
	var spread: Tween = _make_tween().set_parallel()
	spread.tween_property(flash, "scale", Vector3.ONE * 5.5, 0.3) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	spread.tween_property(white, "albedo_color:a", 0.0, 0.38).set_ease(Tween.EASE_IN)
	spread.tween_property(hoop, "scale", Vector3.ONE * 4.4, 0.45) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	spread.tween_property(glow, "albedo_color:a", 0.0, 0.45)
	var lamp := OmniLight3D.new()
	lamp.light_color = colour.lightened(0.3)
	lamp.light_energy = 3.0
	lamp.light_specular = 0.0
	lamp.omni_range = 5.0
	lamp.position = at
	_actors.add_child(lamp)
	spread.tween_property(lamp, "light_energy", 0.0, 0.5)
	_add_bits(at, colour)


func _add_bits(at: Vector3, colour: Color) -> void:
	var bit := SphereMesh.new()
	bit.radius = 0.11
	bit.height = 0.22
	bit.radial_segments = 10
	bit.rings = 5
	bit.material = Effects.glow(colour.lightened(0.35))
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(1, 0))
	var bits := CPUParticles3D.new()
	bits.mesh = bit
	bits.position = at
	bits.one_shot = true
	bits.explosiveness = 1.0
	bits.amount = 26
	bits.lifetime = 0.8
	bits.spread = 180.0
	bits.initial_velocity_min = 2.0
	bits.initial_velocity_max = 6.0
	bits.scale_amount_min = 0.4
	bits.scale_amount_curve = shrink
	_actors.add_child(bits)
	bits.emitting = true


func _add_surroundings() -> void:
	PanelLights.add_to(_view, Color("6a55c8"), Color("0e1233"))
	var star := SphereMesh.new()
	star.radius = 0.04
	star.height = 0.08
	star.radial_segments = 8
	star.rings = 4
	star.material = Effects.glow(Color("c9d2ff"))
	var stars := MultiMesh.new()
	stars.transform_format = MultiMesh.TRANSFORM_3D
	stars.mesh = star
	stars.instance_count = 60
	var dice := RandomNumberGenerator.new()
	dice.seed = 7
	for i: int in stars.instance_count:
		var way := Basis(Vector3.UP, dice.randf_range(-2.0, 1.1)) * Vector3(0, 0, -9.0)
		var spot := Vector3(way.x, dice.randf_range(-6.0, 2.5), way.z)
		stars.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * dice.randf_range(0.4, 1.3)), spot))
	var sky := MultiMeshInstance3D.new()
	sky.multimesh = stars
	_view.add_child(sky)
