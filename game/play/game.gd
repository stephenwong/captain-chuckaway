class_name Game
extends Node3D
## One pile to play. Runs each turn: tap a group, let the pile settle, set off chains, then
## check for a win or a loss.

enum State { FILLING, READY, IMPLODING, SETTLING, LAST_FALL, OVER }

static var TAPS: int = 10
static var with_treasure: bool = true
## Which dump is being played, or Dumps.SURPRISE for a random pile.
static var dump: int = Dumps.SURPRISE
## True when the player chose to play the same pile again.
static var _is_replay: bool = false
## The taps that must be left over for the second star.
static var _spare_taps: int = 3
static var _theme: int = 0
## A single tap on this many pieces gets a cheer.
const BIG_GROUP: int = 6
const _FILL_START: float = 1.0
const _FILL_LIMIT: float = 4.0

## Kept when the scene restarts, so the same pile can be played again. 0 picks a new one.
static var pile_seed: int = 0

var state: State = State.FILLING
var run := LevelRun.new(TAPS, 1, with_treasure)
## What got out, in order: "core" and "treasure".
var left: Array[String] = []
## Groups that can be tapped, as lists of piece IDs.
var groups: Array[Array] = []

var _clusters: Array[Array] = []
var _pressed: Array = []
## Pieces in groups that were there before the last implosion. They do not go off by themselves.
var _waiting: Array[int] = []
## Why the latest chain step went off, in plain words.
var _chain_reason: String = ""
var _waited: float = 0.0
## Turns in a row that began with a low core and no group that could help it.
var _stuck_turns: int = 0
## Rescues tried since the last tap.
var _rescues: int = 0
## True from a rescue until the player has been shown the match it made.
var _is_rescuing: bool = false
## True if the player tapped again after the core was safe.
var _stayed: bool = false
var _is_flushed: bool = false
var _biggest_group: int = 0
var _speed := FrameTimes.new()

@onready var pile: Pile = %Pile
@onready var camera: ViewCamera = %Camera
@onready var effects: Effects = %Effects
@onready var hud: Hud = %Hud
@onready var _hold: Hold = %Hold
@onready var _backdrop: Backdrop = %Backdrop
@onready var _arrow: PullArrow = %PullArrow
@onready var _treasure_arrow: PullArrow = %TreasureArrow
@onready var _implosion: Implosion = %Implosion
@onready var _finale: Finale = %Finale


## Sets up a dump, or a random pile, for the next time the scene starts.
static func choose(index: int) -> void:
	dump = index
	_is_replay = false
	if index == Dumps.SURPRISE:
		pile_seed = 0
		TAPS = 10
		_spare_taps = 3
		_theme = randi_range(0, Dumps.THEMES - 1)
		RescueBeam.height = 1.6
		RescueBeam.reach = 0.5
		return
	var plan: Dictionary = Dumps.ALL[index]
	pile_seed = plan.seed
	TAPS = plan.taps
	_spare_taps = plan.spare
	_theme = plan.theme
	RescueBeam.height = plan.beam
	RescueBeam.reach = plan.reach


func _ready() -> void:
	if pile_seed == 0:
		pile_seed = randi_range(1, 999999)
	camera.touched.connect(_on_touched)
	camera.dragged.connect(_press.bind([]))
	camera.tapped.connect(_on_tapped)
	_implosion.blasted.connect(_on_blasted)
	_implosion.finished.connect(_on_imploded)
	_finale.finished.connect(_on_finale_finished)
	hud.replay_pressed.connect(_replay)
	hud.next_pressed.connect(_play_next)
	hud.home_pressed.connect(_go_home)
	hud.leave_pressed.connect(leave)
	pile.junk_landed.connect(effects.junk_landed)
	hud.setup(Dumps.named(dump), dump, _spare_taps, with_treasure)
	hud.show_taps(run.taps_left)
	_backdrop.show_theme(_theme)
	Sound.play_music(&"play")
	pile.fill(pile_seed, with_treasure)
	pile.core.reached_pad.connect(_hold.core_passed)
	if with_treasure and pile.beam.position.x < 0.0:
		camera.mirror()
	_log("start seed=%d replay=%s" % [pile_seed, _is_replay])


