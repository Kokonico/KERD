@tool
class_name FacilityCore
extends StaticBody3D

signal damaged(hits_left: int)
signal destroyed

@export var radius := 7.0:
	set(value):
		radius = maxf(value, 0.5)
		_update_geometry()
@export var height := 100.0:
	set(value):
		height = maxf(value, 1.0)
		_update_geometry()
@export var hits_to_destroy := 3
@export var hit_lines: Array[StringName] = []
@export var shielded_line: StringName

@export_group("Shield")
@export var shield_top := 70.0:
	set(value):
		shield_top = value
		_update_geometry()
@export var shield_gap := 1.6:
	set(value):
		shield_gap = maxf(value, 0.2)
		_update_geometry()
@export_range(-180.0, 180.0) var shield_yaw := 0.0:
	set(value):
		shield_yaw = value
		if _shield_pivot:
			_shield_pivot.rotation.y = deg_to_rad(value)

@export_group("Bombs")
@export var bomb_scene: PackedScene = preload("res://Scenes/literal_bomb.tscn")
@export var port_height := 85.0:
	set(value):
		port_height = value
		_update_geometry()
@export var throw_intervals: Array[float] = [4.5, 2.25, 0.75]
@export var max_live_bombs: Array[int] = [3, 5, 9]
@export var start_delay := 2.5
@export var start_active := false

@export_group("Meltdown")
@export var master_explosion_scene: PackedScene = preload("res://Scenes/Effects/master_explosion.tscn")

const TRIM := preload("res://Materials/trim_dark.tres")
const PANEL := preload("res://Materials/surface_metal_moving.tres")
const EXPLOSION_SCENE := preload("res://Scenes/Effects/explosion.tscn")
const SHIELD_PANELS := 12
const SHIELD_IDLE_SPEED := 3.0
const SHIELD_MAX_SPEED := 9.0
const PORT_COUNT := 8
const CALM := Color(0.4, 1.0, 0.5)
const ANGRY := Color(1.0, 0.3, 0.1)

@onready var _column: Node3D = $Column
@onready var _lower_shape: CollisionShape3D = $LowerColumnShape
@onready var _upper_shape: CollisionShape3D = $UpperColumnShape
@onready var _weak_point: StaticBody3D = $WeakPoint
@onready var _weak_collider: CollisionShape3D = $WeakPoint/CollisionShape3D
@onready var _weak_shape := _weak_collider.shape as CylinderShape3D
@onready var _authored_weak_size := Vector2(_weak_shape.radius, _weak_shape.height)
@onready var _authored_weak_offset := _weak_collider.position.y
@onready var _material: ShaderMaterial = $Column/WARDEN/mesh_001.material_override
@onready var _lights := $CoreLights.get_children()
@onready var _shield_pivot: Node3D = $Shield
@onready var _shield_body: StaticBody3D = $Shield/Body
@onready var _shield_visual: Node3D = $Shield/Panels
@onready var _shield_edges: Node3D = $Shield/Edges
@onready var _edge_material: StandardMaterial3D = $Shield/Edges/LeftEdge.mesh.material
@onready var _edge_lights := $Shield/Lights.get_children()
@onready var _ports: Node3D = $Ports
@onready var _port_light: OmniLight3D = $PortLight

var _hits := 0
var _active := false
var _melting := false
var _timer := 0.0
var _live: Array[Node] = []
var _said_shielded := false
var _hum: Node
var _alarm: Node

func _ready() -> void:
	_update_geometry()
	_shield_pivot.rotation.y = deg_to_rad(shield_yaw)
	if Engine.is_editor_hint():
		return
	add_to_group("bomb_targets")
	add_to_group("reset_on_death")
	_hum = Audio.play_loop(&"core_hum", self)
	if start_active:
		wake_up()

func wake_up() -> void:
	if _active or _melting:
		return
	_active = true
	_timer = start_delay

