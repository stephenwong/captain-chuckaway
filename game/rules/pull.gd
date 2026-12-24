class_name Pull
extends RefCounted
## How hard an implosion pulls on things near it. No physics here.

## Speed gained by something right beside the middle, in metres per second.
const STRENGTH: float = 12.0
const _REACH: float = 3.5
const _REACH_PER_PIECE: float = 0.15
## How much of an upward pull the core feels: 1 is all of it, 0 is none.
const _CORE_LIFT: float = 0.25


## The speed gained by something at a place, from a group of pieces at the given places.
static func at(place: Vector3, group: Array[Vector3]) -> Vector3:
	var toward: Vector3 = middle(group) - place
	var reach: float = _REACH + _REACH_PER_PIECE * group.size()
	if toward.length() >= reach:
		return Vector3.ZERO
	return toward.normalized() * STRENGTH * (1.0 - toward.length() / reach)


static func on_core(place: Vector3, group: Array[Vector3]) -> Vector3:
	var pull: Vector3 = at(place, group)
	if pull.y > 0.0:
		pull.y *= _CORE_LIFT
	return pull


static func middle(group: Array[Vector3]) -> Vector3:
	var total := Vector3.ZERO
	for place: Vector3 in group:
		total += place / group.size()
	return total
