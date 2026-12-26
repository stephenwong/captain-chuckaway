class_name Pile
extends Node3D
## All the junk and the core. Turns physics bodies into the plain data the rules need.

## A piece hit something. Speed is how much it lost, in metres per second.
signal junk_landed(kind: String, speed: float, at: Vector3)

const _LAYERS: int = 6
const _CORE_LAYER: int = 4
const _ROW: int = 4
const _LAYER_GAP: float = 1.25
## Pieces this much larger than life count as touching when they overlap.
const _TOUCH_SCALE: float = 1.08
## The pile steps back quickly under the finger, and comes back a little more gently.
const _DIM_TIME: float = 0.12
const _BRIGHTEN_TIME: float = 0.2

## Layers the treasure can start in, counting from the floor.
static var treasure_layers: Array[int] = [5]
## True to start it in the middle, false to start it against the far wall.
static var treasure_in_middle: bool = true

var core := Core.new()
## Null in a pile without one.
var treasure: Treasure
var beam: RescueBeam

var _types: Array[JunkType] = JunkType.load_all()
var _next_id: int = 0
## How far the junk has stepped back, from 0 to 1.
var _dim: float = 0.0
var _dimming: Tween


func _ready() -> void:
	add_child(core)
	# The paints outlive the scene, so a pile that was left while dim must not dim this one.
	JunkPaints.hush(0.0)


func _exit_tree() -> void:
	JunkPaints.hush(0.0)


## Dims all the junk except the chosen group, as if a spotlight hit that group.
func dim(is_dim: bool) -> void:
	if _dimming != null:
		_dimming.kill()
	_dimming = create_tween()
	_dimming.tween_method(_set_dim, _dim, float(is_dim), _DIM_TIME if is_dim else _BRIGHTEN_TIME) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)


func _set_dim(amount: float) -> void:
	_dim = amount
	JunkPaints.hush(amount)


## Drops in a random pile with the core buried in it. The same seed gives the same start.
func fill(pile_seed: int, with_treasure: bool = false) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = pile_seed
	var bag: Array[JunkType] = []
	for layer: int in _LAYERS:
		for x: int in _ROW:
			for z: int in _ROW:
				if layer == _CORE_LAYER and x in [1, 2] and z in [1, 2]:
					continue
				if bag.is_empty():
					# Four of each kind at a time keeps the mix even.
					for i: int in 4:
						bag.append_array(_types)
				var type: JunkType = bag.pop_at(dice.randi_range(0, bag.size() - 1))
				var turn := Basis.from_euler(Vector3(dice.randf() * TAU, dice.randf() * TAU, 0))
				add(type, Transform3D(turn, Vector3(x - 1.5, 0.7 + layer * _LAYER_GAP, z - 1.5)))
	core.position = Vector3(0, 0.7 + _CORE_LAYER * _LAYER_GAP, 0)
	if with_treasure:
		_swap_in_treasure(pile_seed)


## Swaps one piece for the treasure, on the side away from its beam. It has its own dice,
## so the rest of the pile is unchanged. It is nudged inwards, being a little too wide to fit.
func _swap_in_treasure(pile_seed: int) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([pile_seed, "treasure"])
	var side: int = dice.randi_range(0, 1) * 2 - 1
	beam = RescueBeam.create(side)
	add_child(beam)
	var spots: Array[JunkBody] = pieces().filter(func(body: JunkBody) -> bool:
		var layer: int = roundi((body.position.y - 0.7) / _LAYER_GAP)
		var across: float = body.position.x * side
		var is_there: bool = -1.0 < across and across < 0.0 if treasure_in_middle else across < -1.0
		return layer in treasure_layers and is_there and absf(body.position.z) < 1.0)
	var old: JunkBody = spots[dice.randi_range(0, spots.size() - 1)]
	var reach: float = Hold.HALF_WIDTH - Core.RADIUS - 0.05
	treasure = Treasure.new()
	treasure.position = old.position.clamp(Vector3(-reach, 0, -reach), Vector3(reach, INF, reach))
	old.free()
	add_child(treasure)


## The core and the treasure, if they are still inside.
func balls() -> Array[Core]:
	var found: Array[Core] = []
	for ball: Core in [core, treasure]:
		if ball != null and not ball.has_left:
			found.append(ball)
	return found


func balls_are_still() -> bool:
	return balls().all(func(ball: Core) -> bool: return ball.is_still())


func add(type: JunkType, at: Transform3D) -> JunkBody:
	var body: JunkBody = JunkBody.create(type)
	body.id = _next_id
	_next_id += 1
	body.transform = at
	body.landed.connect(func(speed: float) -> void:
		junk_landed.emit(body.type.kind(), speed, body.global_position))
	add_child(body)
	body.reset_physics_interpolation()
	return body


func pieces() -> Array[JunkBody]:
	var found: Array[JunkBody] = []
	for child: Node in get_children():
		var body := child as JunkBody
		if body != null and not body.is_gone:
			found.append(body)
	return found


func pick(ids: Array) -> Array[JunkBody]:
	return pieces().filter(func(body: JunkBody) -> bool: return body.id in ids)


## The name of the junk in a group, such as "crate".
func kind_of(group: Array) -> String:
	return pick(group)[0].type.kind()


func is_still() -> bool:
	return balls_are_still() and pieces().all(func(body: JunkBody) -> bool: return body.is_still())


## The kind of every piece by its ID, for the rules.
func kinds() -> Dictionary[int, int]:
	var found: Dictionary[int, int] = {}
	for body: JunkBody in pieces():
		found[body.id] = _types.find(body.type)
	return found


func places(ids: Array) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for body: JunkBody in pick(ids):
		found.append(body.position)
	return found


## Where every piece is by its ID, for the rules.
func all_places() -> Dictionary[int, Vector3]:
	var found: Dictionary[int, Vector3] = {}
	for body: JunkBody in pieces():
		found[body.id] = body.position
	return found


## Pairs of IDs that touch, for the rules.
func touching() -> Array[Vector2i]:
	var pairs: Array[Vector2i] = []
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	query.collision_mask = Layers.JUNK
	# Pieces of one kind are the same shape, so each shape is only made once.
	var shapes: Dictionary[JunkPart, Shape3D] = {}
	for body: JunkBody in pieces():
		for part: JunkPart in body.type.parts:
			if not shapes.has(part):
				shapes[part] = part.shape(_TOUCH_SCALE)
			query.shape = shapes[part]
			query.transform = body.global_transform.translated_local(part.offset * _TOUCH_SCALE)
			for hit: Dictionary in space.intersect_shape(query, 24):
				var other := hit.collider as JunkBody
				if other != null and other != body:
					pairs.append(Vector2i(body.id, other.id))
	return pairs


func nearest_to_core() -> Array[int]:
	var near: Array[JunkBody] = pieces()
	near.sort_custom(func(a: JunkBody, b: JunkBody) -> bool:
		return a.position.distance_to(core.position) < b.position.distance_to(core.position))
	var ids: Array[int] = []
	for body: JunkBody in near:
		ids.append(body.id)
	return ids


## Swaps pieces for another kind, given the new kind by ID.
func convert_pieces(changes: Dictionary[int, int]) -> void:
	for body: JunkBody in pick(changes.keys()):
		add(_types[changes[body.id]], body.transform)
		body.is_gone = true
		body.queue_free()


## Tosses every piece up a little. The core is left alone.
func jolt() -> void:
	for body: JunkBody in pieces():
		body.sleeping = false
		body.linear_velocity += Vector3(
			randf_range(-2.5, 2.5), randf_range(1.5, 4.0), randf_range(-2.5, 2.5)
		)
