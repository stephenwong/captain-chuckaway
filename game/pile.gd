class_name Pile
extends Node3D
## All dropped junk. Turns physics bodies into the plain data the rules need.


func add(type: JunkType, at: Transform3D) -> JunkBody:
	var body: JunkBody = type.build_body()
	body.transform = at
	add_child(body)
	body.reset_physics_interpolation()
	return body


func bodies() -> Array[JunkBody]:
	var result: Array[JunkBody] = []
	for child: Node in get_children():
		if not child.is_queued_for_deletion():
			result.append(child)
	return result


func has_landed() -> bool:
	return bodies().all(func(body: JunkBody) -> bool: return body.landed)


func is_still() -> bool:
	return bodies().all(func(body: JunkBody) -> bool: return body.is_still())


func has_escapee() -> bool:
	return bodies().any(func(body: JunkBody) -> bool: return body.has_escaped())


## Highest point of the junk that is still, or of the junk that is moving.
func top(still: bool) -> float:
	var highest: float = 0.0
	for body: JunkBody in bodies():
		if body.is_still() == still:
			highest = maxf(highest, body.top())
	return highest


func heights() -> Array[float]:
	var result: Array[float] = []
	for body: JunkBody in bodies():
		result.append(body.centre().y)
	return result


func solids() -> Array[Fill.Solid]:
	var result: Array[Fill.Solid] = []
	for body: JunkBody in bodies():
		result.append_array(body.type.solids(body.global_transform))
	return result


func crush(crushed: Array[JunkBody]) -> void:
	for body: JunkBody in bodies():
		body.wake()
	for body: JunkBody in crushed:
		body.queue_free()
