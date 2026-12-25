class_name Implosion
extends Node
## Collapses groups of junk: they swell, vanish into a point and drag in whatever is near.

## A group has begun to swell and is about to collapse into its middle.
signal gathering(at: Vector3, kind: String, colour: Color, size: int)
signal blasted(at: Vector3, colour: Color, size: int)
signal finished(biggest: int)

## A group swells for this long before it collapses. The implode sound is timed to match.
const SWELL: float = 0.14
const _SUCK_TIME: float = 0.16

var _groups: Array[Array] = []
var _swell_left: float = 0.0

@onready var _pile: Pile = %Pile


func _physics_process(delta: float) -> void:
	if _groups.is_empty():
		return
	_swell_left -= delta
	if _swell_left <= 0.0:
		_collapse()


## Takes groups of piece IDs.
func start(groups: Array[Array]) -> void:
	_swell_left = SWELL
	for group: Array in groups:
		var bodies: Array[JunkBody] = _pile.pick(group)
		_groups.append(bodies)
		for body: JunkBody in bodies:
			body.show_look(JunkBody.Look.CHOSEN)
			body.swell(SWELL)
		if not bodies.is_empty():
			var type: JunkType = bodies[0].type
			gathering.emit(Pull.middle(_places(bodies)), type.name.to_lower(), type.colour, bodies.size())


## Stops a collapse that has not happened yet.
func cancel() -> void:
	_groups.clear()


func _collapse() -> void:
	var biggest: int = 0
	for group: Array in _groups:
		biggest = maxi(biggest, group.size())
		var places: Array[Vector3] = _places(group)
		var middle: Vector3 = Pull.middle(places)
		for body: JunkBody in group:
			body.suck_into(middle, _SUCK_TIME)
		_pull_in(places)
		blasted.emit(middle, (group[0] as JunkBody).type.colour, group.size())
	_groups.clear()
	finished.emit(biggest)


func _places(group: Array) -> Array[Vector3]:
	var places: Array[Vector3] = []
	for body: JunkBody in group:
		places.append(body.global_position)
	return places


## Sleeping junk can otherwise hang in the air, so everything is woken too.
func _pull_in(places: Array[Vector3]) -> void:
	for ball: Core in _pile.balls():
		ball.sleeping = false
		ball.linear_velocity += ball.pull_from(places)
	for body: JunkBody in _pile.pieces():
		body.sleeping = false
		body.linear_velocity += Pull.at(body.global_position, places)
