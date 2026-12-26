class_name CrewMember
extends Node3D
## One of the crew. Their feet are at the origin and they face the player, along +Z.
## Until their model exists, their portrait or a simple figure stands in for them.

## The lowest layer comes first. Each one only takes over the parts that it moves itself,
## so a blink or a look never stops the breathing.
const MOVES: Array[StringName] = [&"idle", &"look", &"habit", &"tapped", &"blink"]
## In metres, to the very top.
const HEIGHTS: Dictionary[StringName, float] = {&"captain": 1.70, &"pip": 1.60, &"clause": 1.75}
const _PORTRAITS: Dictionary[StringName, String] = {
	&"captain": "res://game/ui/captain/proud.png",
	&"pip": "res://game/ui/pip/tired.webp",
	&"clause": "res://game/ui/clause/blank.webp",
}
const _COLOURS: Dictionary[StringName, Color] = {
	&"captain": Color("c8283c"), &"pip": Color("ee9a2c"), &"clause": Color("cfd0ee"),
}
const _INK := Color("131a33")
## How long a whole-body move takes to blend in and out, in seconds.
const _BLEND: float = 0.2
## Seconds between blinks, and between habits.
const _BLINK_GAP := Vector2(2.0, 5.5)
const _HABIT_GAP := Vector2(8.0, 15.0)

var _is_model: bool = false
## Plays the moves, or is empty when there are none.
var _tree: AnimationTree
var _known: Array[StringName] = []
var _blink_in: float = randf_range(_BLINK_GAP.x, _BLINK_GAP.y)
var _habit_in: float = randf_range(_HABIT_GAP.x, _HABIT_GAP.y)
var _look_fade: Tween


## Who is captain, pip or clause.
static func create(who: StringName) -> CrewMember:
	# Only the engine's own check works on the phone, which has just the imported files.
	var file: String = "res://game/crew/%s.glb" % who
	var model: PackedScene = (load(file) as PackedScene) if ResourceLoader.exists(file) else null
	var portrait: Texture2D = null
	if model == null and ResourceLoader.exists(_PORTRAITS[who]):
		portrait = load(_PORTRAITS[who]) as Texture2D
	return made_from(who, model, portrait)


## Uses the best of these two. Either may be missing, and a damaged file loads as nothing.
static func made_from(who: StringName, model: PackedScene, portrait: Texture2D) -> CrewMember:
	if model != null:
		return with_body(model.instantiate() as Node3D, true)
	return with_body(figure(who) if portrait == null else card(who, portrait), false)


## Someone who looks like this body, and makes whichever moves it has.
static func with_body(body: Node3D, is_model: bool) -> CrewMember:
	var crew := CrewMember.new()
	crew.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	crew._is_model = is_model
	crew.add_child(body)
	var players: Array[Node] = body.find_children("*", "AnimationPlayer", true, false)
	if not players.is_empty():
		crew._layer_moves(players[0] as AnimationPlayer)
	return crew


## Stand-in: a portrait on a standing card.
static func card(who: StringName, portrait: Texture2D) -> Node3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_texture = portrait
	# Cut out instead of see-through, so it is never drawn in the wrong order with the room's cards.
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	paint.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	paint.roughness = 1.0
	paint.metallic_specular = 0.0
	var square := QuadMesh.new()
	square.size = Vector2.ONE * HEIGHTS[who]
	square.center_offset.y = HEIGHTS[who] / 2.0
	square.material = paint
	return _stand_in(who, square)


## Stand-in: a rounded figure in their colour.
static func figure(who: StringName) -> Node3D:
	var tall: float = HEIGHTS[who]
	var head: float = tall * 0.21
	var middle: float = tall - head
	var toy := ToyMesh.new().painted(_COLOURS[who])
	toy.turned(PackedVector2Array([
		Vector2(0, 0), Vector2(0.27, 0), Vector2(0.33, 0.3), Vector2(0.27, 0.8), Vector2(0.1, middle), Vector2(0, middle),
	]))
	toy.painted(_COLOURS[who].lightened(0.35)).at(Vector3(0, middle, 0)).ball(head)
	for side: float in [-1.0, 1.0]:
		toy.painted(_INK).at(Vector3(side * 0.12, middle, head * 0.9)).ball(0.045, 12)
	var mesh: ArrayMesh = toy.finish()
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 0.45
	mesh.surface_set_material(0, paint)
	return _stand_in(who, mesh)


## False while a stand-in is showing.
func has_model() -> bool:
	return _is_model