func _process(_delta: float) -> void:
	_speed.add(Time.get_ticks_usec())
	# The hatch and the core's hum grow stronger as the core comes down to it.
	var nearness: float = 0.0
	if state != State.OVER and not pile.core.has_left:
		nearness = clampf(1.0 - pile.core.position.length() / 4.0, 0.0, 1.0)
	_hold.set_core_near(nearness)
	Sound.core_near(nearness)


func _physics_process(delta: float) -> void:
	_waited += delta
	if state != State.OVER:
		for ball: Core in pile.balls():
			if ball.is_out() or (ball == pile.treasure and pile.beam.catches(ball.position)):
				_on_left(ball)
	match state:
		State.FILLING:
			if (_waited > _FILL_START and pile.is_still()) or _waited > _FILL_LIMIT:
				_find_groups()
				_next_turn(0.0)
		State.SETTLING:
			if LevelRun.is_settled(pile.is_still(), _waited):
				_resolve(0.0)
		State.LAST_FALL:
			if pile.balls_are_still() or _waited >= LevelRun.LAST_TAP_LIMIT:
				_resolve(_waited)


## Uses a tap to implode a group.
func tap(group: Array) -> void:
	if state != State.READY or group not in groups:
		return
	_speed = FrameTimes.new()
	_stayed = _stayed or run.won
	hud.show_leave(false)
	run.tap()
	_rescues = 0
	_is_rescuing = false
	hud.show_taps(run.taps_left)
	hud.hide_banner()
	_implode([group])


func _implode(chosen: Array[Array]) -> void:
	state = State.IMPLODING
	_pressed = []
	_arrow.hide()
	_treasure_arrow.hide()
	_waiting.clear()
	for group: Array in groups:
		if group not in chosen:
			_waiting.append_array(group)
	for body: JunkBody in pile.pieces():
		body.show_look(JunkBody.Look.DULL)
	var biggest: Array = _biggest(chosen)
	_biggest_group = maxi(_biggest_group, biggest.size())
	effects.implosion_started(_kind_of(biggest), biggest.size(), run.chain)
	_implosion.start(chosen)


func _on_imploded(biggest: int) -> void:
	effects.implosion_finished(biggest, run.chain)
	if run.chain > 1:
		hud.show_chain(run.chain, _chain_reason)
	elif biggest >= BIG_GROUP:
		hud.show_big(biggest)
	_settle()


func _settle() -> void:
	state = State.SETTLING
	_waited = 0.0


## Fell for is the time already spent waiting for the core after the last tap.
func _resolve(fell_for: float) -> void:
	_find_groups()
	var fresh: Array[Array] = Groups.chaining(groups, _waiting)
	if not fresh.is_empty():
		run.chain_on()
		_chain_reason = _describe(fresh)
		_implode(fresh)
		return
	_next_turn(fell_for)


func _next_turn(fell_for: float) -> void:
	match run.after_settling(not groups.is_empty(), not pile.balls_are_still(), fell_for):
		LevelRun.Next.TAP:
			if _rescue():
				return
			_show_rescue()
			state = State.READY
			# A finger that came down while the pile was still moving counts from now.
			_on_touched(camera.held_piece())
			if run.won:
				hud.show_leave(true)
				if not _stayed:
					hud.show_stay()
			_log_speed("turn")
		LevelRun.Next.SHAKE:
			_shake_pile()
		LevelRun.Next.MATCH_AND_SHAKE:
			pile.convert_pieces(Groups.last_resort(pile.kinds(), pile.nearest_to_core()))
			_shake_pile()
		LevelRun.Next.WAIT:
			state = State.LAST_FALL
			_waited = 0.0
		LevelRun.Next.WON, LevelRun.Next.LOST:
			_end()


## The player gives up the treasure once the core is safe.
func leave() -> void:
	if state == State.READY and run.won:
		hud.hide_banner()
		run.leave()
		_end()


