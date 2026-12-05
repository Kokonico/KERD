class_name LiteralBomb
extends RigidBody3D

signal held
signal thrown
signal dropped
signal landed
signal destroyed

enum State { IDLE, LOBBED, LANDED, HELD, THROWN, GONE }

@export var damage := 110.0
@export var blast_radius := 7.0
@export var lethal_radius := 1.8
@export var held_fuse := 8.0
@export var landed_fuse := 2.5
@export var min_pickup_fuse := 4.0
@export var explosion_size := 4.0
@export var harmless := false
@export var model_scene: PackedScene
@export var glow_mesh: MeshInstance3D
@export var glow_surface := 2

const LOB_GRAVITY_SCALE := 1.0
const LOB_RISE := 4.0
const LOB_MAX_FALL := 13.0
const LOB_BRAKE := 30.0
const AUTO_CATCH_RADIUS := 1.7
const NORMAL_GRAVITY_SCALE := 2.0
const THROW_ASSIST_ANGLE := 0.26
const BEEP_SLOW := 0.6
const BEEP_FAST := 0.07
const EXPLOSION_SCENE := preload("res://Scenes/Effects/explosion.tscn")

@onready var light: OmniLight3D = get_node_or_null("Light")
@onready var trail: GPUParticles3D = get_node_or_null("Trail")
@onready var fuse_sparks: GPUParticles3D = get_node_or_null("FuseSparks")

var state := State.IDLE
var thrown_by_player := false
var fuse := 0.0
var _fuse_running := false
var _beep_timer := 0.0
var _lob_target := Vector3.ZERO
var _passes_through: Array = []
var _glow: StandardMaterial3D

func _ready() -> void:
	if model_scene:
		ModelSwap.apply(get_node_or_null("Model"), model_scene)
	elif glow_mesh:
		_glow = glow_mesh.get_surface_override_material(glow_surface) as StandardMaterial3D
	if OS.has_feature("web"):
		for particles: GPUParticles3D in [trail, fuse_sparks]:
			if particles:
				particles.amount = maxi(2, ceili(particles.amount * 0.5))
				particles.fixed_fps = 20

func lob(from: Vector3, to: Vector3, ignore: Array = []) -> float:
	global_position = from
	for body in ignore:
		if body is PhysicsBody3D:
			add_collision_exception_with(body)
			_passes_through.append(body)
	gravity_scale = LOB_GRAVITY_SCALE
	var g := _gravity().length()
	var apex := maxf(from.y, to.y) + LOB_RISE
	var rise_speed := sqrt(2.0 * g * (apex - from.y))
	var fall_distance := apex - to.y
	var fall_time := fall_distance / LOB_MAX_FALL + LOB_MAX_FALL / (2.0 * g)
	var flight_time := rise_speed / g + fall_time
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	linear_velocity = flat / flight_time + Vector3.UP * rise_speed
	angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	state = State.LOBBED
	_lob_target = to
	if trail:
		trail.emitting = true
	return flight_time

func can_catch() -> bool:
	return state == State.IDLE or state == State.LOBBED or state == State.LANDED

func is_lobbed() -> bool:
	return state == State.LOBBED

func fuse_left() -> float:
	if not _fuse_running:
		return -1.0
	return clampf(fuse / held_fuse, 0.0, 1.0)

func _gravity() -> Vector3:
	var g: float = ProjectSettings.get_setting("physics/3d/default_gravity")
	var direction: Vector3 = ProjectSettings.get_setting("physics/3d/default_gravity_vector")
	return direction * g * gravity_scale

func _physics_process(delta: float) -> void:
	if state == State.GONE:
		return
	if global_position.y < -600.0:
		fizzle()
		return
	if state == State.LOBBED:
		_nudge_lob(delta)
		return
	if not _fuse_running:
		return
	fuse -= delta
	if fuse <= 0.0:
		explode()
		return
	_beep_timer -= delta
	if _beep_timer <= 0.0:
		_beep_timer = lerpf(BEEP_FAST, BEEP_SLOW, clampf(fuse / held_fuse, 0.0, 1.0))
		Audio.play_at(&"bomb_beep", global_position, 0.0, 1.0 + (1.0 - clampf(fuse / held_fuse, 0.0, 1.0)) * 0.4)
		if light:
			light.light_energy = 4.0
			create_tween().tween_property(light, ^"light_energy", 0.5, minf(_beep_timer, 0.25))
		if _glow:
			_glow.emission_energy_multiplier = 8.0
			create_tween().tween_property(_glow, ^"emission_energy_multiplier", 1.5, minf(_beep_timer, 0.25))

