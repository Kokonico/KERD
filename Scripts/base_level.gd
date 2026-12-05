class_name BaseLevel
extends Node3D
# every chamber's root. F6 on a level boots the whole game at that level

signal player_respawned

@export var chamber_title := "Untitled Chamber"
@export var player_has_kerdl := true
# > 0 = every kerd in here launches at exactly this speed. a kerd's own override still wins
@export var kerd_launch_speed_override := 0.0
@export var outdoor := false
@export var ambient_color := Color(0.62, 0.66, 0.72)
@export var ambient_energy := 0.75
@export_group("Announcer")
@export var intro_line: StringName
@export var outro_line: StringName
@export_group("")

var deaths := 0
var _checkpoint: Transform3D
var _has_checkpoint := false

static func of(node: Node) -> BaseLevel:
	var current := node
	while current:
		if current is BaseLevel:
			return current
		current = current.get_parent()
	return null

func _ready() -> void:
	add_to_group("levels")
	if get_tree().current_scene == self:
		Levels.jump_straight_in.call_deferred(scene_file_path)

func get_entry_point() -> Node3D:
	return get_node_or_null("ElevatorEntryPoint")

func get_exit_point() -> Node3D:
	return get_node_or_null("ElevatorExitPoint")

func where_to_respawn() -> Transform3D:
	if _has_checkpoint:
		return _checkpoint
	var spawn := get_node_or_null("PlayerSpawn") as Node3D
	if spawn:
		return spawn.global_transform.translated(Vector3.UP * 1.05)
	return get_entry_point().global_transform.translated(Vector3.UP * 1.05)

func set_checkpoint(at: Transform3D) -> void:
	_checkpoint = at.translated(Vector3.UP * 1.05)
	_has_checkpoint = true

func kill_player(player: Node) -> void:
	if not player.has_method("die") or player.dying:
		return
	deaths += 1
	player.die(where_to_respawn())
	get_tree().create_timer(KerdController.DEATH_FADE_OUT_TIME + 0.05).timeout.connect(_tidy_up_after_death)

func _tidy_up_after_death() -> void:
	if not is_inside_tree():
		return
	for node in get_tree().get_nodes_in_group("reset_on_death"):
		if is_ancestor_of(node) and node.has_method("reset"):
			node.reset()
	player_respawned.emit()
