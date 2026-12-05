@tool
class_name TriggerZone
extends Area3D

signal triggered
signal activated_changed(active: bool)

@export var size := Vector3(4, 4, 4):
	set(value):
		size = value.max(Vector3.ONE * 0.1)
		_rebuild()
@export var once := true
@export var announcer_line: StringName
@export var checkpoint := false
@export var targets: Array[Node] = []
@export var call_method: StringName
@export var require_carrying := false
@export var empty_handed_line: StringName

var active := false
var _fired := false
var _warned := false

func _ready() -> void:
	_rebuild()
	if Engine.is_editor_hint():
		return
	if not targets.is_empty():
		add_to_group("reset_on_death")

func rearm() -> void:
	_fired = false

func reset() -> void:
	pass

func _on_body_entered(body: Node3D) -> void:
	if not body is CharacterBody3D:
		return
	active = true
	activated_changed.emit(true)
	if once and _fired:
		return
	if require_carrying and not is_instance_valid(body.get("held_body")):
		if empty_handed_line != &"" and not _warned:
			_warned = true
			Announcer.say(empty_handed_line)
		return
	_fired = true
	if checkpoint:
		var level := BaseLevel.of(self)
		if level:
			level.set_checkpoint(global_transform)
	if announcer_line != &"":
		Announcer.say(announcer_line)
	if call_method != &"":
		for target in targets:
			if target and target.has_method(call_method):
				target.call(call_method)
	triggered.emit()

func _on_body_exited(body: Node3D) -> void:
	if body is CharacterBody3D:
		active = false
		activated_changed.emit(false)

func _rebuild() -> void:
	var shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape == null:
		return
	(shape.shape as BoxShape3D).size = size
	shape.position = Vector3(0, size.y * 0.5, 0)
