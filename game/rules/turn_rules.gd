class_name TurnRules
extends RefCounted
## Decisions made after each drop: settled, full, crushed or overflowing. No physics here.

enum Rim { CLEAR, WAIT, OVERFLOW }

const CRUSH_POINT: float = 0.5
## Once a crush has started a chain, layers this full are crushed too.
const CHAIN_POINT: float = 0.4
## This many layers at the chain point set themselves off, so buried layers never get stuck.
const CHAIN_LAYERS: int = 3
const SETTLE_LIMIT: float = 2.0
const LANDING_LIMIT: float = 5.0
const RIM_LIMIT: float = 5.0
const RIM_HEIGHT: float = Fill.LAYERS * Fill.LAYER_HEIGHT
## Warn when there is barely room for one more crate.
const WARNING_ROOM: float = 1.3


## The time counts from the first landing, or from the drop if the piece never lands.
static func is_settled(landed: bool, still: bool, waited: float) -> bool:
	return waited >= LANDING_LIMIT or (landed and (still or waited >= SETTLE_LIMIT))


## How full a layer must be to crush, given how many crushes this turn has already had.
static func crush_point(chain: int) -> float:
	return CHAIN_POINT if chain > 0 else CRUSH_POINT


static func full_layers(fills: Array[float], chain: int) -> Array[int]:
	var full: Array[int] = []
	for layer: int in fills.size():
		if fills[layer] >= crush_point(chain):
			full.append(layer)
	if full.is_empty() and _nearly_full(fills) >= CHAIN_LAYERS:
		# Crush only the fullest, so the others follow as a chain.
		full.append(fills.find(fills.max()))
	return full


static func _nearly_full(fills: Array[float]) -> int:
	return fills.filter(func(fill: float) -> bool: return fill >= CHAIN_POINT).size()


## Positions in the list of the objects whose centre height is inside one of the layers.
static func in_layers(heights: Array[float], layers: Array[int]) -> Array[int]:
	var found: Array[int] = []
	for i: int in heights.size():
		if floori(heights[i] / Fill.LAYER_HEIGHT) in layers:
			found.append(i)
	return found


static func is_near_rim(top: float) -> bool:
	return top >= RIM_HEIGHT - WARNING_ROOM


static func check_rim(still_top: float, moving_top: float, escaped: bool, waited: float) -> Rim:
	if escaped or still_top > RIM_HEIGHT:
		return Rim.OVERFLOW
	if moving_top > RIM_HEIGHT:
		return Rim.OVERFLOW if waited >= RIM_LIMIT else Rim.WAIT
	return Rim.CLEAR
