class_name ItemDispenser
extends Node3D

signal dispensed(item: Node3D)

@export var item_scene: PackedScene = preload("res://Scenes/Elements/puzzle_cube.tscn")
@export var dispense_on_start := true
@export var replace_when_destroyed := true
@export var inputs: Array[Node] = []
@export var enabled := true
@export var model_scene: PackedScene
@export var hatch: Node3D

const DROP_DELAY := 0.6

@onready var spawn_point: Marker3D = $SpawnPoint
@onready var model: Node3D = $Model

var current_item: Node3D
var _was_active := false
var _busy := false

func _ready() -> void:
	if model_scene:
		ModelSwap.apply(model, model_scene)
		hatch = ModelSwap.part(model, "Hatch") as Node3D
	for source in inputs:
		if source and source.has_signal("activated_changed"):
			source.activated_changed.connect(_inputs_poked)
	if dispense_on_start:
		_spit_out.call_deferred(false)

func _inputs_poked(_active: bool) -> void:
	var now := Wiring.is_it_on(inputs, false)
	if now and not _was_active:
		_spit_out(true)
	_was_active = now

func spit_out() -> void:
	_spit_out(true)

func _spit_out(replace_existing: bool) -> void:
	if _busy or not enabled:
		return
	_busy = true
	if is_instance_valid(current_item):
		if not replace_existing:
			_busy = false
			return
		var old := current_item
		current_item = null
		if old.has_method("fizzle"):
			old.fizzle()
		else:
			old.queue_free()
	Audio.play_at(&"dispenser_drop", spawn_point.global_position)
	if hatch:
		create_tween().tween_property(hatch, "scale:x", 0.05, 0.2)
	await get_tree().create_timer(DROP_DELAY * 0.5).timeout
	if not is_inside_tree():
		return
	var item: Node3D = item_scene.instantiate()
	get_parent().add_child(item)
	item.global_position = spawn_point.global_position
	item.global_rotation = Vector3(0.0, randf() * TAU, 0.0)
	current_item = item
	if item.has_signal("destroyed"):
		item.destroyed.connect(_item_died.bind(item))
	dispensed.emit(item)
	await get_tree().create_timer(DROP_DELAY).timeout
	if is_inside_tree() and hatch:
		create_tween().tween_property(hatch, "scale:x", 1.0, 0.25)
	_busy = false

func _item_died(item: Node3D) -> void:
	if item != current_item:
		return
	current_item = null
	if replace_when_destroyed and enabled:
		await get_tree().create_timer(1.0).timeout
		if is_inside_tree() and enabled and not is_instance_valid(current_item):
			_spit_out(false)
