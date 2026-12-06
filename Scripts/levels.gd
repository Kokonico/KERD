extends Node

signal achievement_unlocked(id: StringName)

const GAME_SCENE := "res://Scenes/game.tscn"
const MAIN_MENU_SCENE := "res://Scenes/main_menu.tscn"
const SAVE_PATH := "user://progress.cfg"
const RECORDS_PATH := "user://run_records.cfg"

const ACHIEVEMENTS := {
	&"floor_test": {"title": "Floor Test", "description": "Friction has been marked optional."},
	&"airmail": {"title": "Airmail", "description": "Carry a slide into a KERD launch."},
	&"zero_incidents": {"title": "Zero Incidents", "description": "Clear a chamber without dying or restarting."},
	&"ahead_of_schedule": {"title": "Ahead of Schedule", "description": "Beat a chamber's target time."},
	&"discontinued": {"title": "Program Discontinued", "description": "Clear all eleven chambers in one run."},
	&"loitering": {"title": "Still Here?", "description": "The elevator has filed a complaint.", "secret": true},
	&"terminal": {"title": "Operator Access", "description": "Clearance level remains exactly where it was.", "secret": true},
}

const LEVELS: Array[String] = [
	"res://Scenes/Levels/01_spring_loaded.tscn",
	"res://Scenes/Levels/02_angle_of_approach.tscn",
	"res://Scenes/Levels/03_the_kerdl.tscn",
	"res://Scenes/Levels/04_one_at_a_time.tscn",
	"res://Scenes/Levels/05_heavy_lifting.tscn",
	"res://Scenes/Levels/06_zig_zag.tscn",
	"res://Scenes/Levels/07_conservation.tscn",
	"res://Scenes/Levels/08_clean_slate.tscn",
	"res://Scenes/Levels/09_incineration.tscn",
	"res://Scenes/Levels/10_segfault.tscn",
	"res://Scenes/Levels/11_master_boot_record.tscn",
]

const TITLES: Array[String] = [
	"Spring Loaded",
	"Angle of Approach",
	"The KERDL",
	"One at a Time",
	"Heavy Lifting",
	"Zig-Zag",
	"Conservation",
	"Clean Slate",
	"Incineration",
	"Segfault",
	"Master Boot Record",
]

var start_index := 0
var direct_scene_path := ""
var furthest_reached := 0
var best_time_msec := 0
var best_score := 0
var best_splits := PackedInt32Array()
var achievements := PackedStringArray()
var _starting_game := false
var _save_records_queued := false

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		furthest_reached = clampi(config.get_value("progress", "furthest_reached", 0), 0, LEVELS.size() - 1)
	_load_records()

func count() -> int:
	return LEVELS.size()

func title(index: int) -> String:
	return TITLES[index] if index >= 0 and index < TITLES.size() else ""

func find_index(path: String) -> int:
	return LEVELS.find(path)

func has_progress() -> bool:
	return furthest_reached > 0

func mark_reached(index: int) -> void:
	if index <= furthest_reached:
		return
	furthest_reached = index
	var config := ConfigFile.new()
	config.set_value("progress", "furthest_reached", furthest_reached)
	config.save(SAVE_PATH)

func record_split(index: int, time_msec: int) -> void:
	if best_splits[index] == 0 or time_msec < best_splits[index]:
		best_splits[index] = time_msec
		_queue_record_save()

func record_run(run: RunStats) -> void:
	var new_time := run.total_msec > 0 and (best_time_msec == 0 or run.total_msec < best_time_msec)
	var new_score := run.total_score > best_score
	if new_time:
		best_time_msec = run.total_msec
	if new_score:
		best_score = run.total_score
	if new_time or new_score:
		_queue_record_save()

func unlock_achievement(id: StringName) -> void:
	if not ACHIEVEMENTS.has(id) or achievements.has(String(id)):
		return
	achievements.append(String(id))
	_queue_record_save()
	achievement_unlocked.emit(id)

func _load_records() -> void:
	best_splits.resize(count())
	var config := ConfigFile.new()
	if config.load(RECORDS_PATH) != OK:
		return
	best_time_msec = maxi(0, int(config.get_value("best", "time_msec", 0)))
	best_score = maxi(0, int(config.get_value("best", "score", 0)))
	var saved_splits: Variant = config.get_value("best", "splits", PackedInt32Array())
	if saved_splits is PackedInt32Array:
		for index in mini(count(), saved_splits.size()):
			best_splits[index] = maxi(0, saved_splits[index])
	var unlocked: Variant = config.get_value("achievements", "unlocked", PackedStringArray())
	if unlocked is PackedStringArray:
		for id: String in unlocked:
			if ACHIEVEMENTS.has(StringName(id)) and not achievements.has(id):
				achievements.append(id)

func _queue_record_save() -> void:
	if not _save_records_queued:
		_save_records_queued = true
		_save_records.call_deferred()

func _save_records() -> void:
	_save_records_queued = false
	var config := ConfigFile.new()
	config.set_value("best", "time_msec", best_time_msec)
	config.set_value("best", "score", best_score)
	config.set_value("best", "splits", best_splits)
	config.set_value("achievements", "unlocked", achievements)
	config.save(RECORDS_PATH)

func start_game(index: int) -> void:
	_open_game(clampi(index, 0, LEVELS.size() - 1), "")

func jump_straight_in(path: String) -> void:
	var index := find_index(path)
	_open_game(maxi(index, 0), path if index == -1 else "")

func load_scene(path: String) -> PackedScene:
	if not OS.has_feature("nothreads") and ResourceLoader.load_threaded_request(path, "PackedScene") == OK:
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
		return ResourceLoader.load_threaded_get(path) as PackedScene
	return load(path) as PackedScene

func _open_game(index: int, path: String) -> void:
	if _starting_game:
		return
	_starting_game = true
	var previous_scene := get_tree().current_scene
	var scene := await load_scene(GAME_SCENE)
	_starting_game = false
	if not is_instance_valid(previous_scene) or get_tree().current_scene != previous_scene:
		return
	if scene == null:
		push_error("Couldn't load " + GAME_SCENE)
		return
	start_index = index
	direct_scene_path = path
	get_tree().paused = false
	get_tree().change_scene_to_packed(scene)

func go_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
