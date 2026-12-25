class_name LevelRun
extends RefCounted
## One try at a level: taps, chains, stars, winning and losing. No physics here.

## What the game must do once the pile has settled and no chain is going off.
enum Next { TAP, SHAKE, MATCH_AND_SHAKE, WAIT, WON, LOST }

const MAX_SHAKES: int = 3
## Give junk this long to start falling before checking whether it is still.
const SETTLE_START: float = 0.35
const SETTLE_LIMIT: float = 2.5
## A core still falling after the last tap gets this much longer.
const LAST_TAP_LIMIT: float = 5.0

var taps_left: int
var chain: int = 0
var best_chain: int = 0
var won: bool = false
var treasure_saved: bool = false

var _cores_inside: int
var _treasure_inside: bool
var _ended: bool = false
var _shakes_in_a_row: int = 0


func _init(taps: int, cores: int = 1, has_treasure: bool = false) -> void:
	_treasure_inside = has_treasure
	taps_left = taps
	_cores_inside = cores


static func is_settled(still: bool, waited: float) -> bool:
	return waited >= SETTLE_LIMIT or (still and waited > SETTLE_START)


## The player implodes a group.
func tap() -> void:
	taps_left -= 1
	chain = 0
	chain_on()


## A new match goes off by itself, which costs nothing.
func chain_on() -> void:
	chain += 1
	best_chain = maxi(best_chain, chain)


func core_out() -> void:
	_cores_inside -= 1
	won = won or (_cores_inside <= 0 and not _ended)


func treasure_out() -> void:
	treasure_saved = treasure_saved or not _ended
	_treasure_inside = false


## It went down the core's hatch, so it is gone without being saved.
func treasure_lost() -> void:
	_treasure_inside = false


## The player gives up the treasure. Only possible once the core is safe.
func leave() -> void:
	_ended = won


func is_over() -> bool:
	return _ended


## Falling means a core or treasure is still inside and moving. Extra is the time spent waiting for it since the pile last settled.
func after_settling(can_tap: bool, falling: bool, extra: float) -> Next:
	if _ended or (won and not _treasure_inside):
		return _end()
	if taps_left <= 0 or (won and not can_tap):
		return Next.WAIT if falling and extra < LAST_TAP_LIMIT else _end()
	if can_tap:
		_shakes_in_a_row = 0
		return Next.TAP
	if _shakes_in_a_row >= MAX_SHAKES:
		return _end()
	_shakes_in_a_row += 1
	return Next.MATCH_AND_SHAKE if _shakes_in_a_row == MAX_SHAKES else Next.SHAKE


## Whether each star was earned: core out, enough taps left, treasure saved. A loss earns none.
func stars(taps_target: int) -> Array[bool]:
	return [won, won and taps_left >= taps_target, won and treasure_saved]


## Adds newly earned stars to those already saved. A star is never lost.
static func keep_stars(saved: Array[bool], earned: Array[bool]) -> Array[bool]:
	var kept: Array[bool] = []
	for i: int in saved.size():
		kept.append(saved[i] or earned[i])
	return kept


func _end() -> Next:
	_ended = true
	return Next.WON if won else Next.LOST
