class_name Hud
extends Control
## Taps left, goals, messages, menu and result. Reports presses, decides nothing.

signal replay_pressed
signal next_pressed
signal home_pressed
signal leave_pressed

const _EDGE: int = 30
const _BANNER_GAP: float = 46.0
## The curtain is still opening for this long, so nothing would be seen.
const _CURTAIN_TIME: float = 0.4
## The captain talks for this long before a dump, unless the player starts first.
const _INTRO_TIME: float = 3.0
const _CREAM := Color("fff4df")
## Burst colours behind the banners, by how long the chain is. Cyan is only for the core and gold only for the toilet.
const _CHAIN_COLOURS: Array[Color] = [Color("ff8a2b"), Color("ff4f7a"), Color("9b5cff"), Color("3f7bff")]
const _CORE := Color("6ff0ff")
const _GOLD := Color("ffd23c")

## Results shown since the app opened, so the crew do not repeat themselves.
static var _results: int = 0

var _dump: int = Dumps.SURPRISE
var _spare_taps: int = 0
var _taps_left: int = -1
var _is_core_out: bool = false
## The stars this dump already had before this try.
var _old_stars: int = 0
## True when the big button on the results leads to the ship and not to the next pile.
var _is_going_home: bool = false
var _fade: Tween
var _menu_fade: Tween
var _intro_move: Tween

@onready var _margins: MarginContainer = %Margins
@onready var _play: Control = %Play
@onready var _taps: TapsCard = %TapsCard
@onready var _message: Label = %Message
@onready var _message_pill: Control = %MessagePill
@onready var _banner: Banner = %Banner
@onready var _sparks: UiConfetti = %Sparks
@onready var _group: GroupPill = %GroupPill
@onready var _help: HelpHint = %Help
@onready var _intro: Control = %Intro
@onready var _intro_words: Label = $Intro/Pill/Words
@onready var _menu: Control = %Menu
@onready var _settings: SettingsPanel = %SettingsPanel
@onready var _result: ResultCard = %Result
@onready var _core_goal: GoalRow = %CoreGoal
@onready var _taps_goal: GoalRow = %TapsGoal
@onready var _toilet_goal: GoalRow = %ToiletGoal


func _ready() -> void:
	for button: Button in [%Replay, %ReplayAgain]:
		button.pressed.connect(replay_pressed.emit)
	for button: Button in [%Home, %HomeAgain]:
		button.pressed.connect(home_pressed.emit)
	(%Next as Button).pressed.connect(func() -> void: (home_pressed if _is_going_home else next_pressed).emit())
	(%OpenMenu as Button).pressed.connect(_open_menu)
	(%CloseMenu as Button).pressed.connect(_close_menu)
	(%OpenSettings as Button).pressed.connect(_open_settings)
	_settings.closed.connect(_open_menu)
	(%Leave as Button).pressed.connect(leave_pressed.emit)
	for part: Control in [
			_message_pill, _intro, %MenuCard, %Leave, %Next, %ReplayAgain, %HomeAgain, %OpenMenu, %Goals, %DumpTitle]:
		_grow_from_middle(part)
	get_viewport().size_changed.connect(_avoid_notches)
	_avoid_notches()


## The first touch ends the introduction, and still reaches whatever is under it.
func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null and touch.pressed and _intro.visible:
		_end_intro()


## The phone's back button steps back one screen at a time.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or not is_node_ready() or Curtain.is_running():
		return
	if _result.visible:
		home_pressed.emit()
	elif _settings.visible:
		# The settings look after the back button themselves.
		return
	elif _menu.visible:
		_close_menu()
	elif not (%OpenMenu as Button).disabled:
		_open_menu()


## Called once at the start. Spare taps is how many must be left for the second star.
func setup(title: String, dump: int, spare_taps: int, has_treasure: bool) -> void:
	_dump = dump
	_spare_taps = spare_taps
	_old_stars = 0 if dump == Dumps.SURPRISE else Settings.stars_for(dump).count(true)
	(%DumpNumber as Label).text = "Dump %d" % (dump + 1)
	(%DumpNumber as Label).visible = dump != Dumps.SURPRISE
	_taps_goal.words = "Finish with %d taps left" % spare_taps
	(%StarTaps as ResultStar).set_words("%d+ taps left" % spare_taps)
	_toilet_goal.visible = has_treasure
	if not Settings.seen_help or (dump == 0 and not Settings.stars_for(0)[0]):
		_help.start()
	_introduce(CrewLines.before(dump, _help.visible))
	_come_in(title)


