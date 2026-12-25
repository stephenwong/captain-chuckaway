class_name PanelToys
extends SubViewport
## One picture with every kind of junk side by side, taken once. The dump tiles are decorated with it.

const _CELL: int = 340
const _KINDS: Array[String] = ["Crate", "Toilet", "Helmet", "Rocket", "Sofa"]
## The tall and wide ones are made smaller, so that all of them fill about the same space.
const _SIZES: Array[float] = [0.9, 0.84, 0.95, 0.95, 0.86]
const _TURNS: Array[Vector3] = [
	Vector3(0.5, 0.65, 0.12), Vector3(0.45, 0.6, -0.1), Vector3(0.12, 0.45, 0.1),
	Vector3(0.35, 0.5, -0.45), Vector3(0.5, 0.55, 0.05),
]


func _init() -> void:
	size = Vector2i(_CELL * _KINDS.size(), _CELL)
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _ready() -> void:
	PanelLights.add_to(self, Color("7c88d8"), Color("39407c"))
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.size = 1.55
	camera.position = Vector3(0, 0, 10)
	add_child(camera)
	for type: JunkType in JunkType.load_all():
		var place: int = _KINDS.find(type.name)
		if place >= 0:
			_add_toy(type, place)


## The part of the picture with this kind of junk in it.
static func area_of(kind: String) -> Rect2:
	return Rect2(_KINDS.find(kind) * _CELL, 0, _CELL, _CELL)


func _add_toy(type: JunkType, place: int) -> void:
	var toy := JunkBody.create(type)
	toy.show_look(JunkBody.Look.READY)
	toy.freeze = true
	toy.collision_layer = 0
	toy.collision_mask = 0
	toy.position.x = (place - (_KINDS.size() - 1) / 2.0) * 1.55
	toy.rotation = _TURNS[place]
	add_child(toy)
	toy.scale = Vector3.ONE * _SIZES[place]
