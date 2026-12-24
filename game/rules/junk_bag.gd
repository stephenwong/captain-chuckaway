class_name JunkBag
extends RefCounted
## Picks the types for one run, then deals them so each appears once before any repeats.

const TYPES_PER_RUN: int = 5

var _types: Array
var _queue: Array = []


func _init(all_types: Array) -> void:
	_types = all_types.duplicate()
	_types.shuffle()
	_types = _types.slice(0, TYPES_PER_RUN)


func peek() -> Variant:
	if _queue.is_empty():
		_queue = _types.duplicate()
		_queue.shuffle()
	return _queue.back()


func draw() -> Variant:
	peek()
	return _queue.pop_back()
