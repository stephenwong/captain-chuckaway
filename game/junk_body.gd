class_name JunkBody
extends RigidBody3D
## One piece of junk in the pile. Its look shows whether it can be tapped.

## DULL cannot go off yet, READY can be tapped, and CHOSEN is about to go off.
enum Look { DULL, READY, CHOSEN }

const _STILL_SPEED: float = 0.25

## Set by the pile. The rules know each piece by this number.
var id: int
var type: JunkType
var look: Look = Look.DULL
## True once it has been imploded, while its model is still being sucked in.
var is_gone: bool = false
var model := Node3D.new()

var _paint := StandardMaterial3D.new()
var _flash: Tween


static func create(new_type: JunkType) -> JunkBody:
	var body := JunkBody.new()
	body.type = new_type
	body.mass = new_type.mass
	body.collision_layer = Layers.JUNK
	body.collision_mask = Layers.HOLD | Layers.JUNK | Layers.GRATE | Layers.CORE
	body.angular_damp = 0.6
	var slick := PhysicsMaterial.new()
	slick.friction = 0.35
	slick.bounce = 0.05
	body.physics_material_override = slick
	body._paint.roughness = 0.5
	for part: JunkPart in new_type.parts:
		var collider := CollisionShape3D.new()
		collider.shape = part.shape()
		collider.position = part.offset
		body.add_child(collider)
		var mesh := MeshInstance3D.new()
		mesh.mesh = part.mesh
		mesh.position = part.offset
		mesh.material_override = body._paint
		body.model.add_child(mesh)
	body.add_child(body.model)
	body.show_look(Look.DULL)
	return body


func is_still() -> bool:
	return linear_velocity.length() < _STILL_SPEED


func show_look(new_look: Look) -> void:
	look = new_look
	if new_look == Look.DULL:
		_set_ghost(null)
		if _flash != null:
			_flash.kill()
			model.scale = Vector3.ONE
	_dress(new_look)


## Pulses a few times to point this piece out, even when it is buried. A faint copy then
## shows through the pile until the next implosion.
func flash() -> void:
	_set_ghost(Effects.glow(Color(type.colour.lightened(0.5), 0.5), true))
	_flash = create_tween()
	for pulse: int in 4:
		_flash.tween_callback(_dress.bind(Look.CHOSEN))
		_flash.tween_property(model, "scale", Vector3.ONE * 1.2, 0.15).set_ease(Tween.EASE_OUT)
		_flash.tween_callback(func() -> void: _dress(look))
		_flash.tween_property(model, "scale", Vector3.ONE, 0.25).set_ease(Tween.EASE_IN)


func swell(time: float) -> void:
	if _flash != null:
		_flash.kill()
	_dress(look)
	var growth: Tween = create_tween()
	growth.tween_property(model, "scale", Vector3.ONE * 1.18, time) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## Leaves the pile at once, while the model shrinks into a point.
func suck_into(point: Vector3, time: float) -> void:
	is_gone = true
	freeze = true
	collision_layer = 0
	collision_mask = 0
	if _flash != null:
		_flash.kill()
	var suck: Tween = create_tween()
	suck.tween_property(model, "global_position", point, time) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	suck.parallel().tween_property(model, "scale", Vector3.ONE * 0.08, time).set_ease(Tween.EASE_IN)
	suck.tween_callback(queue_free)


## Lights up and shakes, to answer a tap that cannot do anything.
func wobble() -> void:
	_dress(Look.CHOSEN)
	var shiver: Tween = create_tween()
	for lean: float in [0.25, -0.25, 0.15, 0.0]:
		shiver.tween_property(model, "rotation:z", lean, 0.08)
	shiver.tween_interval(0.5)
	# It may have joined a group in the meantime, so go back to however it should look now.
	shiver.tween_callback(func() -> void: _dress(look))


func _dress(as_look: Look) -> void:
	var is_dull: bool = as_look == Look.DULL
	_paint.albedo_color = type.colour.darkened(0.62) if is_dull else type.colour
	_paint.emission_enabled = not is_dull
	_paint.emission = Color.WHITE if as_look == Look.CHOSEN else type.colour
	_paint.emission_energy_multiplier = 0.6 if as_look == Look.CHOSEN else 0.25


func _set_ghost(paint: Material) -> void:
	for mesh: MeshInstance3D in model.get_children():
		mesh.material_overlay = paint