## Plays one of the moves, or does nothing if this one is missing. Breathing never needs asking for.
func play(move: StringName) -> void:
	if not _known.has(move) or move == &"idle":
		return
	if move == &"look":
		_look_again()
		return
	if move == &"tapped" and is_playing(&"habit"):
		_tree.set(&"parameters/habit_mix/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT)
	# Starting again halfway through would make the body jump.
	if not is_playing(move):
		_tree.set("parameters/%s_mix/request" % move, AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Whether a move is going on now. Breathing and looking around always are.
func is_playing(move: StringName) -> bool:
	if not _known.has(move):
		return false
	return move in [&"idle", &"look"] or bool(_tree.get("parameters/%s_mix/active" % move))


func _process(delta: float) -> void:
	_blink_in -= delta
	_habit_in -= delta
	# The whole-body moves have eyes of their own.
	if is_playing(&"habit") or is_playing(&"tapped"):
		return
	if _blink_in <= 0.0:
		_blink_in = randf_range(_BLINK_GAP.x, _BLINK_GAP.y)
		play(&"blink")
	if _habit_in <= 0.0:
		_habit_in = randf_range(_HABIT_GAP.x, _HABIT_GAP.y)
		play(&"habit")


## Brings the head back to the middle, then looks around from the start.
func _look_again() -> void:
	if not is_inside_tree():
		return
	if _look_fade != null:
		_look_fade.kill()
	_look_fade = create_tween()
	_look_fade.tween_property(_tree, "parameters/look_mix/blend_amount", 0.0, _BLEND)
	_look_fade.tween_callback(_tree.set.bind(&"parameters/look_start/seek_request", 0.0))
	_look_fade.tween_property(_tree, "parameters/look_mix/blend_amount", 1.0, _BLEND)


## Stacks the moves in the order of MOVES, each one mixed over everything below it.
func _layer_moves(player: AnimationPlayer) -> void:
	var layers := AnimationNodeBlendTree.new()
	var top: StringName = _add_breathing(layers, player)
	for move: StringName in MOVES:
		if not player.has_animation(move):
			continue
		_known.append(move)
		if move == &"idle":
			continue
		_add_clip(layers, move, move)
		var source: StringName = move
		var mix: AnimationNode
		if move == &"look":
			source = &"look_start"
			layers.add_node(source, AnimationNodeTimeSeek.new())
			layers.connect_node(source, 0, move)
			mix = AnimationNodeBlend2.new()
		else:
			mix = _once(0.0 if move == &"blink" else _BLEND)
		mix.filter_enabled = true
		var clip: Animation = player.get_animation(move)
		for track: int in clip.get_track_count():
			# The import gives every bone that a move leaves alone a track with one key. Those would stop the breathing.
			if clip.track_get_key_count(track) > 1:
				mix.set_filter_path(clip.track_get_path(track), true)
		var mixed: StringName = StringName(move + "_mix")
		layers.add_node(mixed, mix)
		layers.connect_node(mixed, 0, top)
		layers.connect_node(mixed, 1, source)
		top = mixed
	layers.connect_node(&"output", 0, top)
	_tree = AnimationTree.new()
	_tree.tree_root = layers
	player.add_sibling(_tree)
	_tree.anim_player = _tree.get_path_to(player)
	if _known.has(&"look"):
		_tree.set(&"parameters/look_mix/blend_amount", 1.0)


## The bottom layer. A model that cannot breathe gets an empty move, so the others still work.
func _add_breathing(layers: AnimationNodeBlendTree, player: AnimationPlayer) -> StringName:
	var clip: StringName = &"idle"
	if not player.has_animation(clip):
		var still := AnimationLibrary.new()
		still.add_animation(&"still", Animation.new())
		player.add_animation_library(&"crew", still)
		clip = &"crew/still"
	_add_clip(layers, &"idle", clip)
	return &"idle"


func _add_clip(layers: AnimationNodeBlendTree, called: StringName, clip: StringName) -> void:
	var node := AnimationNodeAnimation.new()
	node.animation = clip
	layers.add_node(called, node)


func _once(blend: float) -> AnimationNodeOneShot:
	var shot := AnimationNodeOneShot.new()
	shot.fadein_time = blend
	shot.fadeout_time = blend
	return shot


## Gives a plain shape a slow breath, a slow look around and a squash when tapped.
static func _stand_in(who: StringName, mesh: Mesh) -> Node3D:
	var whole := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh
	whole.add_child(body)
	var moves := AnimationLibrary.new()
	var one := Vector3.ONE
	# Different heights breathe at different speeds, so the crew never move in step.
	var breath: float = HEIGHTS[who] * 1.9
	moves.add_animation(&"idle", _swing(^"Body:scale", [one, Vector3(0.992, 1.014, 0.992), one], breath, true))
	moves.add_animation(&"look", _swing(
		^"Body:rotation", [Vector3.ZERO, Vector3(0, 0.16, 0), Vector3.ZERO, Vector3(0, -0.16, 0), Vector3.ZERO], breath * 2.3, true
	))
	moves.add_animation(&"tapped", _swing(
		^"Body:scale", [one, Vector3(1.09, 0.88, 1.09), Vector3(0.95, 1.07, 0.95), one], 0.55, false
	))
	var player := AnimationPlayer.new()
	player.add_animation_library(&"", moves)
	whole.add_child(player)
	return whole


## A smooth move through these values, evenly spaced.
static func _swing(path: NodePath, values: Array[Vector3], length: float, is_repeating: bool) -> Animation:
	var move := Animation.new()
	move.length = length
	move.loop_mode = Animation.LOOP_LINEAR if is_repeating else Animation.LOOP_NONE
	var track: int = move.add_track(Animation.TYPE_VALUE)
	move.track_set_path(track, path)
	move.track_set_interpolation_type(track, Animation.INTERPOLATION_CUBIC)
	for i: int in values.size():
		move.track_insert_key(track, length * i / (values.size() - 1), values[i])
	return move
