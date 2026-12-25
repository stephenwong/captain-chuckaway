class_name Curtain
extends CanvasLayer
## A hatch of chunky blades that shuts over the screen while one scene is swapped for another.

const GAME: String = "res://game/game.tscn"
const TITLE: String = "res://game/title/title.tscn"

const _BLADES: Shader = preload("res://game/ui/curtain_blades.gdshader")
const _MOVE_TIME: float = 0.35
## A new scene is slow for its first few frames. The hatch opens once a frame is this quick.
const _SMOOTH_FRAME: float = 0.034
const _FEWEST_FRAMES: int = 4
const _MOST_FRAMES: int = 24

static var _running: Curtain
## Scenes used so far. Holding on to them makes going back to one much quicker.
static var _kept: Dictionary[String, PackedScene] = {}

var _scene: String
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
	ResourceLoader.load_threaded_request(_scene)
	# The very first time, drawing the blades holds the game up. Moving only after that keeps it smooth.
	for frame: int in 2:
		await get_tree().process_frame
	await _move(0.0, 1.0)
	while ResourceLoader.load_threaded_get_status(_scene) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var next := ResourceLoader.load_threaded_get(_scene) as PackedScene
	if next != null:
		_kept[_scene] = next
		Engine.time_scale = 1.0
		get_tree().paused = false
		get_tree().change_scene_to_packed(next)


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
