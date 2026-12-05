@tool
class_name ElevatorMarker
extends Marker3D

const ELEVATOR_SCENE := preload("res://Scenes/Elements/elevator.tscn")

var _preview: Node3D

func _ready() -> void:
	if not Engine.is_editor_hint():
		return
	_preview = ELEVATOR_SCENE.instantiate()
	add_child(_preview, false, Node.INTERNAL_MODE_BACK)
