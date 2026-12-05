class_name KerdTarget
extends StaticBody3D

signal activated_changed(active: bool)

@export var duration := 0.0

@export var model_scene: PackedScene

@onready var model: Node3D = $Model

var rings: Node3D

var active := false
var _indicator: StandardMaterial3D
var _remaining := 0.0

func _ready() -> void:
	ModelSwap.apply(model, model_scene)
	rings = ModelSwap.part(model, "Rings") as Node3D
	_indicator = Wiring.lamp_mat()
	ModelSwap.paint(rings, _indicator)
	ModelSwap.paint(ModelSwap.part(model, "Bullseye"), _indicator)

func got_kerded(_point: Vector3) -> void:
	Audio.play_at(&"target_hit", global_position)
	if rings:
		var punch := create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		rings.scale = Vector3.ONE * 1.25
		punch.tween_property(rings, "scale", Vector3.ONE, 0.5)
	_remaining = duration
	_set_active(true)

func _process(delta: float) -> void:
	if not active or duration <= 0.0:
		return
	_remaining -= delta
	if _remaining <= 0.0:
		Audio.play_at(&"timer_end", global_position)
		_set_active(false)

func _set_active(value: bool) -> void:
	if value == active:
		return
	active = value
	Wiring.light_lamp(_indicator, active)
	activated_changed.emit(active)