func _update_geometry() -> void:
	if not is_node_ready():
		return

	var vertical_scale := height / 90.0
	var radial_scale := radius / 7.0
	_column.position.y = height * 0.5
	_column.scale = Vector3(radius * 0.5, height / 56.0, radius * 0.5)
	_weak_point.position.y = _column.position.y
	if not Engine.is_editor_hint():
		_weak_shape.radius = _authored_weak_size.x * radial_scale
		_weak_shape.height = _authored_weak_size.y * vertical_scale
		_weak_collider.position.y = _authored_weak_offset * vertical_scale

	var weak_center := _weak_point.position.y + _weak_collider.position.y
	var lower_height := maxf(0.01, weak_center - _weak_shape.height * 0.5)
	var upper_height := maxf(0.01, height - weak_center - _weak_shape.height * 0.5)
	var lower_column := _lower_shape.shape as CylinderShape3D
	var upper_column := _upper_shape.shape as CylinderShape3D
	lower_column.radius = radius * 0.625
	upper_column.radius = lower_column.radius
	lower_column.height = lower_height
	upper_column.height = upper_height
	_lower_shape.position.y = lower_height * 0.5
	_upper_shape.position.y = height - upper_height * 0.5
	for i in _lights.size():
		var light: OmniLight3D = _lights[i]
		light.position.y = height * (i + 0.5) / _lights.size()
		light.omni_range = radius + 40.0

	var shell_radius := radius + shield_gap
	var shield_height := clampf(shield_top, 1.0, height)
	var panel_width := 2.0 * shell_radius * tan(PI / (SHIELD_PANELS * 2)) * 1.04
	var shield_shape := (_shield_body.get_child(0) as CollisionShape3D).shape as BoxShape3D
	shield_shape.size = Vector3(panel_width, shield_height, 0.6)
	for i in SHIELD_PANELS:
		var shape_node := _shield_body.get_child(i) as CollisionShape3D
		var panel := _shield_visual.get_child(i) as Node3D
		var angle := -PI * 0.5 + PI / SHIELD_PANELS * (i + 0.5)
		shape_node.position = Vector3(sin(angle) * shell_radius, shield_height * 0.5, cos(angle) * shell_radius)
		panel.position = shape_node.position
		panel.scale = Vector3(shell_radius / 8.6, shield_height / 70.0, 1.0)
	for side in 2:
		var sign_x := -1.0 if side == 0 else 1.0
		var edge := _shield_edges.get_child(side) as Node3D
		edge.position = Vector3(sign_x * shell_radius, shield_height * 0.5, 0)
		edge.scale.y = shield_height / 70.0
		for i in 2:
			_edge_lights[side * 2 + i].position = Vector3(sign_x * (shell_radius + 1.0), shield_height * (i + 0.5) / 2.0, 0)

	_ports.position.y = clampf(port_height, 0.0, height)
	var port_distance := radius * 0.625 + 0.85
	for i in PORT_COUNT:
		var angle := TAU * i / PORT_COUNT
		_ports.get_child(i).position = Vector3(sin(angle), 0, cos(angle)) * port_distance

func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or _melting:
		return
	var shield_speed := lerpf(SHIELD_IDLE_SPEED, SHIELD_MAX_SPEED, _damage())
	_shield_pivot.rotate_y(deg_to_rad(shield_speed) * delta)
	if not _active:
		return
	for i in range(_live.size() - 1, -1, -1):
		if not is_instance_valid(_live[i]) or not _live[i].is_inside_tree():
			_live.remove_at(i)
	_timer -= delta
	if _timer > 0.0:
		return
	var player := _player()
	if player == null or player.dying or _live.size() >= _by_hits(max_live_bombs, 1):
		_timer = 0.4
		return
	_lob_one(player)
	_timer = _by_hits(throw_intervals, 5.0)

func _player() -> KerdController:
	return get_tree().get_first_node_in_group("player") as KerdController

func _by_hits(values: Array, fallback: Variant) -> Variant:
	if values.is_empty():
		return fallback
	return values[mini(_hits, values.size() - 1)]

func _damage() -> float:
	return clampf(float(_hits) / float(maxi(hits_to_destroy, 1)), 0.0, 1.0)

func _lob_one(player: Node3D) -> void:
	var target := _where_it_lands(player)
	var local := to_local(target)
	var facing := atan2(local.x, local.z)
	var index := posmod(roundi(facing / TAU * PORT_COUNT), PORT_COUNT)
	var muzzle := _ports.get_child(index).get_node("Muzzle") as Marker3D
	var from := muzzle.global_position
	var bomb: Node = bomb_scene.instantiate()
	get_parent().add_child(bomb)
	if bomb.has_method("lob"):
		bomb.lob(from, target + Vector3.UP * 0.5, [self, _shield_body, _weak_point])
	_live.append(bomb)
	Explosion.boom(EXPLOSION_SCENE, get_parent(), from, 1.0, &"bomb_launch", 0.0)
	_port_light.global_position = from
	_port_light.light_energy = 10.0
	create_tween().tween_property(_port_light, ^"light_energy", 0.0, 0.5)

