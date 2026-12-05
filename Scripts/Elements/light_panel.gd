@tool
class_name LightPanel
extends Node3D

@export var size := Vector2(3.0, 0.8):
	set(value):
		size = value
		_update_geometry()
@export var color := Color(0.92, 0.96, 1.0):
	set(value):
		color = value
		_update_geometry()
@export var energy := 1.6:
	set(value):
		energy = value
		_update_geometry()
@export var light_range := 14.0:
	set(value):
		light_range = value
		_update_geometry()
@export var shadows := false:
	set(value):
		shadows = value
		_update_geometry()
@export var flicker := false:
	set(value):
		flicker = value
		if is_node_ready():
			set_process(flicker and not Engine.is_editor_hint())

@export var model_scene: PackedScene:
	set(value):
		model_scene = value
		_update_geometry()

var _model: Node3D
@onready var _frame: MeshInstance3D = $Frame
@onready var _panel: MeshInstance3D = $Panel
@onready var _panel_material := _panel.mesh.material as StandardMaterial3D
@onready var _light: OmniLight3D = $Light
var _flicker_timer := 0.0

func _ready() -> void:
	_update_geometry()
	set_process(flicker and not Engine.is_editor_hint())

func _update_geometry() -> void:
	if not is_node_ready():
		return
	(_frame.mesh as BoxMesh).size = Vector3(size.x + 0.2, 0.14, size.y + 0.2)
	(_panel.mesh as BoxMesh).size = Vector3(size.x, 0.05, size.y)
	_panel_material.albedo_color = color
	_panel_material.emission = color
	_panel_material.emission_energy_multiplier = 2.0 + energy
	_light.light_color = color
	_light.light_energy = energy
	_light.omni_range = light_range
	_light.shadow_enabled = shadows
	_model = ModelSwap.sized(self, _model, model_scene, Vector3(size.x, 1.0, size.y))
	_frame.visible = _model == null
	_panel.visible = _model == null

func _process(delta: float) -> void:
	_flicker_timer -= delta
	if _flicker_timer > 0.0:
		return
	var on := randf() > 0.15
	_flicker_timer = randf_range(0.03, 0.12) if randf() < 0.6 else randf_range(0.5, 2.5)
	var level := randf_range(0.7, 1.0) if on else randf_range(0.0, 0.1)
	_light.light_energy = energy * level
	_panel_material.emission_energy_multiplier = (2.0 + energy) * level