func _introduce(line: Dictionary) -> void:
	if line.is_empty():
		return
	# A slow phone could use up all of his time behind the curtain.
	while Curtain.is_shut():
		await get_tree().process_frame
	($Intro/Face as TextureRect).texture = CaptainTalk.find_face(line.who, line.mood)
	# The last two words stay together, so that neither is left alone on a line.
	var words: String = line.words
	_intro_words.text = words.left(words.rfind(" ")) + "\u00a0" + words.get_slice(" ", words.get_slice_count(" ") - 1)
	_intro.modulate.a = 0.0
	_intro.show()
	_intro_move = create_tween()
	_intro_move.tween_property(_intro, "modulate:a", 1.0, 0.12).set_delay(_CURTAIN_TIME + 0.3)
	_intro_move.parallel().tween_property(_intro, "scale", Vector2.ONE, 0.4).from(Vector2.ONE * 0.6) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK).set_delay(_CURTAIN_TIME + 0.3)
	_intro_move.tween_callback(_end_intro).set_delay(_INTRO_TIME)


func _end_intro() -> void:
	_intro_move.kill()
	_intro_move = create_tween()
	_intro_move.tween_property(_intro, "modulate:a", 0.0, 0.2)
	_intro_move.tween_callback(_intro.hide)


## The group under the finger, such as 6 and "crate". A count of 0 means nothing is pressed.
func show_group(count: int, kind: String) -> void:
	_group.show_group(count, kind)
	if count > 0:
		hide_banner()


## Cheers for one tap on a big group.
func show_big(count: int) -> void:
	var is_huge: bool = count >= 10
	_show_banner(
		"HUGE!" if is_huge else "Big one!", "%d in one tap" % count, 230 if is_huge else 180,
		_CREAM, _CHAIN_COLOURS[1 if is_huge else 0]
	)
	_cheer(count * 3, _CHAIN_COLOURS[1 if is_huge else 0])


func show_taps(left: int) -> void:
	if left < _taps_left and _help.visible:
		_help.finish()
		Settings.seen_help = true
		Settings.save()
	_taps_left = left
	_taps.show_left(left)
	_mark_taps_goal()


func show_message(text: String) -> void:
	_message.text = text
	_message_pill.modulate.a = 1.0
	if _fade != null:
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_message_pill, "scale", Vector2.ONE, 0.3).from(Vector2.ONE * 0.8) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	_fade.tween_property(_message_pill, "modulate:a", 0.0, 0.4).set_delay(1.4)


func show_chain(chain: int, reason: String) -> void:
	var step: int = clampi(chain - 2, 0, _CHAIN_COLOURS.size() - 1)
	_show_banner("x%d" % chain, reason, 225 + step * 15, _CREAM, _CHAIN_COLOURS[step])
	_cheer(16 + step * 14, _CHAIN_COLOURS[step])


## Kind is the name of the junk that is flashing.
func show_rescue(kind: String) -> void:
	_show_banner("Need a hand?", "Tap the flashing %ss" % kind, 150, _CREAM, _CHAIN_COLOURS[1])


## Also lights or crosses out the goal that this is about.
func show_saved(title: String, reason: String = "") -> void:
	var words: Color = _CREAM
	var splat: Color = _CHAIN_COLOURS[3]
	if title.begins_with("Core"):
		_is_core_out = true
		_meet(_core_goal)
		_mark_taps_goal()
		words = _CORE
	elif title.begins_with("Beamed"):
		_meet(_toilet_goal)
		words = _GOLD
		splat = _CHAIN_COLOURS[2]
	else:
		_toilet_goal.mark(GoalRow.Is.LOST)
	_show_banner(title, reason, 160 if title.length() < 12 else 128, words, splat)


func show_stay() -> void:
	_show_banner("Toilet too?", "Keep tapping, or leave now", 160, _GOLD, _CHAIN_COLOURS[2])


func show_leave(is_shown: bool) -> void:
	var leave: Button = %Leave
	# Hiding a button that is held down would press it, so it is switched off first.
	leave.disabled = not is_shown
	leave.visible = is_shown
	if is_shown:
		leave.create_tween().tween_property(leave, "scale", Vector2.ONE, 0.4).from(Vector2.ONE * 0.5) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func hide_play() -> void:
	(%OpenMenu as Button).disabled = true
	_play.create_tween().tween_property(_play, "modulate:a", 0.0, 0.2)
	if _settings.visible:
		_settings.close()
	_menu.hide()
	get_tree().paused = false
	_help.hide()
	_intro.hide()


## Stars are core out, enough taps left and toilet saved. Has stayed means tapping on after the core was safe.
func show_result(
		run: LevelRun, stars: Array[bool], biggest_group: int, has_next: bool, is_flushed: bool, has_stayed: bool
) -> void:
	hide_play()
	hide_banner()
	var new_stars: int = 0
	var missing: int = 3 - stars.count(true)
	if _dump != Dumps.SURPRISE:
		new_stars = Settings.stars_for(_dump).count(true) - _old_stars
		missing = 3 - Settings.stars_for(_dump).count(true)
	var line: Dictionary = _pick_line(run, stars, biggest_group, is_flushed, has_stayed)
	# The story is told on the ship, so a new core goes there first.
	_is_going_home = _is_new_core(run)
	_result.present(run, stars, biggest_group, has_next, _is_going_home, new_stars, missing, line)


