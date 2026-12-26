class_name Ship
extends Node3D
## The crew's home between dumps, cut open like a doll's house. It lights up as the cores come home.

const _STANDS: Dictionary[StringName, Vector3] = CrewLights.PLACES
const _HOMES: Dictionary[StringName, StringName] = {
	&"bridge": &"captain", &"engine": &"pip", &"office": &"clause",
}
const _TOILET_AT := Vector3(1.65, 2.3, -0.8)
## Where the tail of a speech mark points, up from someone's feet. Pip's is over her head, clear of the cores.
const _MARKS: Dictionary[StringName, Vector3] = {
	&"captain": Vector3(0.36, 1.35, 0), &"pip": Vector3(0.0, 1.58, 0), &"clause": Vector3(0.3, 1.45, 0),
}
const _TOILET_MARK := Vector3(0.3, 1.05, 0)
const _EDGE: float = 44.0
## Space above the big button and under the top bar, in pixels.
const _GAP: float = 24.0
## Hull shown around a room in a close-up, in metres.
const _RIM: float = 0.12
const _SLIDE_TIME: float = 0.45
## The whole ship is seen for at least this long before a chat starts by itself.
const _PAUSE: float = _SLIDE_TIME + 0.35
## All twelve lights come on within three seconds. One alone takes its time.
const _LIGHTS_TIME: float = 2.6
const _SLOWEST_LIGHT: float = 0.75
## From the darkest to the brightest part of the clouds in space.
const _SPACE: Array[Color] = [Color("0b0a26"), Color("16134a"), Color("33267f"), Color("7a4fc0")]
const _SPACE_Z: float = -1500.0
const _SPOTLIGHT: Shader = preload("res://game/ship/spotlight.gdshader")

## How many cores the player has seen come home. Kept only while the app is open.
static var _seen: int = -1

## The view now, as ShipView describes it.
var _view := Vector3(0, 3.4, 0.006)
## The room in close-up, or nothing for the whole ship.
var _room: StringName = &""
## The part of the ship that stays bright in a close-up.
var _lit_room := Rect2()
var _slide: Tween
var _count: int = 0
## How far the story can be told. Smaller than the count if an earlier dump was left out.
var _reached: int = 0
## How many of the cores have their lights on. It catches up with the count one at a time.
var _shown: int = 0
var _wait: float = 0.35
var _light_time: float = _SLOWEST_LIGHT
## True for a chat that opened by itself, so the whole ship comes back after it.
var _is_greeting: bool = false
## True while a part of the story is told, and not just a line by the way.
var _is_telling: bool = false
## Chats that are waiting follow each other by themselves, so that the last one always leads to the dump on
## the big button. After one is skipped, the rest wait for a tap or the next visit.
var _has_skipped: bool = false
## How many lines each person, or empty room, has said by the way.
var _turns: Dictionary[StringName, int] = {}
var _age: float = 0.0
## The panel on top of the ship, or null.
var _open: Control
var _is_leaving: bool = false
## True while how to play is shown on the way to a game, and not just to read it.
var _is_on_the_way: bool = false

var _rooms: Dictionary[StringName, ShipRoom] = {}
var _crew: Dictionary[StringName, CrewMember] = {}
var _lights := CrewLights.new()
var _sockets := CoreSockets.new()
var _toilet := GoldenToilet.new()
var _engine := EngineGlow.new()
var _chat := ChatBox.new()
## One floats beside whoever starts the next chat, and one beside the toilet.
var _mark := SpeechMark.new()
var _toilet_mark := SpeechMark.new()
## Darkness around the room in close-up.
var _shade := ColorRect.new()

@onready var _camera: Camera3D = %Camera
@onready var _margins: MarginContainer = %Margins
@onready var _top_bar: Control = %TopBar
@onready var _back: Button = %Back
@onready var _go: Button = %Go
@onready var _word: Label = %Word
@onready var _picker: DumpPicker = %DumpPicker
@onready var _help: HelpPanel = %HelpPanel
@onready var _settings: SettingsPanel = %SettingsPanel


## Call this once the save is loaded, so the ship knows which cores are news when it first opens.
static func remember_count() -> void:
	if _seen < 0:
		_seen = Story.beaten_count()


func _ready() -> void:
	Settings.load_all()
	remember_count()
	# Everything here is moved once a frame, not by physics.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_make_space()
	_furnish()
	_add_talk()
	_go.pressed.connect(_on_go)
	_back.pressed.connect(_leave_room)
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
	_back.hide()
	# Someone who has never been here before sees every light come on.
	_show_lights(0 if "first" not in Settings.heard else mini(_seen, Story.beaten_count()))
	_refresh()
	if _shown == _count:
		_wait = _PAUSE
	_sockets.show_count(_shown)
	get_viewport().size_changed.connect(_fit)
	_margins.sort_children.connect(_fit_scene, CONNECT_DEFERRED)
	_fit()
	Sound.play_music(&"menu")