func _where_it_lands(player: Node3D) -> Vector3:
	var feet := player.global_position + Vector3.DOWN * 0.95
	var guess := feet
	if player is CharacterBody3D and not (player as CharacterBody3D).is_on_floor():
		var velocity := (player as CharacterBody3D).velocity
		guess += Vector3(velocity.x, 0.0, velocity.z) * 0.5
	var scatter := Vector2.from_angle(randf() * TAU) * randf_range(0.0, 1.3)
	var space := get_world_3d().direct_space_state
	for candidate: Vector3 in [guess + Vector3(scatter.x, 0.0, scatter.y), guess, feet]:
		var query := PhysicsRayQueryParameters3D.create(candidate + Vector3.UP * 2.5, candidate + Vector3.DOWN * 30.0, 1)
		query.exclude = [get_rid(), _shield_body.get_rid(), _weak_point.get_rid()]
		var hit := space.intersect_ray(query)
		if not hit.is_empty() and absf(hit.position.y - feet.y) < 4.0:
			return hit.position
	return feet

func reset() -> void:
	for bomb in _live:
		if is_instance_valid(bomb) and bomb.has_method("fizzle"):
			bomb.fizzle()
	_live.clear()
	_timer = start_delay + 1.0

func aim_point(from: Vector3, heading: Vector3) -> Vector3:
	if _melting:
		return Vector3.INF
	var center := _weak_collider.global_position
	var offset := center - from
	var along := offset.dot(heading)
	if along <= 0.0:
		return Vector3.INF
	var miss := offset - heading * along
	var flat_miss := Vector2(miss.x, miss.z).length()
	if absf(miss.y) > _weak_shape.height * 0.5 + 0.65 or flat_miss > _weak_shape.radius:
		return Vector3.INF
	var outward := Vector3(-offset.x, 0.0, -offset.z).normalized()
	# Keep the aim point near the glow so throws from high platforms clear their rims.
	var aim_radius := minf(_weak_shape.radius + 0.25, radius * 0.45)
	var entry_height := clampf(offset.y * 0.05, -0.5, 0.5)
	return center + outward * aim_radius + Vector3.UP * entry_height

func ow(bomb: Node, point: Vector3, impact: Node) -> void:
	if _melting or not bomb.get("thrown_by_player"):
		return
	if impact == _weak_point:
		_hit(point)
	elif impact == _shield_body:
		_bonk_off(point)

func _bonk_off(point: Vector3) -> void:
	Audio.play_at(&"shield_deflect", point)
	_edge_material.emission_energy_multiplier = 14.0
	create_tween().tween_property(_edge_material, ^"emission_energy_multiplier", 4.0, 0.8)
	if not _said_shielded and shielded_line != &"":
		_said_shielded = true
		Announcer.say(shielded_line)

func _hit(point: Vector3) -> void:
	_hits += 1
	Audio.play_at(&"core_hit", point)
	for player in get_tree().get_nodes_in_group("player"):
		player.shake(0.6)
	_material.set_shader_parameter(&"damage", _damage())
	var color := CALM.lerp(ANGRY, _damage())
	for light in _lights:
		light.light_color = color
		light.light_energy = 14.0
		create_tween().tween_property(light, ^"light_energy", 3.0 + _damage() * 3.0, 1.2)
	if _hits - 1 < hit_lines.size():
		Announcer.say(hit_lines[_hits - 1])
	var hits_left := hits_to_destroy - _hits
	damaged.emit(hits_left)
	if hits_left <= 0:
		_lose_it()
		return
	_timer = minf(_timer, _by_hits(throw_intervals, 5.0))

func _lose_it() -> void:
	_melting = true
	destroyed.emit()
	for bomb in _live:
		if is_instance_valid(bomb) and bomb.has_method("fizzle"):
			bomb.fizzle()
	_live.clear()
	for player in get_tree().get_nodes_in_group("player"):
		player.invulnerable = true
	Audio.play(&"core_meltdown")
	_alarm = Audio.play_loop(&"core_alarm")
	for light in _lights:
		light.light_color = ANGRY
	if not await _wait(0.8):
		return
	_smash_shield()

	var duration := 7.0
	var elapsed := 0.0
	while elapsed < duration:
		var gap := lerpf(0.65, 0.09, elapsed / duration)
		if not await _wait(gap):
			return
		elapsed += gap
		var progress := elapsed / duration
		_pop(progress)
		_material.set_shader_parameter(&"overload", progress * 0.45)
		for light in _lights:
			light.light_energy = randf_range(2.0, 10.0) * (1.0 + progress)
		if randf() < 0.3 + progress * 0.3:
			_rain_junk()

	Audio.play(&"core_charge")
	var charge := create_tween().set_parallel()
	charge.tween_property(_material, ^"shader_parameter/overload", 1.0, 2.2).set_ease(Tween.EASE_IN)
	for light in _lights:
		charge.tween_property(light, ^"light_color", Color(1.0, 0.95, 0.85), 2.2)
		charge.tween_property(light, ^"light_energy", 40.0, 2.2).set_ease(Tween.EASE_IN)
	for i in 22:
		if not await _wait(0.1):
			return
		for player in get_tree().get_nodes_in_group("player"):
			player.shake(0.04 + i * 0.012)
	if _alarm:
		_alarm.queue_free()
		_alarm = null
	if _hum:
		_hum.queue_free()
		_hum = null

	var blast: Node3D = master_explosion_scene.instantiate()
	get_parent().add_child(blast)
	var player := _player()
	var blast_y := clampf(to_local(player.global_position).y if player else height * 0.5, 0.0, height)
	blast.global_position = to_global(Vector3(0.0, blast_y, 0.0))
	if blast.has_method("play"):
		blast.play()
	if not await _wait(0.25):
		return
	_column.hide()
	_weak_point.collision_layer = 0
	collision_layer = 0
	_ports.hide()
	for light in _lights:
		light.hide()
	if blast.has_signal("engulfed"):
		if not blast.has_method("has_engulfed") or not blast.has_engulfed():
			await blast.engulfed
	else:
		await _wait(1.0)
	var game := get_tree().get_first_node_in_group("game")
	if game and game.has_method("roll_ending"):
		game.roll_ending(0.8)

