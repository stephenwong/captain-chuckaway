class_name Title
extends MenuScreen
## The first screen: the game's name, Play, which leads to the ship, and the other menus.

## The same view as in the game, so that the backdrop fills the screen in the same way.
const _DISTANCE: float = 18.0
const _FOCUS := Vector3(0, 2.5, 0)
const _YAW: float = 0.45
const _PITCH: float = 0.1
const _POP: float = 0.5
## The start-up picture's background colour. See boot_splash in project.godot.
const _SPLASH := Color("1a1145")
const _RISE_WAIT: float = 0.2
const _RISE_TIME: float = 0.8

## True from the first time that this screen is shown after the app starts.
static var _was_shown: bool = false

var _logo_home := Vector3.ZERO
## How far the logo has risen from the middle, where the start-up picture shows it.
var _risen: float = 1.0

@onready var _stage: Node3D = %Stage
@onready var _logo: TitleLogo = %Logo
@onready var _toys: ToyDrift = %Toys
@onready var _play: Button = %Play
@onready var _captain: CaptainTalk = %Captain


## The settings come first, because the letters and the sky look at them as soon as they are ready.
func _enter_tree() -> void:
	Settings.load_all()


func _ready() -> void:
	Ship.remember_count()
	(%Backdrop as Backdrop).show_theme(Dumps.ALL[mini(Story.chapters(), Dumps.ALL.size() - 1)].theme)
	_set_up_menu()
	_play.pressed.connect(_on_play)
	_show_progress()
	_keep_fitting()
	if not _was_shown:
		_rise_from_splash()
	_was_shown = true
	_move_camera()
	_pop_in()
	Sound.play_music(&"menu")


func _process(delta: float) -> void:
	_pulse(delta, 0.022)
	_move_camera()


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if _open != null:
		Sound.ui_back()
		_open.close()
	elif not _is_leaving and not Curtain.is_running():
		get_tree().quit()


func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null and touch.pressed and _open == null:
		_toys.poke(_camera, touch.position)


func _show_progress() -> void:
	var dump: int = Story.next_dump()
	var has_progress: bool = dump != 0 or Settings.star_count() > 0
	_show_stars()
	var next: Label = %Next
	next.text = Dumps.named(dump) if dump == Dumps.SURPRISE else "Dump %d: %s" % [dump + 1, Dumps.named(dump)]
	next.visible = has_progress
	_word.offset_bottom = -74.0 if has_progress else -16.0


func _on_play() -> void:
	if Curtain.home != Curtain.TITLE:
		_leave(Curtain.home)
	else:
		_start_next()


func _leave(scene: String) -> bool:
	if not super(scene):
		return false
	_toys.collapse()
	return true


func _panel_closed() -> void:
	_logo.apply_festive()
	_show_progress()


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
	var paint: StandardMaterial3D = Looks.glow(Color(_SPLASH, 0.999))
	var sheet := QuadMesh.new()
	sheet.size = Vector2(60, 60)
	var veil: MeshInstance3D = Looks.show(_stage, sheet, paint)
	veil.position.z = -2.0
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
