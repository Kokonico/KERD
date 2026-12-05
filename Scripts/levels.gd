extends Node

const GAME_SCENE := "res://Scenes/game.tscn"
const MAIN_MENU_SCENE := "res://Scenes/main_menu.tscn"
const SAVE_PATH := "user://progress.cfg"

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
var _starting_game := false

func _ready() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		furthest_reached = clampi(config.get_value("progress", "furthest_reached", 0), 0, LEVELS.size() - 1)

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