func _process(delta: float) -> void:
	_age += minf(delta, 0.05)
	_word.scale = Vector2.ONE * (1.0 + sin(_age * 3.2) * 0.018)
	for room: StringName in _HOMES:
		_lights.set_room(_HOMES[room], _rooms[room].light)
	_place_marks()
	if not Curtain.is_running() and _open == null and not _is_leaving:
		_wait -= delta
		if _wait <= 0.0:
			_carry_on()


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or _is_leaving or Curtain.is_running():
		return
	Sound.ui_back()
	if _open != null:
		_open.call(&"close")
	elif _chat.is_open():
		_chat.close()
	elif _room != &"":
		_show_room(&"")
	else:
		_is_leaving = true
		Curtain.go(Curtain.TITLE)


## The chat box comes first, so a tap only gets here while nobody is talking.
func _unhandled_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch == null or not touch.pressed or _open != null or _is_leaving:
		return
	if _shown < _count:
		_finish_lights()
		return
	var room: StringName = ShipView.room_at(ShipView.to_ship(touch.position, _view, _screen()))
	# A speech mark can stick out of its room.
	if _toilet_mark.visible and _toilet_mark.get_rect().has_point(touch.position):
		room = &"bathroom"
	elif _mark.visible and _mark.get_rect().has_point(touch.position):
		room = _HOMES.find_key(_next_speaker())
	if room != &"":
		_visit(room)
	elif _room != &"":
		Sound.ui_back()
		_show_room(&"")


## Switches on the next light. Once they are all on, the captain welcomes someone new, or the story goes on.
func _carry_on() -> void:
	if _shown < _count:
		_wait = _light_time if _shown + 1 < _count else maxf(_light_time, _PAUSE)
		_sockets.drop(_shown + 1, func() -> void:
			_show_lights(_shown + 1)
			Sound.star(1 + _shown % 3), _light_time * 0.7)
	elif "first" not in Settings.heard and not _chat.is_open():
		_is_greeting = true
		_show_room(&"bridge")
		_start_chat(Story.chat_for(&"captain", _reached, Settings.heard))
	elif not _has_skipped and _room == &"" and _next_speaker() != &"":
		var who: StringName = _next_speaker()
		_is_greeting = true
		_show_room(_HOMES.find_key(who))
		_start_chat(Story.chat_for(who, _reached, Settings.heard))


func _finish_lights() -> void:
	_wait = _PAUSE
	_sockets.show_count(_count)
	_show_lights(_count)


## Shows the ship with this many cores home.
func _show_lights(count: int) -> void:
	_shown = count
	_seen = count
	for room: StringName in _rooms:
		_rooms[room].show_count(count)
	_engine.show_count(count)


## Brings everything up to date with what is saved.
func _refresh() -> void:
	_count = Story.beaten_count()
	_reached = Story.chapters()
	_light_time = minf(_LIGHTS_TIME / maxi(_count - _shown, 1), _SLOWEST_LIGHT)
	_toilet.visible = Story.has_toilet()
	(%Stars as Label).text = "%d / %d" % [Settings.star_count(), Dumps.ALL.size() * 3]
	var dump: int = Story.next_dump()
	_word.text = "SURPRISE" if dump == Dumps.SURPRISE else "DUMP %d" % (dump + 1)
	(%Next as Label).text = "A new pile every time" if dump == Dumps.SURPRISE else Dumps.named(dump)


## Zooms in on a room, and wakes whoever lives there.
func _visit(room: StringName) -> void:
	Sound.ui_tap()
	_show_room(room)
	if room == &"bathroom" and _toilet.visible:
		var evidence: Dictionary = Story.toilet_chat(true, Settings.heard)
		if evidence.is_empty():
			_toilet.flush()
		else:
			_start_chat(evidence)
	elif room not in _HOMES:
		_chat.say(Story.room_line(room, _next_turn(room)))
	else:
		var who: StringName = _HOMES[room]
		var news: Dictionary = Story.chat_for(who, _reached, Settings.heard)
		if news.is_empty():
			_chat.say(Story.spare_line(who, _next_turn(who), Settings.heard))
		else:
			_start_chat(news)
		_crew[who].play(&"tapped")


