class_name Groups
extends RefCounted
## Finds matching junk from a list of touching pairs. No physics here.

## Heavy junk has this kind. It never matches anything, not even itself.
const HEAVY: int = -1
const TAP_SIZE: int = 3
const CHAIN_SIZE: int = 4
## The last-resort match uses this many of the pieces nearest a core.
const LAST_RESORT_SIZE: int = 5


## Every set of touching matches, including ones and twos that are too small to tap.
## Takes the kind of each piece by its ID, and pairs of IDs that touch.
static func find(kinds: Dictionary[int, int], touching: Array[Vector2i]) -> Array[Array]:
	var links: Dictionary[int, Array] = {}
	for id: int in kinds:
		if kinds[id] != HEAVY:
			links[id] = []
	for pair: Vector2i in touching:
		if links.has(pair.x) and links.has(pair.y) and kinds[pair.x] == kinds[pair.y]:
			links[pair.x].append(pair.y)
			links[pair.y].append(pair.x)
	var clusters: Array[Array] = []
	var seen: Dictionary[int, bool] = {}
	for first: int in links:
		if seen.has(first):
			continue
		seen[first] = true
		var cluster: Array = [first]
		var next: int = 0
		while next < cluster.size():
			for other: int in links[cluster[next]]:
				if not seen.has(other):
					seen[other] = true
					cluster.append(other)
			next += 1
		clusters.append(cluster)
	return clusters


static func tappable(clusters: Array[Array]) -> Array[Array]:
	return clusters.filter(func(cluster: Array) -> bool: return cluster.size() >= TAP_SIZE)


## How many more touching matches a cluster needs before it can be tapped.
static func missing(cluster: Array) -> int:
	return maxi(TAP_SIZE - cluster.size(), 0)


## Groups that go off by themselves. Any group with a piece that was already waiting does not.
static func chaining(groups: Array[Array], waiting: Array[int]) -> Array[Array]:
	return groups.filter(func(group: Array) -> bool:
		return group.size() >= CHAIN_SIZE and not group.any(func(id: int) -> bool: return id in waiting))


## The pieces to convert, and their new kind, so that a match forms near a core.
## Empty if there are too few ordinary pieces left.
static func last_resort(kinds: Dictionary[int, int], nearest_first: Array[int]) -> Dictionary[int, int]:
	var near: Array[int] = nearest_first.filter(func(id: int) -> bool: return kinds[id] != HEAVY)
	var changes: Dictionary[int, int] = {}
	if near.size() < TAP_SIZE:
		return changes
	for id: int in near.slice(1, LAST_RESORT_SIZE):
		if kinds[id] != kinds[near[0]]:
			changes[id] = kinds[near[0]]
	return changes