## A core stays news until the ship has told its part of the story, however often its dump is played again.
## It is never news without a ship to go and look at.
func _is_new_core(run: LevelRun) -> bool:
	return run.won and _dump != Dumps.SURPRISE and Curtain.home == Curtain.SHIP \
		and Story.has_new_chapter(Story.chapters(), Settings.heard)


## What one of the crew says about this try.
func _pick_line(
		run: LevelRun, stars: Array[bool], biggest_group: int, is_flushed: bool, has_stayed: bool
) -> Dictionary:
	_results += 1
	return CrewLines.result(
		run, stars, biggest_group, is_flushed, has_stayed, _is_new_core(run), Story.beaten_count(), _results - 1)


func hide_banner() -> void:
	_banner.clear()


func _show_banner(title: String, reason: String, title_size: int, words: Color, splat: Color) -> void:
	_banner.pop(title, reason, title_size, words, splat)


## Paper scraps fly out from behind the banner.
func _cheer(count: int, colour: Color) -> void:
	var from := Vector2(size.x / 2.0, _banner.offset_top + 130.0)
	_sparks.burst(from, count, 1500.0, [colour, colour.lightened(0.35), _CREAM] as Array[Color])


func _meet(goal: GoalRow) -> void:
	if goal.state == GoalRow.Is.MET:
		return
	goal.mark(GoalRow.Is.MET)
	_sparks.burst(goal.star_centre() - _sparks.global_position, 18, 620.0, [_GOLD, _CREAM] as Array[Color])


## Too few taps loses this star. It only counts as earned once the core is out.
func _mark_taps_goal() -> void:
	if _taps_left < _spare_taps:
		_taps_goal.mark(GoalRow.Is.LOST)
	elif _is_core_out:
		_meet(_taps_goal)


## Keeps the middle in place when a part is scaled, whatever its size becomes.
func _grow_from_middle(part: Control) -> void:
	part.resized.connect(func() -> void: part.pivot_offset = part.size / 2.0)
	part.pivot_offset = part.size / 2.0


func _close_menu() -> void:
	get_tree().paused = false
	_fade_menu(0.0).tween_callback(_menu.hide)


func _exit_tree() -> void:
	get_tree().paused = false


func _fade_menu(to: float) -> Tween:
	if _menu_fade != null:
		_menu_fade.kill()
	# The menu itself carries on while the game is paused.
	_menu_fade = _menu.create_tween()
	_menu_fade.tween_property(_menu, "modulate:a", to, 0.12)
	return _menu_fade


func _open_menu() -> void:
	get_tree().paused = true
	_menu.show()
	_menu.modulate.a = 0.0
	_fade_menu(1.0)
	var card: Control = %MenuCard
	card.create_tween().tween_property(card, "scale", Vector2.ONE, 0.3).from(Vector2.ONE * 0.8) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	(%MenuTitle as PopText).pop("Paused")


func _open_settings() -> void:
	_menu.hide()
	_settings.open()


## The cards at the top and the name at the bottom arrive one after another, once the curtain lets them be seen.
func _come_in(title: String) -> void:
	var parts: Array[Control] = [_taps, %Goals, %OpenMenu, %DumpTitle]
	for part: Control in parts:
		part.modulate.a = 0.0
	while Curtain.is_shut():
		await get_tree().process_frame
	(%DumpName as PopText).pop(title, 0, _CURTAIN_TIME + 0.3)
	for i: int in parts.size():
		var part: Control = parts[i]
		var come: Tween = create_tween()
		come.tween_interval(_CURTAIN_TIME + i * 0.09)
		come.tween_property(part, "modulate:a", 1.0, 0.12)
		come.parallel().tween_property(part, "scale", Vector2.ONE, 0.45).from(Vector2.ONE * 0.5) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _avoid_notches() -> void:
	var gaps := Vector4(_EDGE, _EDGE, _EDGE, _EDGE)
	if OS.has_feature("mobile"):
		gaps += _notch_gaps()
	_margins.add_theme_constant_override("margin_left", int(gaps.x))
	_margins.add_theme_constant_override("margin_top", int(gaps.y))
	_margins.add_theme_constant_override("margin_right", int(gaps.z))
	_margins.add_theme_constant_override("margin_bottom", int(gaps.w))
	_banner.offset_top = gaps.y + _taps.custom_minimum_size.y + _BANNER_GAP


## How far the camera hole and rounded corners reach in from the left, top, right and bottom.
func _notch_gaps() -> Vector4:
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var window := Vector2(DisplayServer.window_get_size())
	var to_canvas: float = get_viewport_rect().size.x / window.x
	return Vector4(
		safe.position.x, safe.position.y, window.x - safe.end.x, window.y - safe.end.y
	) * to_canvas
