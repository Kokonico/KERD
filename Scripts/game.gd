extends Node3D
# elevator in, play the level, elevator out, repeat

const ELEVATOR := preload("res://Scenes/Elements/elevator.tscn")
const CREDITS := preload("res://Scenes/UI/credits.tscn")
const RUN_REPORT := preload("res://Scenes/UI/run_report.tscn")
const WEB_LEVEL_RENDERING := preload("res://Scripts/web_level_rendering.gd")

const RIDE_TIME := 3.4
const FIRST_RIDE_TIME := 2.2
const RESTART_FADE_TIME := 0.35

@onready var player: KerdController = $KERDCONTROLLER
@onready var pause_menu: PauseMenu = $PauseMenu
@onready var environment_root: Node3D = $UniversalEnvironment
@onready var chamber_ambience: AudioStreamPlayer = $ChamberAmbience

var current_level: BaseLevel
var current_index := 0
var arrival_elevator: Elevator
var departure_elevator: Elevator
var _busy := false
var _level_scene: PackedScene
var _next_level: PackedScene
var _next_level_path := ""
var _run := RunStats.new()
var _full_campaign := false

func _ready() -> void:
	get_tree().paused = false
	Announcer.shut_up()

	current_index = Levels.start_index
	_full_campaign = current_index == 0 and Levels.direct_scene_path.is_empty()
	player.kerd_shot.connect(_run.add_shot)
	player.died.connect(_run.add_death)
	pause_menu.run = _run
	arrival_elevator = _make_elevator(Elevator.Role.ARRIVAL)
	player.teleport(arrival_elevator.inside_spot())
	_ride_in(FIRST_RIDE_TIME)

func _exit_tree() -> void:
	Announcer.shut_up()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_run.set_paused(true)
	elif what == NOTIFICATION_UNPAUSED:
		_run.set_paused(false)

func _process(_delta: float) -> void:
	if _run.timing:
		player.hud.set_run_time(current_index, _run.elapsed_msec())

func _ride_in(ride_time: float) -> void:
	_busy = true
	var started := Time.get_ticks_msec()
	arrival_elevator.send_it()
	await get_tree().process_frame
	if not await _load_level(current_index):
		return
	await Audio.warm_sounds()
	await _ride_over(started, ride_time)

func _ride_over(started_msec: int, ride_time: float) -> void:
	var elapsed := (Time.get_ticks_msec() - started_msec) / 1000.0
	if elapsed < ride_time:
		await get_tree().create_timer(ride_time - elapsed, false).timeout
	await _wait_till_shes_done()
	arrival_elevator.park()
	await get_tree().create_timer(0.9, false).timeout
	arrival_elevator.open_doors()
	_run.begin_chamber()
	player.hud.set_run_time(current_index, 0)
	if current_level and current_index < Levels.count() - 1:
		chamber_ambience.play()
	_busy = false
	if current_level and current_level.intro_line != &"":
		Announcer.say(current_level.intro_line)

func _load_level(index: int) -> bool:
	var path := Levels.direct_scene_path if Levels.direct_scene_path != "" else Levels.LEVELS[index]
	if _level_scene == null or _level_scene.resource_path != path:
		_level_scene = _next_level if _next_level_path == path else null
		if _level_scene == null:
			_level_scene = await Levels.load_scene(path)
	var level := _level_scene.instantiate() if _level_scene else null
	var entry := (level as BaseLevel).get_entry_point() if level is BaseLevel else null
	if entry == null:
		if level:
			level.free()
		push_error("Couldn't load level %d (%s), returning to the menu" % [index + 1, path])
		_bail_to_menu.call_deferred()
		return false
	current_level = level
	current_level.transform = global_transform.affine_inverse() * arrival_elevator.global_transform * entry.transform.affine_inverse()
	add_child(current_level)
	if OS.has_feature("web"):
		WEB_LEVEL_RENDERING.optimize(current_level)

	player.set_has_kerdl(current_level.player_has_kerdl)
	environment_root.apply_level(current_level)
	var title := current_level.chamber_title
	pause_menu.set_chamber_text("Chamber %02d  ·  %s" % [index + 1, title])
	arrival_elevator.set_display("CHAMBER %02d" % (index + 1), "")
	Levels.mark_reached(index)

	if index + 1 < Levels.count():
		_park_exit_elevator(index + 1)
		if not OS.has_feature("nothreads"):
			_prepare_next_level(Levels.LEVELS[index + 1])
	return true

func _prepare_next_level(path: String) -> void:
	if path == _next_level_path:
		return
	_next_level_path = path
	_next_level = null
	var scene := await Levels.load_scene(path)
	if _next_level_path == path:
		_next_level = scene

