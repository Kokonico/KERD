extends Node3D

signal engulfed

@export var wave_speed := 32.0
@export var flash_energy := 82.0
@export var ripple_speed := 95.0

@onready var fireball: Node = get_node_or_null("Fireball")
@onready var column: Node3D = get_node_or_null("Column")
@onready var flash: OmniLight3D = get_node_or_null("Flash")
@onready var white_core: MeshInstance3D = get_node_or_null("WhiteCore")
@onready var shockwave: MeshInstance3D = get_node_or_null("Shockwave")
@onready var echo_ring: MeshInstance3D = get_node_or_null("EchoRing")
@onready var pressure_wave: MeshInstance3D = get_node_or_null("PressureWave")

var _wave_radius := 0.0
var _running := false
var _engulfed := false
var _wave_material: ShaderMaterial

func play() -> void:
	_running = true
	Audio.play(&"master_explosion")
	if fireball and fireball.has_method("play"):
		fireball.play()
	if column:
		for child in column.get_children():
			if child.has_method("play"):
				var delay := absf((child as Node3D).position.y) / ripple_speed
				get_tree().create_timer(delay, false).timeout.connect(child.play)
	if flash:
		flash.light_energy = flash_energy
		create_tween().tween_property(flash, ^"light_energy", 0.0, 3.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	if white_core:
		white_core.scale = Vector3.ONE * 0.5
		var tween := create_tween().set_parallel()
		tween.tween_property(white_core, ^"scale", Vector3.ONE * 54.0, 0.65).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(white_core, ^"transparency", 1.0, 1.3).set_delay(0.15)
	if shockwave:
		_expand_ring(shockwave, 195.0, 2.1, 0.0)
	if echo_ring:
		_expand_ring(echo_ring, 155.0, 2.6, 0.28)
	if pressure_wave:
		_wave_material = pressure_wave.material_override as ShaderMaterial
	for player in get_tree().get_nodes_in_group("player"):
		player.shake(1.0)
	get_tree().create_timer(10.0, false).timeout.connect(queue_free)

func has_engulfed() -> bool:
	return _engulfed

func _expand_ring(ring: MeshInstance3D, radius: float, duration: float, delay: float) -> void:
	var material := ring.material_override as ShaderMaterial
	var tween := create_tween()
	tween.tween_callback(ring.show).set_delay(delay)
	tween.tween_property(ring, ^"scale", Vector3.ONE * radius, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(material, ^"shader_parameter/progress", 1.0, duration)
	tween.tween_callback(ring.hide)

func _process(delta: float) -> void:
	if not _running:
		return
	_wave_radius += wave_speed * delta
	if pressure_wave:
		pressure_wave.scale = Vector3.ONE * maxf(_wave_radius, 0.1)
		if _wave_material:
			_wave_material.set_shader_parameter(&"intensity", clampf(1.0 - _wave_radius / 220.0, 0.0, 1.0))
	if _engulfed:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null or _wave_radius >= global_position.distance_to(camera.global_position):
		_engulfed = true
		for player in get_tree().get_nodes_in_group("player"):
			player.shake(1.0)
			var push: Vector3 = player.global_position - global_position
			push.y = 0.0
			player.velocity += push.normalized() * 14.0 + Vector3.UP * 6.0
		engulfed.emit()
