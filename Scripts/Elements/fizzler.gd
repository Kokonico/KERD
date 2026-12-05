@tool
class_name Fizzler
extends Area3D

@export var size := Vector2(4, 4):
	set(value):
		size = value.max(Vector2.ONE * 0.5)
		_update_geometry()
@export var inputs: Array[Node] = []
@export var require_all := true
@export var post_model: PackedScene:
	set(value):
		post_model = value
		_update_geometry()

var enabled := true
@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _field: MeshInstance3D = $Field
@onready var _field_material := _field.mesh.material as ShaderMaterial
@onready var _posts: Array[MeshInstance3D] = [$LeftPost, $RightPost]
var _post_models: Array[Node3D] = [null, null]
var _hum: Node

func _ready() -> void:
	_update_geometry()
	if Engine.is_editor_hint():
		return
	if OS.has_feature("web"):
		_field_material.shader = load("res://Shaders/fizzler_web.gdshader") as Shader
	body_entered.connect(_on_body_entered)
	_hum = Audio.play_loop(&"fizzler_hum", self)
	if not inputs.is_empty():
		Wiring.watch(inputs, require_all, func(state: bool) -> void: _set_enabled(not state))

func _update_geometry() -> void:
	if not is_node_ready():
		return
	(_shape.shape as BoxShape3D).size = Vector3(size.x, size.y, 0.4)
	_shape.position.y = size.y * 0.5
	(_field.mesh as QuadMesh).size = size
	_field.position.y = _shape.position.y
	(_posts[0].mesh as BoxMesh).size.y = size.y
	for i in _posts.size():
		_posts[i].position = Vector3((size.x * 0.5 + 0.05) * (-1 if i == 0 else 1), size.y * 0.5, 0)
		var side := -1.0 if i == 0 else 1.0
		_post_models[i] = ModelSwap.sized(self, _post_models[i], post_model, Vector3(-side, size.y, 1.0), Vector3((size.x * 0.5 + 0.05) * side, 0, 0))
		_posts[i].visible = _post_models[i] == null

func _set_enabled(value: bool) -> void:
	enabled = value
	_field.visible = value
	set_deferred("monitoring", value)
	collision_layer = 16 if value else 0
	if is_instance_valid(_hum):
		_hum.stream_paused = not value

func _on_body_entered(body: Node3D) -> void:
	if not enabled:
		return
	if body is CharacterBody3D:
		var removed := false
		for kerd in get_tree().get_nodes_in_group("deployed_kerds"):
			if kerd.has_method("fold_up"):
				kerd.fold_up()
				removed = true
		if body.get("held_body") and is_instance_valid(body.held_body) and body.held_body.has_method("fizzle"):
			body.held_body.fizzle()
			removed = true
		if removed:
			_flash()
	elif body.has_method("fizzle"):
		body.fizzle()
		_flash()

func _flash() -> void:
	var tween := create_tween()
	_field_material.set_shader_parameter(&"flash", 0.6)
	tween.tween_method(func(v: float) -> void: _field_material.set_shader_parameter(&"flash", v), 0.6, 0.0, 0.4)
