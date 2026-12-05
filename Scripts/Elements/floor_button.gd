class_name FloorButton
extends StaticBody3D

signal activated_changed(active: bool)

@export var player_can_press := true
@export var pad: MeshInstance3D
@export var model_scene: PackedScene

const PAD_TRAVEL := 0.09
const SEAT_PULL := 14.0
const SEAT_MAX_SPEED := 3.0

@onready var model: Node3D = $Model

var _pad_rest := 0.0

var active := false
var _pressers: Array[Node3D] = []
var _pad_tween: Tween
var _glow: StandardMaterial3D

func _ready() -> void:
	set_physics_process(false)
	if model_scene:
		ModelSwap.apply(model, model_scene)
		pad = ModelSwap.part(model, "Pad") as MeshInstance3D
	if pad:
		_pad_rest = pad.position.y
		_glow = pad.get_surface_override_material(0) as StandardMaterial3D

func _physics_process(_delta: float) -> void:
	var before := _pressers.size()
	_pressers = _pressers.filter(func(body: Node3D) -> bool: return is_instance_valid(body) and body.is_inside_tree())
	if _pressers.size() != before:
		_recheck()
	for body in _pressers:
		if body is RigidBody3D and not body.freeze and body.linear_velocity.length() < SEAT_MAX_SPEED:
			var offset := global_position - body.global_position
			offset.y = 0.0
			if offset.length() > 0.08:
				body.apply_central_force(offset.limit_length(1.0) * body.mass * SEAT_PULL)

func _on_body_entered(body: Node3D) -> void:
	if _counts(body) and not body in _pressers:
		_pressers.append(body)
		_recheck()

func _on_body_exited(body: Node3D) -> void:
	_pressers.erase(body)
	_recheck()

func _counts(body: Node3D) -> bool:
	return (body is CharacterBody3D and player_can_press) or body.is_in_group("button_presser")

func _recheck() -> void:
	var pressed := not _pressers.is_empty()
	if pressed == active:
		return
	active = pressed
	set_physics_process(active)
	if _glow:
		_glow.emission = Wiring.COLOR_ON if active else Wiring.COLOR_OFF
		_glow.emission_energy_multiplier = 2.5 if active else 0.4
	Audio.play_at(&"button_press" if active else &"button_release", global_position)
	if _pad_tween and _pad_tween.is_valid():
		_pad_tween.kill()
	if pad:
		_pad_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		_pad_tween.tween_property(pad, "position:y", _pad_rest - PAD_TRAVEL if active else _pad_rest, 0.18)
	activated_changed.emit(active)