func _nudge_lob(delta: float) -> void:
	if linear_velocity.y < 0.0:
		if linear_velocity.y < -LOB_MAX_FALL:
			linear_velocity.y = move_toward(linear_velocity.y, -LOB_MAX_FALL, LOB_BRAKE * delta)
		var height_left := global_position.y - _lob_target.y
		if height_left > 0.3:
			var time_left := height_left / maxf(-linear_velocity.y, 1.0)
			var want := Vector3(_lob_target.x - global_position.x, 0.0, _lob_target.z - global_position.z) / time_left
			linear_velocity.x = move_toward(linear_velocity.x, want.x, 40.0 * delta)
			linear_velocity.z = move_toward(linear_velocity.z, want.z, 40.0 * delta)
	for player in get_tree().get_nodes_in_group("player"):
		var head: Vector3 = player.global_position + Vector3.UP * 0.6
		if head.distance_to(global_position) < AUTO_CATCH_RADIUS and player.has_method("snag"):
			if player.snag(self):
				return

func _light_fuse(seconds: float) -> void:
	fuse = seconds
	_fuse_running = true
	_beep_timer = 0.0
	if fuse_sparks:
		fuse_sparks.emitting = true

func _on_body_entered(body: Node) -> void:
	match state:
		State.LOBBED:
			if body.has_method("snag") and body.snag(self):
				return
			_land()
		State.THROWN:
			explode(body)

func _land() -> void:
	state = State.LANDED
	gravity_scale = NORMAL_GRAVITY_SCALE
	_clear_flight()
	Audio.play_at(&"bomb_land", global_position)
	if not _fuse_running:
		_light_fuse(landed_fuse)
	landed.emit()

func _grabbed() -> void:
	var caught_in_flight := state == State.LOBBED
	state = State.HELD
	gravity_scale = NORMAL_GRAVITY_SCALE
	_clear_flight()
	if caught_in_flight or not _fuse_running:
		_light_fuse(held_fuse)
		Audio.play_at(&"bomb_catch", global_position)
	else:
		fuse = maxf(fuse, min_pickup_fuse)

func _dropped() -> void:
	state = State.LANDED
	if not _fuse_running:
		_light_fuse(landed_fuse)

func _yeeted() -> void:
	state = State.THROWN
	thrown_by_player = true
	if trail:
		trail.emitting = true
	_aimbot()

# lil aimbot: throws that are close enough get bent onto the target
func _aimbot() -> void:
	var speed := linear_velocity.length()
	if speed < 1.0:
		return
	var heading := linear_velocity / speed
	var best := Vector3.INF
	var best_angle := THROW_ASSIST_ANGLE
	for target in get_tree().get_nodes_in_group("bomb_targets"):
		if not target.has_method("aim_point"):
			continue
		var point: Vector3 = target.aim_point(global_position, heading)
		if point == Vector3.INF:
			continue
		var angle := heading.angle_to(point - global_position)
		if angle < best_angle:
			best_angle = angle
			best = point
	if best == Vector3.INF:
		return
	var flight_time := maxf(global_position.distance_to(best) / speed, 0.15)
	linear_velocity = (best - global_position) / flight_time - 0.5 * _gravity() * flight_time

func _clear_flight() -> void:
	for body in _passes_through:
		if is_instance_valid(body):
			remove_collision_exception_with(body)
	_passes_through.clear()
	if trail:
		trail.emitting = false

func explode(impact: Node = null) -> void:
	if state == State.GONE:
		return
	var was_held := state == State.HELD
	state = State.GONE
	_clear_flight()
	var holder: Node = null
	for player in get_tree().get_nodes_in_group("player"):
		if player.has_method("is_holding") and player.is_holding(self):
			holder = player
			player.let_go()
	var parent := get_parent()
	if parent:
		Explosion.boom(EXPLOSION_SCENE, parent, global_position, explosion_size)
	if not harmless:
		_hurt_everyone_nearby(holder if was_held else null)
	if not harmless and thrown_by_player and impact:
		for target in get_tree().get_nodes_in_group("bomb_targets"):
			if target.has_method("ow"):
				target.ow(self, global_position, impact)
	destroyed.emit()
	queue_free()

func _hurt_everyone_nearby(holder: Node) -> void:
	for player in get_tree().get_nodes_in_group("player"):
		if not player.has_method("hurt"):
			continue
		if player == holder:
			player.hurt(damage * 3.0, global_position)
			continue
		var chest: Vector3 = player.global_position + Vector3.UP * 0.4
		var distance := global_position.distance_to(chest)
		if distance >= blast_radius:
			continue
		var falloff := clampf((distance - lethal_radius) / (blast_radius - lethal_radius), 0.0, 1.0)
		var amount := damage * (1.0 - falloff)
		var query := PhysicsRayQueryParameters3D.create(global_position, chest, 1)
		query.exclude = [get_rid()]
		if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			amount *= 0.3
		player.hurt(amount, global_position)

func fizzle() -> void:
	if state == State.GONE:
		return
	state = State.GONE
	_clear_flight()
	for player in get_tree().get_nodes_in_group("player"):
		if player.has_method("is_holding") and player.is_holding(self):
			player.let_go()
	Audio.play_at(&"item_fizzle", global_position)
	destroyed.emit()
	queue_free()