## A chat counts as heard once it opens, so nobody is asked to hear it again.
func _start_chat(chat: Dictionary) -> void:
	_is_telling = true
	Settings.hear(chat.id)
	if chat.id == "dump_12":
		# Everyone has new things to say from here on, and starts from the first of them.
		_turns.clear()
	_chat.open(chat)


func _next_turn(who: StringName) -> int:
	var turn: int = _turns.get(who, 0)
	_turns[who] = turn + 1
	return turn


func _on_chat_closed() -> void:
	if _is_telling and not _chat.is_at_end():
		_has_skipped = true
	_is_telling = false
	if _is_greeting:
		_is_greeting = false
		_show_room(&"")


func _on_go() -> void:
	if Settings.seen_help:
		_start(Story.next_dump())
	else:
		_is_on_the_way = true
		_show_panel(_help)


func _start(dump: int) -> void:
	# The curtain ignores a new scene while it is still opening on this one.
	if _is_leaving or Curtain.is_running():
		return
	_is_leaving = true
	Game.choose(dump)
	Curtain.go(Curtain.GAME)


func _show_panel(panel: Control) -> void:
	if _open != null or _is_leaving:
		return
	_open = panel
	panel.call(&"open")


func _on_closed(panel: Control) -> void:
	if _open != panel:
		return
	_open = null
	_wait = maxf(_wait, _PAUSE)
	_refresh()
	# The stars may have been reset.
	if _count < _shown:
		_finish_lights()
		_turns.clear()
	if panel != _help:
		return
	Settings.seen_help = true
	Settings.save()
	# The first ever press of the big button stops here to explain the game, then carries on.
	if _is_on_the_way:
		_start(Story.next_dump())


## A chat would cover half of the whole ship, so it ends here.
func _leave_room() -> void:
	_chat.close()
	_show_room(&"")


## Slides to a room, or to the whole ship.
func _show_room(room: StringName) -> void:
	_room = room
	_back.visible = room != &""
	if room != &"":
		_lit_room = _close_up(room)
	else:
		_wait = maxf(_wait, _PAUSE)
	var from: Vector3 = _view
	if _slide != null:
		_slide.kill()
	_slide = create_tween().set_parallel()
	_slide.tween_property(_shade, "modulate:a", 0.0 if room == &"" else 1.0, _SLIDE_TIME)
	_slide.tween_method(func(part: float) -> void: _set_view(from.lerp(_view_of(room), part)), 0.0, 1.0, _SLIDE_TIME) \
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)


func _set_view(view: Vector3) -> void:
	_view = view
	ShipView.aim(_camera, view, _screen())
	var top_left: Vector2 = ShipView.to_screen(Vector3(_lit_room.position.x, _lit_room.end.y, 0), view, _screen())
	var end: Vector2 = ShipView.to_screen(Vector3(_lit_room.end.x, _lit_room.position.y, 0), view, _screen())
	var paint: ShaderMaterial = _shade.material
	paint.set_shader_parameter(&"screen", _screen())
	paint.set_shader_parameter(&"room", Vector4(top_left.x, top_left.y, end.x, end.y))


## What a close-up shows: the room and a little of the hull. The bridge brings the name sign above it along.
func _close_up(room: StringName) -> Rect2:
	var place: Rect2 = ShipView.ROOMS[room].grow(_RIM)
	return place if room != &"bridge" else place.expand(Vector2(0, ShipView.HULL.end.y))


## The whole ship fills the space above the big button. A room stays above the chat too.
func _view_of(room: StringName) -> Vector3:
	var place: Rect2 = ShipView.WHOLE if room == &"" else _close_up(room)
	var top: float = _top_bar.get_global_rect().end.y + _GAP / 2.0
	var bottom: float = _go.get_global_rect().position.y - _GAP / 2.0 if room == &"" else _chat.position.y
	return ShipView.fit(place, Rect2(0, top, _screen().x, bottom - top), _screen())


func _screen() -> Vector2:
	return get_viewport().get_visible_rect().size


func _place_marks() -> void:
	var is_quiet: bool = _shown == _count and not _chat.is_open() and _open == null
	var who: StringName = _next_speaker() if is_quiet else &""
	_mark.visible = who != &""
	if _mark.visible:
		_mark.point_at(_beside(_STANDS[who] + _MARKS[who]))
	_toilet_mark.visible = is_quiet and not Story.toilet_chat(_toilet.visible, Settings.heard).is_empty()
	_toilet_mark.point_at(_beside(_TOILET_AT + _TOILET_MARK))


## Whoever starts the oldest chat not heard yet, or nobody.
func _next_speaker() -> StringName:
	for who: StringName in _STANDS:
		if not Story.chat_for(who, _reached, Settings.heard).is_empty():
			return who
	return &""