func _on_left(ball: Core) -> void:
	ball.has_left = true
	var at: Vector3 = ball.global_position
	if ball == pile.treasure:
		if ball.is_out():
			run.treasure_lost()
			_is_flushed = true
			pile.beam.leave(0.0)
			effects.toilet_flushed(at)
			left.append("flushed")
			hud.show_saved("Toilet flushed!", "It fell down the core's hatch")
		else:
			run.treasure_out()
			(ball as Treasure).leave_by(pile.beam)
			effects.toilet_beamed(at)
			left.append("treasure")
			hud.show_saved("Beamed aboard!")
	else:
		run.core_out()
		_hold.core_passed()
		effects.core_dropped(at)
		left.append("core")
		hud.show_saved("Core safe!")
	if state == State.READY:
		# It rolled out by itself between taps, so let the pile settle and check again.
		_press([])
		hud.show_leave(false)
		_hold_all_back()
		_settle()


## Names the biggest of the new groups, such as "4 crates came together!".
func _describe(fresh: Array[Array]) -> String:
	var biggest: Array = _biggest(fresh)
	return "%d %ss came together!" % [biggest.size(), _kind_of(biggest)]


func _biggest(among: Array[Array]) -> Array:
	var biggest: Array = among[0]
	for group: Array in among:
		if group.size() > biggest.size():
			biggest = group
	return biggest


## The name of the junk in a group, such as "crate".
func _kind_of(group: Array) -> String:
	return pile.pick(group)[0].type.name.to_lower()


func _on_blasted(at: Vector3, colour: Color, size: int) -> void:
	effects.blast(at, colour, size)
	_backdrop.flash(colour, clampf(size / 12.0, 0.25, 1.0))


## No piece that is in the pile now may set off a chain, because the player has not tapped.
func _hold_all_back() -> void:
	_waiting.assign(pile.kinds().keys())


## Gives a free match over the hatch once a low core has been stuck for long enough.
func _rescue() -> bool:
	if run.won:
		return false
	var core: Vector3 = pile.core.position
	if not Rescue.is_low(core) or groups.any(func(group: Array) -> bool:
			return Rescue.helps(core, pile.places(group))):
		_stuck_turns = 0
		return false
	_stuck_turns += 1
	if _stuck_turns < Rescue.STUCK_TURNS:
		return false
	var changes: Dictionary[int, int] = Rescue.pick(core, pile.all_places(), pile.kinds(), pile.touching())
	if changes.is_empty():
		return false
	_rescues += 1
	# If this makes no useful match, try again as soon as the pile settles.
	_stuck_turns = Rescue.STUCK_TURNS - 1 if _rescues < Rescue.MAX_TRIES else 0
	pile.convert_pieces(changes)
	_is_rescuing = true
	# The match is for the player to tap, so nothing goes off by itself.
	_hold_all_back()
	_log("rescue")
	_settle()
	return true


## Points out the match a rescue made. Says nothing if it did not make one.
func _show_rescue() -> void:
	if not _is_rescuing:
		return
	_is_rescuing = false
	if run.won:
		return
	for group: Array in groups:
		if Rescue.helps(pile.core.position, pile.places(group)):
			var bodies: Array[JunkBody] = pile.pick(group)
			for body: JunkBody in bodies:
				body.flash()
			hud.show_rescue(bodies[0].type.name.to_lower())
			effects.rescue_made()
			return


## Nothing can be tapped, so jolt the pile for free until something can.
func _shake_pile() -> void:
	hud.show_message("No groups left. Shaking the pile!")
	pile.jolt()
	# Whatever the shake forms is for the player to tap, so none of it goes off by itself.
	_hold_all_back()
	effects.pile_shaken()
	_settle()


func _end() -> void:
	# Only a group that is still ready can be let go of.
	_press([])
	state = State.OVER
	_arrow.hide()
	_treasure_arrow.hide()
	hud.show_leave(false)
	_log_speed("turn")
	_speed = FrameTimes.new()
	if run.won:
		hud.hide_play()
		_finale.play()
	else:
		_show_result()


func _on_finale_finished() -> void:
	_log_speed("finale")
	_show_result()


