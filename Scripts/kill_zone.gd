@tool
class_name KillZone
extends Area3D

@export var size := Vector3(200, 4, 200):
	set(value):
		size = value.max(Vector3.ONE * 0.1)
		_rebuild()

func _ready() -> void:
	_rebuild()

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		var level := BaseLevel.of(self)
		if level:
			level.kill_player(body)
	elif body.has_method("fizzle"):
		body.fizzle()

func _rebuild() -> void:
	var shape := get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape:
		(shape.shape as BoxShape3D).size = size
