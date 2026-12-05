class_name KerdlPickup
extends Node3D

signal picked_up
signal activated_changed(active: bool)

@export var announcer_line: StringName
@export var model_scene: PackedScene
@export var pedestal_model: PackedScene

@onready var model: Node3D = $Model
@onready var spot: SpotLight3D = $Spot
@onready var glow: OmniLight3D = $Model/Glow
@onready var area: Area3D = $Area

var active := false
var _taken := false
var _time := 0.0

func _ready() -> void:
	ModelSwap.apply(model, model_scene, [&"Glow"])
	ModelSwap.apply(get_node_or_null("Pedestal/Model"), pedestal_model)
	area.body_entered.connect(_on_body_entered)
	var animation := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if animation and animation.has_animation(KerdController.ANIM_OPEN):
		animation.play(KerdController.ANIM_OPEN)

func _process(delta: float) -> void:
	if _taken:
		return
	_time += delta
	model.rotation.y += delta * 0.8
	model.position.y = 1.55 + sin(_time * 1.6) * 0.08

func _on_body_entered(body: Node3D) -> void:
	if _taken or not body.has_method("give_kerdl"):
		return
	_taken = true
	body.give_kerdl()
	if announcer_line != &"":
		Announcer.say(announcer_line)
	var tween := create_tween().set_parallel()
	tween.tween_property(model, "scale", Vector3.ONE * 0.001, 0.25)
	tween.tween_property(spot, "light_energy", 0.0, 1.5)
	tween.tween_property(glow, "light_energy", 0.0, 0.3)
	tween.chain().tween_callback(model.hide)
	picked_up.emit()
	active = true
	activated_changed.emit(true)
