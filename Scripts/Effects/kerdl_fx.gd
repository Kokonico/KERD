extends Node3D

const FIRE_PARTICLES: Array[String] = ["FlashBurst", "Sparks", "Smoke"]
const FLASH_ENERGY := 3.0

@onready var flash_light: OmniLight3D = get_node_or_null("FlashLight")
@onready var muzzle_ring: MeshInstance3D = get_node_or_null("MuzzleRing")
@onready var beam: MeshInstance3D = get_node_or_null("Beam")
@onready var beam_motes: GPUParticles3D = get_node_or_null("BeamMotes")
@onready var hold_swirl: GPUParticles3D = get_node_or_null("HoldSwirl")
@onready var hold_light: OmniLight3D = get_node_or_null("HoldLight")

var _target: Node3D
var _hold := 0.0
var _hum: Node
var _beam_material: ShaderMaterial
var _motes_material: ParticleProcessMaterial
var _ring_material: StandardMaterial3D
var _hold_light_energy := 1.0
var _flash_tween: Tween

func _ready() -> void:
	if OS.has_feature("web"):
		for particles: GPUParticles3D in find_children("*", "GPUParticles3D", false, false):
			particles.amount = maxi(2, ceili(particles.amount * 0.5))
			particles.fixed_fps = 20
	for node: Node3D in [beam, beam_motes, hold_swirl, hold_light]:
		if node:
			node.top_level = true
			node.visible = false
	if beam:
		_beam_material = (beam.material_override as ShaderMaterial).duplicate() if beam.material_override else null
		beam.material_override = _beam_material
	if beam_motes:
		_motes_material = (beam_motes.process_material as ParticleProcessMaterial).duplicate()
		beam_motes.process_material = _motes_material
		beam_motes.emitting = false
	if hold_swirl:
		hold_swirl.emitting = false
	if hold_light:
		_hold_light_energy = hold_light.light_energy
	if muzzle_ring:
		muzzle_ring.visible = false
		if muzzle_ring.material_override is StandardMaterial3D:
			_ring_material = muzzle_ring.material_override.duplicate()
			muzzle_ring.material_override = _ring_material

func pew() -> void:
	for particle_name in FIRE_PARTICLES:
		var particles := get_node_or_null(particle_name) as GPUParticles3D
		if particles:
			particles.restart()
	if flash_light:
		if _flash_tween:
			_flash_tween.kill()
		flash_light.show()
		flash_light.light_energy = FLASH_ENERGY
		_flash_tween = create_tween()
		_flash_tween.tween_property(flash_light, ^"light_energy", 0.0, 0.14).set_ease(Tween.EASE_OUT)
		_flash_tween.tween_callback(flash_light.hide)
	if muzzle_ring:
		muzzle_ring.visible = true
		muzzle_ring.scale = Vector3.ONE * 0.15
		var tween := create_tween().set_parallel()
		tween.tween_property(muzzle_ring, ^"scale", Vector3.ONE, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		if _ring_material:
			_ring_material.albedo_color.a = 1.0
			tween.tween_property(_ring_material, ^"albedo_color:a", 0.0, 0.16)
		tween.chain().tween_callback(muzzle_ring.hide)

func beam_onto(target: Node3D) -> void:
	_target = target
	var holding := is_instance_valid(target)
	if beam_motes:
		beam_motes.emitting = holding
	if hold_swirl:
		hold_swirl.emitting = holding
	if holding and _hum == null:
		_hum = Audio.play_loop(&"kerdl_hold", self)
	elif not holding and _hum:
		_hum.queue_free()
		_hum = null

func _process(delta: float) -> void:
	var holding := is_instance_valid(_target) and _target.is_inside_tree()
	_hold = move_toward(_hold, 1.0 if holding else 0.0, delta * (8.0 if holding else 5.0))
	var show := _hold > 0.001 and holding
	for node: Node3D in [beam, beam_motes, hold_swirl, hold_light]:
		if node:
			node.visible = show or (node is GPUParticles3D and (node as GPUParticles3D).emitting)
	if not holding:
		return
	var from := global_position
	var to := _target.global_position
	var length := maxf(from.distance_to(to), 0.05)
	var along := (to - from) / length
	var side := Vector3.UP if absf(along.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
	var x_axis := side.cross(along).normalized()
	var z_axis := x_axis.cross(along).normalized()
	var frame := Transform3D(Basis(x_axis, along, z_axis), (from + to) * 0.5)
	if beam:
		beam.global_transform = frame.scaled_local(Vector3(_hold, length, _hold))
		if _beam_material:
			_beam_material.set_shader_parameter(&"intensity", _hold)
			_beam_material.set_shader_parameter(&"length", length)
	if beam_motes:
		beam_motes.global_transform = frame
		if _motes_material:
			_motes_material.emission_box_extents = Vector3(0.03, length * 0.45, 0.03)
	if hold_swirl:
		hold_swirl.global_position = to
	if hold_light:
		hold_light.global_position = from.lerp(to, 0.6)
		hold_light.light_energy = _hold_light_energy * _hold * (0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.012))

func _exit_tree() -> void:
	if _hum:
		_hum.queue_free()
