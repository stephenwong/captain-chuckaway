class_name Curtain
extends CanvasLayer
## A hatch of chunky blades that shuts over the screen while one scene is swapped for another.

const GAME: String = "res://game/play/game.tscn"
const TITLE: String = "res://game/title/title.tscn"
const SHIP: String = "res://game/ship/ship.tscn"

const _BLADES: Shader = preload("res://game/ui/curtain_blades.gdshader")
const _MOVE_TIME: float = 0.35
## A new scene is slow for its first few frames. The hatch opens once a frame is this quick.
const _SMOOTH_FRAME: float = 0.034
const _FEWEST_FRAMES: int = 4
const _MOST_FRAMES: int = 24
## The first time a scene opens, this many more of its paints are drawn in each frame.
const _PAINTS_A_FRAME: int = 3
## Folders of things that a scene only asks for once it has started. They are fetched along with it.
const _ALSO: Dictionary[String, Array] = {
	SHIP: ["game/ship/pictures", "game/crew", "game/ui/pip", "game/ui/clause"],
	GAME: ["game/fx", "game/heroes", "game/world", "game/junk", "game/junk/look"],
}

## Where Home and the title's Play button go. Change this to TITLE to play without the ship.
static var home: String = SHIP

static var _running: Curtain
## Scenes used so far. Holding on to them makes going back to one much quicker.
static var _kept: Dictionary[String, PackedScene] = {}

var _scene: String
## What was fetched for the new scene, itself first. It is held until the scene has taken what it needs.
var _fetched: Array[Resource] = []
var _paint := ShaderMaterial.new()
var _is_blocking: bool = true


## Closes the curtain, changes the scene, then opens it again. Ignored if already doing so.
static func go(scene: String) -> void:
	if is_running():
		return
	Engine.time_scale = 1.0
	_running = Curtain.new()
	_running._scene = scene
	(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_running)


static func is_running() -> bool:
	return is_instance_valid(_running) and not _running.is_queued_for_deletion()


## True until the new scene is ready to be seen.
static func is_shut() -> bool:
	return is_running() and _running._is_blocking


func _init() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_paint.shader = _BLADES
	var cover := ColorRect.new()
	cover.material = _paint
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.resized.connect(func() -> void: _paint.set_shader_parameter("size", cover.size))
	add_child(cover)


func _ready() -> void:
	show_amount(0.0)
	Sound.whoosh()
	await _change_scene()
	await _wait_for_scene()
	_is_blocking = false
	await _move(1.0, 0.0)
	queue_free()


## Comes before every button and the game itself, so nothing can be pressed behind the hatch.
func _input(_event: InputEvent) -> void:
	if _is_blocking:
		get_viewport().set_input_as_handled()


## 0 is wide open and 1 is shut.
func show_amount(amount: float) -> void:
	_paint.set_shader_parameter("shut", amount)


func _change_scene() -> void:
	var files: PackedStringArray = files_for(_scene)
	_fetch(files)
	# The very first time, drawing the blades holds the game up. Moving only after that keeps it smooth.
	for frame: int in 2:
		await get_tree().process_frame
	await _move(0.0, 1.0)
	while _fetched.size() < files.size():
		await get_tree().process_frame
	var next := _fetched[0] as PackedScene
	if next == null:
		return
	var is_new: bool = not _kept.has(_scene)
	_kept[_scene] = next
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_packed(next)
	await get_tree().scene_changed
	if is_new:
		await _show_bit_by_bit(get_tree().current_scene)


## The scene itself, and then whatever else it is going to need.
static func files_for(scene: String) -> PackedStringArray:
	var files: PackedStringArray = [scene]
	for folder: String in _ALSO.get(scene, []):
		for file: String in ResourceLoader.list_directory("res://" + folder):
			# Scripts come along with the scene that uses them.
			if not file.ends_with("/") and not file.ends_with(".gd"):
				files.append("res://%s/%s" % [folder, file])
	return files


## Another thread does the loading, while the hatch closes. It gets one file at a time, because every
## thread that loads pictures keeps memory for good. Whatever is loaded already takes no time.
func _fetch(files: PackedStringArray) -> void:
	for file: String in files:
		ResourceLoader.load_threaded_request(file)
		while ResourceLoader.load_threaded_get_status(file) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		var found: Resource = ResourceLoader.load_threaded_get(file)
		_fetched.append(found)
		if found is Shader:
			# Loading only reads it. This builds it, which is slow when a scene does them all at once.
			(found as Shader).get_rid()


## The first picture with a new paint in it has to wait for that paint to be prepared.
## A few at a time keeps the hatch moving, where all of them at once would stop it for about a second.
func _show_bit_by_bit(scene: Node) -> void:
	var waiting: Dictionary[RID, Array] = _hold_back(scene)
	var shown: int = 0
	for paint: RID in waiting:
		for pair: Array in waiting[paint]:
			if is_instance_valid(pair[0]):
				pair[0].layers = pair[1]
		shown += 1
		if shown % _PAINTS_A_FRAME == 0:
			await get_tree().process_frame


## Makes every model unseen, and lists them by paint with the layers that bring each one back.
static func _hold_back(scene: Node) -> Dictionary[RID, Array]:
	var waiting: Dictionary[RID, Array] = {}
	for model: GeometryInstance3D in scene.find_children("*", "GeometryInstance3D", true, false):
		if model.get_viewport() != scene.get_viewport():
			# The small views in the menus take one picture at the start, so nothing in them may wait.
			continue
		var paint: RID = _paint_of(model)
		if not waiting.has(paint):
			waiting[paint] = []
		waiting[paint].append([model, model.layers])
		# Unlike hiding it, this gets in nobody's way.
		model.layers = 0
	return waiting


## Models that share this are prepared together.
static func _paint_of(model: GeometryInstance3D) -> RID:
	var paint: Material = model.material_override
	if paint == null and model is MeshInstance3D and (model as MeshInstance3D).get_surface_override_material_count() > 0:
		paint = (model as MeshInstance3D).get_active_material(0)
	if paint is ShaderMaterial and (paint as ShaderMaterial).shader != null:
		return (paint as ShaderMaterial).shader.get_rid()
	return paint.get_rid() if paint != null else RID()


func _wait_for_scene() -> void:
	for frame: int in _MOST_FRAMES:
		var began: int = Time.get_ticks_usec()
		await get_tree().process_frame
		if frame >= _FEWEST_FRAMES and Time.get_ticks_usec() - began < _SMOOTH_FRAME * 1_000_000.0:
			return


func _move(from: float, to: float) -> void:
	var slide: Tween = create_tween().set_ignore_time_scale()
	slide.tween_method(show_amount, from, to, _MOVE_TIME) \
		.set_ease(Tween.EASE_OUT if to == 1.0 else Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	await slide.finished