func _wait(seconds: float) -> bool:
	await get_tree().create_timer(seconds, false).timeout
	return is_inside_tree()

func _pop(progress: float) -> void:
	var player := _player()
	var around := to_local(player.global_position).y if player else height * 0.5
	var y := clampf(around + randf_range(-28.0, 32.0), 2.0, height - 2.0)
	var toward := atan2(to_local(player.global_position).x, to_local(player.global_position).z) if player else 0.0
	var direction := Vector3.BACK.rotated(Vector3.UP, toward + randf_range(-1.3, 1.3))
	var at := to_global(direction * (radius + 0.3) + Vector3.UP * y)
	Explosion.boom(EXPLOSION_SCENE, get_parent(), at, lerpf(2.5, 6.5, progress) * randf_range(0.8, 1.2), &"core_burst", 0.25 + progress * 0.25)

func _smash_shield() -> void:
	_shield_body.collision_layer = 0
	for light in _edge_lights:
		light.hide()
	var player := _player()
	var around := to_local(player.global_position).y if player else shield_top * 0.5
	for piece in _shield_visual.get_children() + _shield_edges.get_children():
		if not piece is Node3D:
			continue
		var node := piece as Node3D
		var start := node.global_transform
		node.reparent(get_parent())
		node.global_transform = start
		var out := node.global_position - global_position
		out.y = 0.0
		out = out.normalized() if out.length() > 0.01 else Vector3.FORWARD
		var time := randf_range(3.0, 4.5)
		var tween := create_tween().set_parallel()
		tween.tween_property(node, ^"global_position:x", node.global_position.x + out.x * randf_range(12.0, 26.0), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(node, ^"global_position:z", node.global_position.z + out.z * randf_range(12.0, 26.0), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(node, ^"global_position:y", node.global_position.y - randf_range(60.0, 120.0), time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tween.tween_property(node, ^"rotation", node.rotation + Vector3(randf_range(-1.5, 1.5), randf_range(-1.0, 1.0), randf_range(-1.5, 1.5)), time)
		tween.chain().tween_callback(node.queue_free)
	var shell := radius + shield_gap
	var yaw := _shield_pivot.rotation.y
	for i in 4:
		var angle := yaw + randf_range(-PI * 0.45, PI * 0.45)
		var at := to_global(Vector3(sin(angle), 0.0, cos(angle)) * shell + Vector3.UP * clampf(around + randf_range(-12.0, 12.0), 2.0, shield_top))
		Explosion.boom(EXPLOSION_SCENE, get_parent(), at, 4.5, &"core_burst", 0.5)

func _rain_junk() -> void:
	var chunk := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(randf_range(1.0, 3.5), randf_range(0.4, 1.4), randf_range(1.0, 3.5))
	box.material = TRIM if randf() < 0.5 else PANEL
	chunk.mesh = box
	get_parent().add_child(chunk)
	var player := _player()
	var top := (player.global_position.y if player else global_position.y + height * 0.5) + 45.0
	var angle := randf() * TAU
	var distance := randf_range(radius + 3.0, radius + 7.0)
	chunk.global_position = global_position + Vector3(sin(angle) * distance, 0.0, cos(angle) * distance)
	chunk.global_position.y = top
	chunk.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	var time := randf_range(2.6, 3.6)
	var tween := create_tween().set_parallel()
	tween.tween_property(chunk, ^"global_position:y", top - 150.0, time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(chunk, ^"rotation", chunk.rotation + Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6)), time)
	tween.chain().tween_callback(chunk.queue_free)
