class_name PuzzleDoor
extends Node3D

signal opened
signal closed

@export var inputs: Array[Node] = []
@export var require_all := true
@export var start_open := false
@export var latch := false

const PANEL_CLOSED_X := 0.75
const PANEL_OPEN_X := 2.3
const MOVE_TIME := 0.5
const LAMP_SPACING := 0.5

@export_group("Models")
@export var frame_model: PackedScene
@export var left_panel_model: PackedScene
@export var right_panel_model: PackedScene
@export_group("")

@onready var left_panel: AnimatableBody3D = $LeftPanel
@onready var right_panel: AnimatableBody3D = $RightPanel
@onready var _off_lamps: MultiMesh = $Lamps/Off.multimesh
@onready var _on_lamps: MultiMesh = $Lamps/On.multimesh

var is_open := false
var _tween: Tween
var _seam_material: StandardMaterial3D

func _ready() -> void:
	ModelSwap.apply(get_node_or_null("Frame/Model"), frame_model)
	ModelSwap.apply(left_panel.get_node_or_null("Model"), left_panel_model)
	ModelSwap.apply(right_panel.get_node_or_null("Model"), right_panel_model)
	_seam_material = Wiring.lamp_mat()
	for panel in [left_panel, right_panel]:
		ModelSwap.paint(ModelSwap.part(panel.get_node_or_null("Model"), "Seam"), _seam_material)
	var lamp_count := maxi(inputs.size(), 1) * 2
	_off_lamps.instance_count = lamp_count
	_on_lamps.instance_count = lamp_count
	for source in inputs:
		if source and "active" in source and source.has_signal("activated_changed"):
			source.activated_changed.connect(_update_lamps.unbind(1))
	_update_lamps()
	if start_open:
		_set_open(true, true)
	if not inputs.is_empty():
		Wiring.watch(inputs, require_all, func(state: bool) -> void:
			_set_open(state or (latch and is_open)))

func open() -> void:
	_set_open(true)

func close() -> void:
	_set_open(false)

func _set_open(value: bool, instant := false) -> void:
	if value == is_open and not instant:
		return
	is_open = value
	Wiring.light_lamp(_seam_material, is_open)
	_update_lamps()
	if _tween and _tween.is_valid():
		_tween.kill()
	var x := PANEL_OPEN_X if is_open else PANEL_CLOSED_X
	if instant:
		left_panel.position.x = -x
		right_panel.position.x = x
	else:
		Audio.play_at(&"door_open" if is_open else &"door_close", global_position + Vector3.UP * 1.75)
		_tween = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		_tween.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
		_tween.tween_property(left_panel, "position:x", -x, MOVE_TIME)
		_tween.tween_property(right_panel, "position:x", x, MOVE_TIME)
	if is_open:
		opened.emit()
	else:
		closed.emit()

func _update_lamps() -> void:
	var count := maxi(inputs.size(), 1)
	var off_count := 0
	var on_count := 0
	for i in count:
		var source := inputs[i] if i < inputs.size() else null
		var on: bool = source.active if source and "active" in source else is_open
		var x := (i - (count - 1) * 0.5) * LAMP_SPACING
		var multimesh := _on_lamps if on else _off_lamps
		var index := on_count if on else off_count
		multimesh.set_instance_transform(index, Transform3D(Basis.IDENTITY, Vector3(x, 0.0, -0.53)))
		multimesh.set_instance_transform(index + 1, Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.53)))
		if on:
			on_count += 2
		else:
			off_count += 2
	_off_lamps.visible_instance_count = off_count
	_on_lamps.visible_instance_count = on_count
