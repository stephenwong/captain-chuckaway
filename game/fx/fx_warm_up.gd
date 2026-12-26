class_name FxWarmUp
extends Node3D
## Draws every effect for a few frames as a speck in front of the camera, then removes itself.
## The phone prepares each one while the pile is still falling in, not at the first tap.

const _FRAMES: int = 4

var _frames: int = 0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = Vector3(0, 0, -10)
	scale = Vector3.ONE * 0.0005
	for kind: String in FxKinds.ALL:
		var blast := FxBlast.new()
		add_child(blast)
		blast.implode(kind, Color("20243c"), 12, 3)
		blast.skip_to_release()
	var party := FxBlast.new()
	add_child(party)
	party.celebrate(Color("20243c"), 1.0)
	var whirl := FxWhirl.new()
	add_child(whirl)
	whirl.spin(Color.BLACK, Color("20243c"), 1.0, 1.0, 1.0)
	var dust := FxDust.new()
	add_child(dust)
	dust.puff(Vector3.ZERO, Color("20243c"))


func _process(_delta: float) -> void:
	# The curtain shows a new scene bit by bit, so these may not have been drawn yet.
	if Curtain.is_shut():
		return
	_frames += 1
	if _frames > _FRAMES:
		queue_free()
