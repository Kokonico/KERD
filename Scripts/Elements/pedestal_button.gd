class_name PedestalButton
extends StaticBody3D

signal activated_changed(active: bool)
signal pressed

const CAP_TRAVEL := 0.04

@export var duration := 0.0
@export var interact_prompt := "Press"
@export var enabled := true:
	set(value):
		enabled = value
		if is_node_ready():
			_relight()

@export var model_scene: PackedScene
@export var cap: Node3D
@export var cap_material: StandardMaterial3D

@onready var model: Node3D = $Model
@onready var _light := get_node_or_null("Light") as OmniLight3D

var _cap_rest := Vector3.ZERO
var _cap_press_offset := Vector3.ZERO
var _cap_tween: Tween

var active := false
var _indicator: StandardMaterial3D
var _idle_color := Wiring.COLOR_OFF
var _remaining := 0.0
var _tick_timer := 0.0

func _ready() -> void:
	if model_scene:
		ModelSwap.apply(model, model_scene)
		cap = ModelSwap.part(model, "Cap") as Node3D
		_indicator = Wiring.lamp_mat()
	else:
		_indicator = cap_material if cap_material else Wiring.lamp_mat()
	if cap:
		_cap_rest = cap.position
		_cap_press_offset = cap.basis.y.normalized() * CAP_TRAVEL
	_idle_color = _indicator.emission
	ModelSwap.paint(cap, _indicator)
	_relight()

func _relight() -> void:
	var color := Wiring.COLOR_ON if active else _idle_color
	var brightness := 2.5 if active else 0.35
	_indicator.emission = color
	_indicator.emission_energy_multiplier = brightness if enabled else 0.0
	if _light:
		_light.light_color = color
		_light.visible = enabled

func _noise_spot() -> Vector3:
	return cap.global_position if cap else global_position + Vector3.UP

func interact(_player: Node) -> void:
	if not enabled:
		Audio.play_at(&"button_denied", _noise_spot())
		return
	Audio.play_at(&"pedestal_press", _noise_spot())
	if cap:
		if _cap_tween and _cap_tween.is_valid():
			_cap_tween.kill()
		_cap_tween = create_tween()
		_cap_tween.tween_property(cap, "position", _cap_rest - _cap_press_offset, 0.06)
		_cap_tween.tween_property(cap, "position", _cap_rest, 0.15)
	pressed.emit()
	if duration <= 0.0:
		_set_active(true)
		_set_active.call_deferred(false)
		return
	_remaining = duration
	_tick_timer = 0.0
	_set_active(true)

func _process(delta: float) -> void:
	if not active or duration <= 0.0:
		return
	_remaining -= delta
	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = 1.0 if _remaining > 3.0 else 0.4
		Audio.play_at(&"timer_tick", _noise_spot())
	if _remaining <= 0.0:
		Audio.play_at(&"timer_end", _noise_spot())
		_set_active(false)

func _set_active(value: bool) -> void:
	if value == active:
		return
	active = value
	_relight()
	activated_changed.emit(active)
