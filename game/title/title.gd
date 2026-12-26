class_name Title
extends Node3D
## The first screen: the game's name, Play, which leads to the ship, and the other menus.

## The same view as in the game, so that the backdrop fills the screen in the same way.
const _DISTANCE: float = 18.0
const _FOCUS := Vector3(0, 2.5, 0)
const _YAW: float = 0.45
const _PITCH: float = 0.1
const _EDGE: float = 44.0
const _POP: float = 0.5
## The start-up picture's background colour. See boot_splash in project.godot.
const _SPLASH := Color("1a1145")
const _RISE_WAIT: float = 0.2
const _RISE_TIME: float = 0.8

## True from the first time that this screen is shown after the app starts.
static var _was_shown: bool = false

var _age: float = 0.0
## The panel on top of the menu, or null.
var _open: Control
var _is_leaving: bool = false
## True while how to play is shown on the way to a game, and not just to read it.
var _is_on_the_way: bool = false
var _logo_home := Vector3.ZERO
## How far the logo has risen from the middle, where the start-up picture shows it.
var _risen: float = 1.0

@onready var _camera: Camera3D = %Camera
@onready var _stage: Node3D = %Stage
@onready var _logo: TitleLogo = %Logo
@onready var _toys: ToyDrift = %Toys
@onready var _margins: MarginContainer = %Margins
@onready var _top_bar: Control = %TopBar
@onready var _play: Button = %Play
@onready var _captain: CaptainTalk = %Captain
@onready var _word: Label = %Word
@onready var _picker: DumpPicker = %DumpPicker
@onready var _help: HelpPanel = %HelpPanel
@onready var _settings: SettingsPanel = %SettingsPanel


## The settings come first, because the letters and the sky look at them as soon as they are ready.
func _enter_tree() -> void:
	Settings.load_all()


func _ready() -> void:
	Ship.remember_count()
	# Everything here is moved once a frame, not by physics.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	(%Backdrop as Backdrop).show_theme(Dumps.ALL[mini(Story.chapters(), Dumps.ALL.size() - 1)].theme)
	_play.pressed.connect(_on_play)
	(%Dumps as Button).pressed.connect(_show_panel.bind(_picker))
	(%Surprise as Button).pressed.connect(_start.bind(Dumps.SURPRISE))
	(%Help as Button).pressed.connect(_show_panel.bind(_help))
	(%Settings as Button).pressed.connect(_show_panel.bind(_settings))
	_picker.picked.connect(_start)
	for panel: Control in [_picker, _help, _settings]:
		panel.connect(&"closed", _on_closed.bind(panel))
	_word.resized.connect(func() -> void: _word.pivot_offset = _word.size / 2.0)
	for button: Button in [%Dumps, %Surprise, %Help]:
		_lower_icon(button)
	_show_progress()
	get_viewport().size_changed.connect(_fit)
	_margins.sort_children.connect(_fit_scene, CONNECT_DEFERRED)
	_fit()
	if not _was_shown:
		_rise_from_splash()
	_was_shown = true
	_move_camera()
	_pop_in()
	Sound.play_music(&"menu")


func _process(delta: float) -> void:
	_age += minf(delta, 0.05)
	_word.scale = Vector2.ONE * (1.0 + sin(_age * 3.2) * 0.022)
	_move_camera()


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if _open != null:
		Sound.ui_back()
		_open.call(&"close")
	elif not _is_leaving and not Curtain.is_running():
		get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null and touch.pressed and _open == null:
		_toys.poke(_camera, touch.position)


func _show_progress() -> void:
	var dump: int = Story.next_dump()
	var has_progress: bool = dump != 0 or Settings.star_count() > 0
	(%Stars as Label).text = "%d / %d" % [Settings.star_count(), Dumps.ALL.size() * 3]
	var next: Label = %Next
	next.text = Dumps.named(dump) if dump == Dumps.SURPRISE else "Dump %d: %s" % [dump + 1, Dumps.named(dump)]
	next.visible = has_progress
	_word.offset_bottom = -74.0 if has_progress else -16.0


## The shared button look is made for words, so an icon on top needs a little more room above it.
func _lower_icon(button: Button) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var box: StyleBox = button.get_theme_stylebox(state).duplicate()
		box.content_margin_top += 14.0
		box.content_margin_bottom -= 6.0
		button.add_theme_stylebox_override(state, box)


func _on_play() -> void:
	if Curtain.home != Curtain.TITLE:
		_leave(Curtain.home)
	elif Settings.seen_help:
		_start(Story.next_dump())
	else:
		_is_on_the_way = true
		_show_panel(_help)


func _start(dump: int) -> void:
	if _leave(Curtain.GAME):
		Game.choose(dump)


## Returns false if it is too soon to go.
func _leave(scene: String) -> bool:
	# The curtain ignores a new scene while it is still opening on this one.
	if _is_leaving or Curtain.is_running():
		return false
	_is_leaving = true
	_toys.collapse()
	Curtain.go(scene)
	return true