func _show_result() -> void:
	_log("over seed=%d won=%s treasure=%s flushed=%s first=%s taps=%d stayed=%s best_chain=%d replay=%s" % [
		pile_seed, run.won, run.treasure_saved, _is_flushed, left[0] if left else "none",
		run.taps_left, _stayed, run.best_chain, _is_replay
	])
	_keep_stars()
	# An unkind surprise pile can be swapped for another one, even after a loss.
	var can_go_on: bool = Dumps.has_next(dump) and (run.won or dump == Dumps.SURPRISE)
	hud.show_result(run, run.stars(_spare_taps), _biggest_group, can_go_on, _is_flushed, _stayed)


## Saves what has been earned so far, even if the player goes before the end.
func _keep_stars() -> void:
	if dump == Dumps.SURPRISE or not run.won:
		return
	Settings.earn(dump, run.stars(_spare_taps))


func _find_groups() -> void:
	_clusters = Groups.find(pile.kinds(), pile.touching())
	groups = Groups.tappable(_clusters)
	_show_groups()


func _show_groups() -> void:
	var ready_ids: Array = []
	for group: Array in groups:
		ready_ids.append_array(group)
	for body: JunkBody in pile.pieces():
		if body.id in _pressed:
			body.show_look(JunkBody.Look.CHOSEN)
		elif body.id in ready_ids:
			body.show_look(JunkBody.Look.READY)
		else:
			body.show_look(JunkBody.Look.DULL)


func _on_touched(piece: JunkBody) -> void:
	_press(_find_cluster(groups, piece))


func _on_tapped(piece: JunkBody) -> void:
	var chosen: Array = _pressed
	_press([])
	if state != State.READY:
		return
	if not chosen.is_empty():
		tap(chosen)
	elif camera.touched_ball() != null:
		_explain_ball(camera.touched_ball())
	else:
		_explain(_find_cluster(_clusters, piece))


## New players tap the shiny things first, so tell them what to do instead.
func _explain_ball(ball: Core) -> void:
	Sound.refuse()
	hud.show_message("Tap bright junk below it to pull it down" if ball == pile.core
			else "Tap bright junk near the beam to pull it")


func _press(group: Array) -> void:
	if state == State.READY and group != _pressed:
		_pressed = group
		_show_groups()
		pile.dim(not group.is_empty())
		_point(_arrow, pile.core, group)
		_point(_treasure_arrow, pile.treasure, group)
		hud.show_group(group.size(), _kind_of(group) if group else "")
		if group:
			Sound.press(group.size())
		else:
			Sound.release()


func _point(arrow: PullArrow, ball: Core, group: Array) -> void:
	if ball == null or ball.has_left or group.is_empty():
		arrow.hide()
	else:
		arrow.point(ball.position, ball.pull_from(pile.places(group)))


## Shows why a dull piece cannot go off yet.
func _explain(cluster: Array) -> void:
	var more: int = Groups.missing(cluster)
	if cluster.is_empty() or more == 0:
		return
	for body: JunkBody in pile.pick(cluster):
		body.wobble()
	Sound.refuse()
	hud.show_message("Just %d %s%s. You need 3 touching!" % [
		cluster.size(), _kind_of(cluster), "" if cluster.size() == 1 else "s"])


func _find_cluster(among: Array[Array], piece: JunkBody) -> Array:
	if piece != null:
		for cluster: Array in among:
			if piece.id in cluster:
				return cluster
	return []


## The next dump may be chosen already while the curtain closes, so nothing more is saved from then on.
func _go_home() -> void:
	if Curtain.is_running():
		return
	_keep_stars()
	Curtain.go(Curtain.home)


func _replay() -> void:
	if Curtain.is_running():
		return
	_keep_stars()
	_is_replay = true
	Curtain.go(Curtain.GAME)


func _play_next() -> void:
	if Curtain.is_running():
		return
	choose(Story.dump_after(dump))
	Curtain.go(Curtain.GAME)


func _log_speed(what: String) -> void:
	_log("%s fps=%.1f slowest_ms=%.1f chain=%d core=%.1f pieces=%d" % [
		what, _speed.lowest_average(), _speed.slowest_ms, run.chain,
		pile.core.position.y, pile.pieces().size()
	])


## Read over adb at the phone gates.
func _log(text: String) -> void:
	if OS.is_debug_build() and OS.has_feature("mobile"):
		print(text)
