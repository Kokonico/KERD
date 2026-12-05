class_name Explosion
extends Node3D

const SCENE_PATH := "res://Scenes/Effects/explosion.tscn"
const BASE_SIZE := 4.0

@export var size := 4.0
@export var duration := 2.0
@export var light_energy := 16.0
@export var sound: StringName = &"bomb_explode"
@export var shake := 0.9
@export var shake_range := 45.0
@export var play_on_ready := false

@onready var fireball: MeshInstance3D = get_node_or_null("Fireball")
@onready var flash: OmniLight3D = get_node_or_null("Flash")
@onready var shockwave: MeshInstance3D = get_node_or_null("Shockwave")

static func boom(parent: Node, at: Vector3, blast_size := BASE_SIZE, sound_id := &"bomb_explode", shake_amount := 0.9) -> Explosion:
	var explosion: Explosion = (load(SCENE_PATH) as PackedScene).instantiate()
	explosion.size = blast_size
	explosion.sound = sound_id
	explosion.shake = shake_amount
	parent.add_child(explosion)
	explosion.global_position = at
	explosion.play()
	return explosion

func _ready() -> void:
	if OS.has_feature("web"):
		for particles: GPUParticles3D in find_children("*", "GPUParticles3D", false, false):
			particles.amount = maxi(2, ceili(particles.amount * 0.5))
			particles.fixed_fps = 20
	if play_on_ready:
		play.call_deferred()

func play() -> void:
	var k := size / BASE_SIZE
	var longest := duration
	if fireball:
		var material := fireball.get_active_material(0) as ShaderMaterial
		if material:
			material = material.duplicate()
			fireball.material_override = material
			material.set_shader_parameter(&"size", size)
			material.set_shader_parameter(&"seed", randf() * 100.0)
			material.set_shader_parameter(&"progress", 0.0)
			fireball.custom_aabb = AABB(-Vector3.ONE * size * 1.8, Vector3.ONE * size * 3.6)
			var grow := create_tween()
			grow.tween_property(material, ^"shader_parameter/progress", 1.0, duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	if flash:
		flash.omni_range = maxf(flash.omni_range, size * 6.0)
		flash.light_energy = light_energy
		create_tween().tween_property(flash, ^"light_energy", 0.0, duration * 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	for particles in find_children("*", "GPUParticles3D", false, false):
		var emitter := particles as GPUParticles3D
		var process := emitter.process_material as ParticleProcessMaterial
		if process and not is_equal_approx(k, 1.0):
			process = process.duplicate()
			process.initial_velocity_min *= k
			process.initial_velocity_max *= k
			process.scale_min *= k
			process.scale_max *= k
			process.emission_sphere_radius *= k
			emitter.process_material = process
		emitter.restart()
		emitter.emitting = true
		longest = maxf(longest, emitter.lifetime + 0.2)
	if shockwave:
		var material := shockwave.material_override as ShaderMaterial
		if material:
			material = material.duplicate()
			shockwave.material_override = material
			material.set_shader_parameter(&"progress", 0.0)
			create_tween().tween_property(material, ^"shader_parameter/progress", 1.0, 0.7)
		shockwave.scale = Vector3.ONE * 0.1
		create_tween().tween_property(shockwave, ^"scale", Vector3.ONE * size * 2.5, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	if sound != &"":
		Audio.play_at(sound, global_position)
	for player in get_tree().get_nodes_in_group("player"):
		var distance := global_position.distance_to(player.global_position)
		var amount := shake * clampf(1.0 - distance / (shake_range * k), 0.0, 1.0)
		if amount > 0.02:
			player.shake(amount)
	get_tree().create_timer(longest, false).timeout.connect(queue_free)