func _show_panel(panel: Control) -> void:
	if _open != null or _is_leaving:
		return
	_open = panel
	panel.call(&"open")


func _on_closed(panel: Control) -> void:
	if _open != panel:
		return
	_open = null
	_logo.apply_festive()
	_show_progress()
	if panel != _help:
		return
	Settings.seen_help = true
	Settings.save()
	# The first ever press of Play stops here to explain the game, then carries on.
	if _is_on_the_way:
		_start(Story.next_dump())


## Drifts slowly around the middle of the view.
func _move_camera() -> void:
	var yaw: float = _YAW + sin(_age * 0.11) * 0.16
	var pitch: float = _PITCH + sin(_age * 0.17) * 0.035
	var turn: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -pitch)
	_camera.transform = Transform3D(turn, _FOCUS + turn * Vector3(0, 0, _DISTANCE))
	_logo.position = Vector3(0, _logo_home.y * _risen, 0)
	_logo.rotation = Vector3(-0.1 + sin(_age * 0.6) * 0.035, sin(_age * 0.43) * 0.1, 0)


## Carries on from the start-up picture: its colour fades away while the logo moves up.
func _rise_from_splash() -> void:
	_logo.start_whole()
	_toys.wait(_RISE_WAIT + _RISE_TIME * 0.6)
	_risen = 0.0
	var paint: StandardMaterial3D = Effects.glow(Color(_SPLASH, 0.999))
	var sheet := QuadMesh.new()
	sheet.size = Vector2(60, 60)
	sheet.material = paint
	var veil := MeshInstance3D.new()
	veil.mesh = sheet
	veil.position.z = -2.0
	_stage.add_child(veil)
	var rise: Tween = create_tween()
	rise.tween_interval(_RISE_WAIT)
	rise.tween_property(self, "_risen", 1.0, _RISE_TIME).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_BACK)
	rise.parallel().tween_property(paint, "albedo_color:a", 0.0, _RISE_TIME)
	rise.tween_callback(veil.queue_free)


func _pop_in() -> void:
	var delay: float = 0.75
	for part: Control in [_play, %Dumps, %Surprise, %Help, _top_bar]:
		part.modulate.a = 0.0
		var pop: Tween = part.create_tween()
		pop.tween_interval(delay)
		if part is Button:
			# Not to be pressed before it can be seen, or a second tap on Home would start a game.
			part.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pop.tween_callback(part.set_mouse_filter.bind(Control.MOUSE_FILTER_STOP))
		pop.tween_property(part, "modulate:a", 1.0, 0.06)
		if part is Button:
			part.pivot_offset_ratio = Vector2.ONE * 0.5
			pop.parallel().tween_property(part, "scale", Vector2.ONE, _POP).from(Vector2.ONE * 0.4) \
				.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		delay += 0.09
	_captain.pop_up(delay)


func _fit() -> void:
	var edges: Array[float] = [_EDGE, _EDGE, _EDGE, _EDGE]
	if OS.has_feature("mobile"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var window := Vector2(DisplayServer.window_get_size())
		var to_canvas: float = get_viewport().get_visible_rect().size.x / window.x
		edges[0] += safe.position.x * to_canvas
		edges[1] += safe.position.y * to_canvas
		edges[2] += (window.x - safe.end.x) * to_canvas
		edges[3] += (window.y - safe.end.y) * to_canvas
	for i: int in 4:
		var side: String = ["margin_left", "margin_top", "margin_right", "margin_bottom"][i]
		_margins.add_theme_constant_override(side, int(edges[i]))
	_fit_scene()


## Puts the logo under the top bar and the core halfway between the logo and the captain.
func _fit_scene() -> void:
	var view: Vector2 = get_viewport().get_visible_rect().size
	var metres: float = 2.0 * _DISTANCE * tan(deg_to_rad(_camera.fov / 2.0)) / view.x
	var top: float = _top_bar.get_global_rect().end.y
	var play_top: float = _play.get_global_rect().position.y
	var captain_top: float = _captain.top()
	var free: float = play_top - top
	var logo_size: float = minf(view.x * metres * 0.9 / TitleLogo.SIZE.x, free * metres * 0.6 / TitleLogo.SIZE.y)
	var logo_pixels: float = TitleLogo.SIZE.y * logo_size / metres
	var logo_middle: float = top + free * 0.05 + logo_pixels / 2.0
	var core_middle: float = lerpf(logo_middle + logo_pixels / 2.0, captain_top, 0.55)
	_logo.scale = Vector3.ONE * logo_size
	_logo_home = Vector3(0, (view.y / 2.0 - logo_middle) * metres, 0)
	_toys.position = Vector3(0, (view.y / 2.0 - core_middle) * metres, -1.0)
	_toys.fit((play_top - logo_middle - logo_pixels / 2.0) * metres)
