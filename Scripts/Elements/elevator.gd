class_name Elevator
extends Node3D

signal player_boarded
signal player_left

enum Role { ARRIVAL, DEPARTURE }

const DOOR_CLOSED_X := 0.625
const DOOR_OPEN_X := 1.85
const DOOR_TIME := 0.85
const BOARD_DELAY := 0.5
const LEAVE_DELAY := 1.2
const LOITER_TIME := 12.0
const SCROLL_SPEED := 1.4
const INSIDE_SPAWN := Vector3(0.0, 0.0, 0.6)

@export_group("Models")
@export var car_model: PackedScene
@export var door_left_model: PackedScene
@export var door_right_model: PackedScene
@export_group("")

@onready var door_left: AnimatableBody3D = $DoorLeft
@onready var door_right: AnimatableBody3D = $DoorRight
@onready var inside: Area3D = $Inside
@onready var inside_display: Label3D = $InsideDisplay
@onready var outside_display: Label3D = $OutsideDisplay
@onready var status_strip: MeshInstance3D = $StatusStrip
@onready var interior_light: OmniLight3D = $InteriorLight
@onready var music: AudioStreamPlayer3D = $Music

var role := Role.ARRIVAL
var doors_open := false
var riding := false
var player: Node3D

var _player_inside := false
var _inside_time := 0.0
var _outside_time := 0.0
var _armed := true
var _door_tween: Tween
var _scroll := 0.0
var _scroll_speed := 0.0
var _scroll_target := 0.0
var _rumble_timer := 0.0
var _ride_sound: Node
var _status_material: StandardMaterial3D
var _light_energy := 0.0

func _ready() -> void:
	ModelSwap.apply(get_node_or_null("Car/Model"), car_model)
	ModelSwap.apply(door_left.get_node_or_null("Model"), door_left_model)
	ModelSwap.apply(door_right.get_node_or_null("Model"), door_right_model)
	inside.body_entered.connect(func(body: Node3D) -> void:
		if body is CharacterBody3D:
			_player_inside = true)
	inside.body_exited.connect(func(body: Node3D) -> void:
		if body is CharacterBody3D:
			_player_inside = false)
	_status_material = Wiring.lamp_mat()
	status_strip.material_override = _status_material
	_light_energy = interior_light.light_energy

func has_player() -> bool:
	return _player_inside

func inside_spot() -> Transform3D:
	return global_transform * Transform3D(Basis.IDENTITY, INSIDE_SPAWN + Vector3.UP * 1.05)

func set_display(inside_text: String, outside_text: String) -> void:
	inside_display.text = inside_text
	outside_display.text = outside_text

func open_doors() -> Tween:
	doors_open = true
	_inside_time = 0.0
	_outside_time = 0.0
	Wiring.light_lamp(_status_material, true)
	Audio.play_at(&"elevator_door_open", global_position + Vector3(0, 1.5, -2.0))
	return _slide_doors(DOOR_OPEN_X)

func close_doors() -> Tween:
	doors_open = false
	Wiring.light_lamp(_status_material, false)
	Audio.play_at(&"elevator_door_close", global_position + Vector3(0, 1.5, -2.0))
	return _slide_doors(DOOR_CLOSED_X)

func snap_doors(open: bool) -> void:
	if _door_tween and _door_tween.is_valid():
		_door_tween.kill()
	doors_open = open
	if not open:
		music.stop()
	door_left.position.x = -(DOOR_OPEN_X if open else DOOR_CLOSED_X)
	door_right.position.x = DOOR_OPEN_X if open else DOOR_CLOSED_X
	Wiring.light_lamp(_status_material, open)

func _slide_doors(x: float) -> Tween:
	if _door_tween and _door_tween.is_valid():
		_door_tween.kill()
	_door_tween = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_door_tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	_door_tween.tween_property(door_left, "position:x", -x, DOOR_TIME)
	_door_tween.tween_property(door_right, "position:x", x, DOOR_TIME)
	return _door_tween

func arm() -> void:
	_armed = true
	_inside_time = 0.0

func send_it() -> void:
	riding = true
	_scroll_target = SCROLL_SPEED
	if not music.playing:
		music.play()
	Audio.play_at(&"elevator_start", global_position + Vector3.UP * 1.5)
	if not is_instance_valid(_ride_sound):
		_ride_sound = Audio.play_loop(&"elevator_ride", null, -2.0)
	_kick(0.4)

func park() -> void:
	riding = false
	interior_light.light_energy = _light_energy
	_scroll_target = 0.0
	if is_instance_valid(_ride_sound):
		var sound: AudioStreamPlayer = _ride_sound
		_ride_sound = null
		var fade := create_tween()
		fade.tween_property(sound, "volume_db", -40.0, 0.7)
		fade.tween_callback(sound.queue_free)
	Audio.play_at(&"elevator_stop", global_position + Vector3.UP * 1.5)
	_kick(0.35)
	get_tree().create_timer(0.6).timeout.connect(func() -> void:
		Audio.play_at(&"elevator_ding", global_position + Vector3(0, 3.2, -1.8)))

func _exit_tree() -> void:
	if is_instance_valid(_ride_sound):
		_ride_sound.queue_free()

func _kick(amount: float) -> void:
	if is_instance_valid(player) and _player_inside and player.has_method("shake"):
		player.shake(amount)

func _process(delta: float) -> void:
	if riding:
		_rumble_timer -= delta
		if _rumble_timer <= 0.0:
			_rumble_timer = randf_range(0.15, 0.4)
			_kick(randf_range(0.04, 0.12))
			interior_light.light_energy = _light_energy * randf_range(0.85, 1.0)

	if not doors_open:
		return
	if role == Role.DEPARTURE and _armed:
		_inside_time = _inside_time + delta if _player_inside else 0.0
		if _inside_time >= BOARD_DELAY:
			_armed = false
			player_boarded.emit()
	elif role == Role.ARRIVAL:
		if _player_inside and _inside_time < LOITER_TIME:
			_inside_time += delta
			if _inside_time >= LOITER_TIME:
				inside_display.text = "TEST IS OUTSIDE THE ELEVATOR"
				Levels.unlock_achievement(&"loitering")
		_outside_time = _outside_time + delta if not _player_inside else 0.0
		if _outside_time >= LEAVE_DELAY:
			close_doors()
			music.stop()
			player_left.emit()
