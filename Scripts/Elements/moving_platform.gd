@tool
class_name MovingPlatform
extends AnimatableBody3D

enum Mode { ALWAYS, WHILE_ACTIVE, ONCE }

@export var size := Vector3(4, 0.5, 4):
	set(value):
		size = value.max(Vector3.ONE * 0.05)
		_update_geometry()
@export var surface := LevelBlock.Surface.KERDABLE:
	set(value):
		surface = value
		_update_geometry()
@export var travel := Vector3(0, 0, -8)
@export var travel_time := 3.0
@export var pause_time := 1.0
@export var mode := Mode.ALWAYS
@export var inputs: Array[Node] = []
@export var require_all := true
@export var model_scene: PackedScene:
	set(value):
		model_scene = value
		_update_geometry()

var _model: Node3D
@onready var _mesh: MeshInstance3D = $Mesh
@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _strip: MeshInstance3D = $Strip
var _start := Vector3.ZERO
var _progress := 0.0
var _direction := 1.0
var _pause := 0.0
var _target_end := false
var _moving := false
var _hum: Node

func _ready() -> void:
	_update_geometry()
	if Engine.is_editor_hint():
		return
	sync_to_physics = true
	_start = position
	if mode != Mode.ALWAYS and not inputs.is_empty():
		Wiring.watch(inputs, require_all, func(state: bool) -> void:
			if mode == Mode.ONCE:
				_target_end = _target_end or state
			else:
				_target_end = state)

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	var was_moving := _moving
	if mode == Mode.ALWAYS:
		if _pause > 0.0:
			_pause -= delta
			_moving = false
		else:
			_progress += _direction * delta / travel_time
			_moving = true
			if _progress >= 1.0 or _progress <= 0.0:
				_progress = clampf(_progress, 0.0, 1.0)
				_direction = -_direction
				_pause = pause_time
				_moving = false
	else:
		var goal := 1.0 if _target_end else 0.0
		_moving = not is_equal_approx(_progress, goal)
		_progress = move_toward(_progress, goal, delta / travel_time)
	var next_position := _start + travel * smoothstep(0.0, 1.0, _progress)
	if position != next_position:
		position = next_position
	if _moving != was_moving:
		_should_i_move()

func _should_i_move() -> void:
	if _moving:
		if not is_instance_valid(_hum):
			_hum = Audio.play_loop(&"platform_move", self)
	else:
		if is_instance_valid(_hum):
			_hum.queue_free()
		Audio.play_at(&"platform_stop", global_position)

func _update_geometry() -> void:
	if not is_node_ready():
		return
	(_mesh.mesh as BoxMesh).size = size
	_mesh.material_override = LevelBlock.MOVING_MATERIALS[surface]
	(_collision.shape as BoxShape3D).size = size
	(_strip.mesh as BoxMesh).size = Vector3(size.x + 0.06, minf(0.12, size.y * 0.4), size.z + 0.06)
	_strip.position.y = -size.y * 0.25
	_model = ModelSwap.sized(self, _model, model_scene, size)
	_mesh.visible = _model == null
	_strip.visible = _model == null
	if surface == LevelBlock.Surface.KERDABLE:
		add_to_group("KERDable")
	elif is_in_group("KERDable"):
		remove_from_group("KERDable")
