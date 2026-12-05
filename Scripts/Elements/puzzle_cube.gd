class_name PuzzleCube
extends RigidBody3D

signal held
signal thrown
signal destroyed

const IMPACT_SOUND_SPEED := 2.5

@export var model_scene: PackedScene

var _last_velocity := Vector3.ZERO
var _fizzling := false

func _ready() -> void:
	ModelSwap.apply(get_node_or_null("Model"), model_scene)

func _physics_process(_delta: float) -> void:
	_last_velocity = linear_velocity

func _on_body_entered(body: Node) -> void:
	if _fizzling or freeze:
		return
	if body.has_method("bounce") and body.is_launch_contact(global_position):
		linear_velocity = body.bounce(_last_velocity)
		return
	var impact := (_last_velocity - linear_velocity).length()
	if impact > IMPACT_SOUND_SPEED:
		Audio.play_at(&"cube_impact", global_position, linear_to_db(clampf(impact / 12.0, 0.25, 1.0)))

func fizzle() -> void:
	if _fizzling:
		return
	_fizzling = true
	for player in get_tree().get_nodes_in_group("player"):
		if player.has_method("is_holding") and player.is_holding(self):
			player.let_go()
	Audio.play_at(&"item_fizzle", global_position)
	freeze = true
	collision_layer = 0
	collision_mask = 0
	remove_from_group("grabbable")
	remove_from_group("button_presser")
	destroyed.emit()
	var tween := create_tween().set_parallel()
	var model := get_node_or_null("Model") as Node3D
	if model:
		tween.tween_property(model, "scale", model.scale * 0.05, 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.tween_property(self, "global_position", global_position + Vector3.UP * 0.4, 0.6)
	tween.chain().tween_callback(queue_free)
