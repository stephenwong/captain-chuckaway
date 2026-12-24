class_name FrameTimes
extends RefCounted
## Measures speed from real clock times, because slow motion distorts the game's own timing.

const _SECOND: int = 1_000_000

var slowest_ms: float = 0.0

var _times: Array[int] = []
var _lowest: float = INF


## Call once per frame with the clock in microseconds.
func add(now: int) -> void:
	if not _times.is_empty():
		slowest_ms = maxf(slowest_ms, (now - _times[-1]) / 1000.0)
	_times.append(now)
	while _times.size() > 2 and now - _times[1] >= _SECOND:
		_times.pop_front()
	if now - _times[0] >= _SECOND:
		_lowest = minf(_lowest, _average())


## The lowest one-second average, in frames per second. Shorter runs give one plain average.
func lowest_average() -> float:
	return _lowest if _lowest < INF else _average()


func _average() -> float:
	if _times.size() < 2:
		return 0.0
	return (_times.size() - 1) * float(_SECOND) / (_times[-1] - _times[0])