func _beside(at: Vector3) -> Vector2:
	return ShipView.to_screen(at, _view, _screen())


## The stars and planets are the same as everywhere else, but the light is the crew's own.
func _make_space() -> void:
	var backdrop: Backdrop = %Backdrop
	for lamp: DirectionalLight3D in backdrop.find_children("*", "DirectionalLight3D", true, false):
		lamp.hide()
	var air := Environment.new()
	air.background_mode = Environment.BG_COLOR
	air.background_color = _SPACE[0]
	# Without this, the pictures of the rooms would not keep their colours.
	air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	air.sky = CrewLights.sky()
	air.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	air.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	air.ambient_light_energy = 0.55
	_camera.environment = air
	# Turned so that the planet with the ring hangs below the ship.
	backdrop.quaternion = Quaternion(Vector3(-0.63, -0.21, -0.72).normalized(), Vector3(-2.5, -10.4, -16).normalized())
	_add_clouds()


## A soft picture of clouds behind the stars, because this camera does not draw the backdrop's sky.
func _add_clouds() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.006
	noise.fractal_octaves = 4
	var paint := Gradient.new()
	paint.offsets = [0.2, 0.5, 0.75, 1.0] as PackedFloat32Array
	paint.colors = PackedColorArray(_SPACE)
	var clouds := NoiseTexture2D.new()
	clouds.width = 256
	clouds.height = 256
	clouds.noise = noise
	clouds.color_ramp = paint
	var look: StandardMaterial3D = Effects.glow(Color.WHITE)
	look.albedo_texture = clouds
	var there: Rect2 = ShipView.pushed_back(Rect2(-13, -12, 26, 26), _SPACE_Z)
	var sheet := QuadMesh.new()
	sheet.size = there.size
	sheet.material = look
	var card := MeshInstance3D.new()
	card.mesh = sheet
	card.position = Vector3(there.get_center().x, there.get_center().y, _SPACE_Z)
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(card)


func _furnish() -> void:
	add_child(_lights)
	for room: StringName in ShipView.ROOMS.keys() + [ShipRoom.HULL]:
		_rooms[room] = ShipRoom.create(room)
		add_child(_rooms[room])
	for who: StringName in _STANDS:
		_crew[who] = CrewMember.create(who)
		_crew[who].position = _STANDS[who]
		add_child(_crew[who])
	_toilet.position = _TOILET_AT
	for part: Node3D in [_sockets, _toilet, _engine]:
		add_child(part)


func _add_talk() -> void:
	_shade.material = ShaderMaterial.new()
	(_shade.material as ShaderMaterial).shader = _SPOTLIGHT
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.modulate.a = 0.0
	# Behind the buttons and the panels.
	for part: Control in [_chat, _toilet_mark, _mark, _shade]:
		%Screen.add_child(part)
		%Screen.move_child(part, 0)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chat.line_shown.connect(func(who: StringName) -> void: _crew[who].play(&"look"))
	_chat.closed.connect(_on_chat_closed)


## The shared button look is made for words, so an icon on top needs a little more room above it.
func _lower_icon(button: Button) -> void:
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var box: StyleBox = button.get_theme_stylebox(state).duplicate()
		box.content_margin_top += 14.0
		box.content_margin_bottom -= 6.0
		button.add_theme_stylebox_override(state, box)


## Keeps the buttons clear of the camera hole and the round corners.
func _fit() -> void:
	var clear := Rect2(Vector2.ZERO, _screen())
	if OS.has_feature("mobile"):
		var safe := Rect2(DisplayServer.get_display_safe_area())
		var to_canvas: float = clear.size.x / DisplayServer.window_get_size().x
		clear = Rect2(safe.position * to_canvas, safe.size * to_canvas)
	var after: Vector2 = _screen() - clear.end
	_margins.add_theme_constant_override("margin_left", int(_EDGE + clear.position.x))
	_margins.add_theme_constant_override("margin_top", int(_EDGE + clear.position.y))
	_margins.add_theme_constant_override("margin_right", int(_EDGE + after.x))
	_margins.add_theme_constant_override("margin_bottom", int(_EDGE + after.y))
	_fit_scene()


func _fit_scene() -> void:
	_chat.size = Vector2(_screen().x - _EDGE * 2.0, ChatBox.HEIGHT)
	_chat.position = Vector2(_EDGE, _go.get_global_rect().position.y - _GAP - ChatBox.HEIGHT)
	if _slide == null or not _slide.is_running():
		_set_view(_view_of(_room))
