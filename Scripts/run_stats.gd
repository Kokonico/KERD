class_name RunStats
extends RefCounted

const PAR_SECONDS: Array[int] = [20, 30, 45, 70, 55, 55, 70, 90, 60, 100, 120]

class Split:
	var chamber: int
	var time_msec: int
	var score: int
	var shots: int
	var deaths: int
	var restarts: int

var splits: Array[Split] = []
var total_msec := 0
var total_score := 0
var timing := false
var _started_msec := -1
var _elapsed_msec := 0
var _shots := 0
var _deaths := 0
var _restarts := 0

func begin_chamber() -> void:
	_elapsed_msec = 0
	_shots = 0
	_deaths = 0
	_restarts = 0
	timing = true
	_started_msec = Time.get_ticks_msec()

func elapsed_msec() -> int:
	return _elapsed_msec + (Time.get_ticks_msec() - _started_msec if _started_msec >= 0 else 0)

func set_paused(paused: bool) -> void:
	if not timing:
		return
	if paused:
		_elapsed_msec = elapsed_msec()
		_started_msec = -1
	elif _started_msec < 0:
		_started_msec = Time.get_ticks_msec()

func add_shot() -> void:
	if timing:
		_shots += 1

func add_death() -> void:
	if timing:
		_deaths += 1

func add_restart() -> void:
	if timing:
		_restarts += 1

func finish_chamber(chamber: int) -> Split:
	if not timing:
		return null
	_elapsed_msec = maxi(elapsed_msec(), 1)
	_started_msec = -1
	timing = false

	var split := Split.new()
	split.chamber = chamber
	split.time_msec = _elapsed_msec
	split.shots = _shots
	split.deaths = _deaths
	split.restarts = _restarts
	split.score = chamber_score(chamber, split.time_msec, split.shots, split.deaths, split.restarts)
	splits.append(split)
	total_msec += split.time_msec
	total_score += split.score
	return split

static func chamber_score(chamber: int, time_msec: int, shots: int, deaths: int, restarts: int) -> int:
	var pace := time_msec / (1000.0 * PAR_SECONDS[chamber])
	return roundi(2000.0 / (1.0 + pace + 0.015 * shots + 0.2 * deaths + 0.3 * restarts))

static func format_time(time_msec: int, tenths := false) -> String:
	var seconds := floori(time_msec / 1000.0)
	var minutes := floori(seconds / 60.0)
	if tenths:
		return "%02d:%02d.%d" % [minutes, seconds % 60, floori((time_msec % 1000) / 100.0)]
	return "%02d:%02d.%03d" % [minutes, seconds % 60, time_msec % 1000]
