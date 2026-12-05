@tool
class_name Hazard
extends Area3D

enum Kind { GOO, FIRE }

const COLORS := {
	Kind.GOO: {"deep": Color(0.04, 0.1, 0.03), "glow": Color(0.55, 1.0, 0.15), "light": Color(0.5, 1.0, 0.3), "strength": 0.15},
	Kind.FIRE: {"deep": Color(0.18, 0.03, 0.0), "glow": Color(1.0, 0.45, 0.05), "light": Color(1.0, 0.5, 0.15), "strength": 10.0},
}

@export var size := Vector3(10, 4, 10):
	set(value):
		size = value.max(Vector3.ONE * 0.1)
		_update_geometry()
@export var kind := Kind.GOO:
	set(value):
		kind = value
		_update_geometry()
@export var light_energy := 1.2
@export_group("Rising")
@export var rise_height := 0.0
@export var rise_speed := 1.0
@export var rise_delay := 0.0
@export var inputs: Array[Node] = []
@export_group("")

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _surface: MeshInstance3D = $Surface
@onready var _light: OmniLight3D = $Light

var _start_y := 0.0
var _rising := false
var _delay_left := 0.0

func _ready() -> void:
	if OS.has_feature("web"):
		var material := _surface.mesh.material as ShaderMaterial
		material.shader = load("res://Shaders/goo_web.gdshader") as Shader
		material.set_shader_parameter(&"noise_cells", load("res://Textures/goo_noise_cells.png"))
	_update_geometry()
	set_physics_process(false)
	if Engine.is_editor_hint():
		return
	_start_y = position.y
	body_entered.connect(_on_body_entered)
	Audio.play_loop(&"goo_bubbles", self)
	if rise_height > 0.0:
		add_to_group("reset_on_death")
		if not inputs.is_empty():
			Wiring.watch(inputs, false, func(state: bool) -> void:
				if state:
					rise_up())

func rise_up() -> void:
	if _rising or rise_height <= 0.0:
		return
	_rising = true
	_delay_left = rise_delay
	set_physics_process(true)
	Audio.play_at(&"hazard_alarm", global_position + Vector3.UP * 4.0)

func reset() -> void:
	_rising = false
	set_physics_process(false)
	position.y = _start_y
	for node in get_tree().get_nodes_in_group("reset_on_death"):
		if node is TriggerZone and node.targets.has(self):
			node.rearm()

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if _delay_left > 0.0:
		_delay_left -= delta
		return
	var top := _start_y + rise_height
	position.y = minf(position.y + rise_speed * delta, top)
	if position.y >= top:
		set_physics_process(false)

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		Audio.play_at(&"goo_splash", body.global_position)
		var level := BaseLevel.of(self)
		if level:
			level.kill_player(body)
	elif body.has_method("fizzle"):
		Audio.play_at(&"goo_splash", body.global_position, -6.0)
		body.fizzle()

func _update_geometry() -> void:
	if not is_node_ready():
		return
	(_shape.shape as BoxShape3D).size = size
	_shape.position.y = -size.y * 0.5 - 0.15
	var plane := _surface.mesh as PlaneMesh
	plane.size = Vector2(size.x, size.z)
	var web := OS.has_feature("web")
	var density := 0.5 if web else 1.0
	var limit := 24 if web else 64
	plane.subdivide_width = clampi(int(size.x * density), 1, limit)
	plane.subdivide_depth = clampi(int(size.z * density), 1, limit)
	var colors: Dictionary = COLORS[kind]
	var material := plane.material as ShaderMaterial
	material.set_shader_parameter(&"deep_color", colors.deep)
	material.set_shader_parameter(&"glow_color", colors.glow)
	material.set_shader_parameter(&"glow_strength", colors.strength)
	_light.light_color = colors.light
	_light.light_energy = light_energy
	_light.omni_range = maxf(size.x, size.z) * 0.6 + 4.0
