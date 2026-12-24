class_name Pile
extends Node3D
## All the junk and the core. Turns physics bodies into the plain data the rules need.

const _LAYERS: int = 6
const _CORE_LAYER: int = 4
const _ROW: int = 4
const _LAYER_GAP: float = 1.25
## Pieces this much larger than life count as touching when they overlap.
const _TOUCH_SCALE: float = 1.08

var core := Core.new()

var _types: Array[JunkType] = JunkType.load_all()
var _next_id: int = 0


func _ready() -> void:
	add_child(core)


## Drops in a random pile with the core buried in it. The same seed gives the same start.
func fill(pile_seed: int) -> void:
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


func add(type: JunkType, at: Transform3D) -> JunkBody:
	var body: JunkBody = JunkBody.create(type)
	body.id = _next_id
	_next_id += 1
	body.transform = at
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


func is_still() -> bool:
	return core.is_still() and pieces().all(func(body: JunkBody) -> bool: return body.is_still())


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
	for body: JunkBody in pieces():
		for part: JunkPart in body.type.parts:
			query.shape = part.shape(_TOUCH_SCALE)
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
