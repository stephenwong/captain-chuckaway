class_name Rescue
extends RefCounted
## Finds a match to give the player when no group can move a low core to the hatch, and counts when one is due.

## A core stuck for this many turns in a row gets a rescue.
const STUCK_TURNS: int = 2
## A rescue may fail, because changing a piece also changes its shape. Each tap allows this many.
const MAX_TRIES: int = 3
## Only a core below this height gets a rescue. Higher up, digging down still helps.
const _LOW: float = 1.6
## Pieces this close to the middle of the hatch are in the way.
const _OVER_HATCH: float = 0.9
## A core this close to the middle needs no sideways pull.
const _CENTRED: float = 0.3
## The weakest pull towards the hatch that counts as help, in metres per second.
const _MIN_PULL: float = 1.0

## Rescues tried since the last tap.
var tries: int = 0
## True from a rescue until the player has been shown the match it made.
var is_unseen: bool = false
## Turns in a row that began with a low core and no group that could help it.
var _stuck_turns: int = 0


## The player used a tap, so the next rescue starts afresh.
func tapped() -> void:
	tries = 0
	is_unseen = false


## Call this as each turn begins. Returns true once the core has been stuck for long enough.
func is_due(core: Vector3, groups: Array) -> bool:
	if not is_low(core) or groups.any(func(group: Array[Vector3]) -> bool: return helps(core, group)):
		_stuck_turns = 0
		return false
	_stuck_turns += 1
	return _stuck_turns >= STUCK_TURNS


## Some pieces were changed. If that makes no useful match, the next one is due as soon as the pile settles.
func made() -> void:
	tries += 1
	is_unseen = true
	_stuck_turns = STUCK_TURNS - 1 if tries < MAX_TRIES else 0


static func is_low(core: Vector3) -> bool:
	return core.y < _LOW


## True if imploding a group clears junk over the hatch and pulls the core towards it.
static func helps(core: Vector3, group: Array[Vector3]) -> bool:
	if not group.any(func(place: Vector3) -> bool: return _is_in_the_way(core, place)):
		return false
	var aside := Vector3(core.x, 0, core.z)
	if aside.length() < _CENTRED:
		return true
	return -Pull.on_core(core, group).dot(aside.normalized()) >= _MIN_PULL


## The pieces to convert, and their new kind, so that a helpful group forms over the hatch.
## Empty if there is no way to make one.
static func pick(
	core: Vector3, places: Dictionary[int, Vector3], kinds: Dictionary[int, int], touching: Array[Vector2i]
) -> Dictionary[int, int]:
	var links: Dictionary[int, Array] = {}
	for pair: Vector2i in touching:
		if kinds[pair.x] != Groups.HEAVY and kinds[pair.y] != Groups.HEAVY:
			links.get_or_add(pair.x, []).append(pair.y)
			links.get_or_add(pair.y, []).append(pair.x)
	var starts: Array = links.keys().filter(func(id: int) -> bool: return _is_in_the_way(core, places[id]))
	starts.sort_custom(func(a: int, b: int) -> bool: return places[a].length() < places[b].length())
	for start: int in starts:
		var ids: Array[int] = _grow(start, places, links)
		var group: Array[Vector3] = []
		for id: int in ids:
			group.append(places[id])
		if ids.size() == Groups.TAP_SIZE and helps(core, group):
			var changes: Dictionary[int, int] = {}
			for id: int in ids:
				if kinds[id] != kinds[start]:
					changes[id] = kinds[start]
			if not changes.is_empty():
				return changes
	return {}


static func _is_in_the_way(core: Vector3, place: Vector3) -> bool:
	return maxf(absf(place.x), absf(place.z)) < _OVER_HATCH and place.y < core.y + 0.3


## Adds the touching pieces nearest the hatch until there are enough to tap.
static func _grow(start: int, places: Dictionary[int, Vector3], links: Dictionary[int, Array]) -> Array[int]:
	var ids: Array[int] = [start]
	while ids.size() < Groups.TAP_SIZE:
		var best: int = -1
		for id: int in ids:
			for other: int in links[id]:
				if other not in ids and (best == -1 or places[other].length() < places[best].length()):
					best = other
		if best == -1:
			break
		ids.append(best)
	return ids