func _park_exit_elevator(next_index: int) -> void:
	var exit_point := current_level.get_exit_point()
	if exit_point == null:
		return
	var at := global_transform.affine_inverse() * exit_point.global_transform
	departure_elevator = _make_elevator(Elevator.Role.DEPARTURE, at)
	departure_elevator.snap_doors(true)
	departure_elevator.set_display("NEXT: %02d %s" % [next_index + 1, Levels.title(next_index).to_upper()], "EXIT")
	departure_elevator.player_boarded.connect(_player_got_in)

func _make_elevator(role: Elevator.Role, at := Transform3D.IDENTITY) -> Elevator:
	var elevator: Elevator = ELEVATOR.instantiate()
	elevator.transform = at
	elevator.role = role
	elevator.player = player
	add_child(elevator)
	return elevator

func _player_got_in() -> void:
	if _busy:
		departure_elevator.arm()
		return
	_busy = true
	var elevator := departure_elevator
	if is_instance_valid(player.held_body) and player.held_body.has_method("fizzle"):
		player.held_body.fizzle()
	await elevator.close_doors().finished
	if not elevator.has_player():
		elevator.open_doors()
		elevator.arm()
		_busy = false
		return
	_finish_chamber()
	if current_level.outro_line != &"":
		Announcer.say(current_level.outro_line)
	await _wait_till_shes_done()
	chamber_ambience.stop()
	elevator.send_it()
	var started := Time.get_ticks_msec()
	await get_tree().create_timer(0.5, false).timeout

	_ditch_level()
	arrival_elevator.queue_free()
	arrival_elevator = elevator
	arrival_elevator.role = Elevator.Role.ARRIVAL
	departure_elevator = null
	_recenter()
	current_index += 1
	Levels.direct_scene_path = ""

	await get_tree().process_frame
	if not await _load_level(current_index):
		return
	await _ride_over(started, RIDE_TIME)

func _wait_till_shes_done() -> void:
	while Announcer.still_yapping():
		await get_tree().process_frame

func _finish_chamber() -> void:
	var split := _run.finish_chamber(current_index)
	if split == null:
		return
	player.hud.set_run_time(current_index, split.time_msec, true)
	if current_level.scene_file_path != Levels.LEVELS[current_index]:
		return
	Levels.record_split(current_index, split.time_msec)
	if split.deaths == 0 and split.restarts == 0:
		Levels.unlock_achievement(&"zero_incidents")
	if split.time_msec < RunStats.PAR_SECONDS[current_index] * 1000:
		Levels.unlock_achievement(&"ahead_of_schedule")

func _ditch_level() -> void:
	if is_instance_valid(current_level):
		current_level.queue_free()
		remove_child(current_level)
	current_level = null
	for kerd in get_tree().get_nodes_in_group("player_kerds"):
		kerd.queue_free()

func _recenter() -> void:
	var offset := arrival_elevator.global_transform.affine_inverse()
	player.global_transform = offset * player.global_transform
	player.reset_physics_interpolation()
	arrival_elevator.global_transform = Transform3D.IDENTITY

func restart_level() -> void:
	if _busy or current_level == null:
		return
	_busy = true
	_run.add_restart()
	Announcer.shut_up()
	player.controls_enabled = false
	await player.fade_to(1.0, RESTART_FADE_TIME).finished
	player.let_go()
	_ditch_level()
	if is_instance_valid(departure_elevator):
		departure_elevator.queue_free()
		departure_elevator = null
	arrival_elevator.snap_doors(false)
	await get_tree().process_frame
	if not await _load_level(current_index):
		return
	player.teleport(current_level.where_to_respawn())
	await get_tree().create_timer(0.15, false).timeout
	player.controls_enabled = true
	await player.fade_to(0.0, RESTART_FADE_TIME * 1.5).finished
	_busy = false

func roll_ending(fade_time := 2.5) -> void:
	if _busy:
		return
	_busy = true
	pause_menu.allowed = false
	player.controls_enabled = false
	_finish_chamber()
	var ranked := _full_campaign and _run.splits.size() == Levels.count()
	if ranked:
		Levels.record_run(_run)
		Levels.unlock_achievement(&"discontinued")
	await player.fade_to(1.0, fade_time, Color.WHITE).finished
	Announcer.shut_up()
	var report: RunReport = RUN_REPORT.instantiate()
	report.run = _run
	report.campaign = ranked
	report.credits_requested.connect(func() -> void:
		report.queue_free()
		_show_credits())
	report.menu_requested.connect(_bail_to_menu)
	add_child(report)

func _show_credits() -> void:
	var credits := CREDITS.instantiate()
	add_child(credits)
	credits.finished.connect(_bail_to_menu)

func _bail_to_menu() -> void:
	Levels.go_to_main_menu()
