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

var _cores_inside: int
var _lost: bool = false
var _shakes_in_a_row: int = 0


func _init(taps: int, cores: int = 1) -> void:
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
	won = won or (_cores_inside <= 0 and not _lost)


func is_over() -> bool:
	return won or _lost


## Extra is the time spent waiting for a falling core since the pile last settled.
func after_settling(can_tap: bool, core_falling: bool, extra: float) -> Next:
	if won:
		return Next.WON
	if _lost:
		return Next.LOST
	if taps_left <= 0:
		if core_falling and extra < LAST_TAP_LIMIT:
			return Next.WAIT
		return _lose()
	if can_tap:
		_shakes_in_a_row = 0
		return Next.TAP
	if _shakes_in_a_row >= MAX_SHAKES:
		return _lose()
	_shakes_in_a_row += 1
	return Next.MATCH_AND_SHAKE if _shakes_in_a_row == MAX_SHAKES else Next.SHAKE


## Whether each star was earned: core out, enough taps left, long enough chain.
func stars(taps_target: int, chain_target: int) -> Array[bool]:
	return [won, won and taps_left >= taps_target, won and best_chain >= chain_target]


## Adds newly earned stars to those already saved. A star is never lost.
static func keep_stars(saved: Array[bool], earned: Array[bool]) -> Array[bool]:
	var kept: Array[bool] = []
	for i: int in saved.size():
		kept.append(saved[i] or earned[i])
	return kept


func _lose() -> Next:
	_lost = true
	return Next.LOST
