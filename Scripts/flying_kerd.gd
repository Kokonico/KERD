class_name FlyingKerd
extends Node3D

const KERD = preload("uid://cdkfp1xh3dbn0")

const HIT_MASK := 1 | 8 | 16
const SPEED := 75.0
const MAX_TRAVEL := 260.0
const VISUAL_CONVERGE_DISTANCE := 6.0
# Height of the KERD base
const SURFACE_OFFSET := 0.9

@onready var gpu_particles_3d: GPUParticles3D = $GPUParticles3D
@onready var model: Node3D = $"KERD Kinetic Energy Redirection Device"
@onready var glow: OmniLight3D = $Glow

var direction := Vector3.FORWARD
var speed := SPEED
var travelled := 0.0
var exclude: Array[RID] = []
var visual_offset := Vector3.ZERO
var spent := false

func _ready() -> void:
	if OS.has_feature("web"):
		gpu_particles_3d.amount = 40
		gpu_particles_3d.fixed_fps = 20

static func sticks_to(collider: Object) -> bool:
	return collider is Node and (collider as Node).is_in_group("KERDable")

func launch(origin: Vector3, visual_origin: Vector3, dir: Vector3, inherited_speed: float, ignore: Array[RID]) -> void:
	direction = dir.normalized()
	speed = SPEED + maxf(inherited_speed, 0.0)
	exclude = ignore
	global_position = origin
	visual_offset = visual_origin - origin
	look_at(origin + direction, Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT)
	model.global_position = visual_origin
	glow.global_position = visual_origin

func _physics_process(delta: float) -> void:
	if spent:
		return
	var step := speed * delta
	var from := global_position
	var to := from + direction * step
	var query := PhysicsRayQueryParameters3D.create(from, to, HIT_MASK)
	query.exclude = exclude
	query.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		global_position = hit.position
		_smack(hit)
		return
	global_position = to
	travelled += step
	var converge := clampf(1.0 - travelled / VISUAL_CONVERGE_DISTANCE, 0.0, 1.0)
	model.global_position = global_position + visual_offset * converge
	glow.global_position = model.global_position
	model.rotate_object_local(Vector3.FORWARD, delta * 14.0)
	if travelled >= MAX_TRAVEL:
		_fizzle(false)

func _smack(hit: Dictionary) -> void:
	var collider: Object = hit.collider
	if collider and collider.has_method("got_kerded"):
		collider.got_kerded(hit.position)
	if sticks_to(collider):
		_stick(collider as Node3D, hit.position, hit.normal)
	else:
		_fizzle(true)

func _stick(body: Node3D, point: Vector3, normal: Vector3) -> void:
	spent = true
	# one kerd at a time!
	for old_kerd in get_tree().get_nodes_in_group("deployed_kerds"):
		if old_kerd.has_method("fold_up"):
			old_kerd.fold_up()
		else:
			old_kerd.queue_free()
	var new_kerd: Node3D = KERD.instantiate()
	new_kerd.deployed = true
	new_kerd.add_to_group("player_kerds")
	new_kerd.add_to_group("deployed_kerds")
	body.add_child(new_kerd)
	new_kerd.global_transform = Transform3D(_surface_basis(normal), point + normal * SURFACE_OFFSET)
	Audio.play_at(&"kerd_deploy", point)
	queue_free()

func _fizzle(with_effect: bool) -> void:
	spent = true
	model.visible = false
	glow.visible = false
	if not with_effect:
		queue_free()
		return
	Audio.play_at(&"kerd_fizzle", global_position)
	gpu_particles_3d.global_position = global_position
	gpu_particles_3d.restart()
	await gpu_particles_3d.finished
	queue_free()

func _surface_basis(normal: Vector3) -> Basis:
	var forward := direction - normal * direction.dot(normal)
	if forward.length_squared() < 0.0001:
		forward = Vector3.FORWARD if absf(normal.dot(Vector3.UP)) > 0.99 else Vector3.UP
		forward -= normal * forward.dot(normal)
	return Basis.looking_at(forward.normalized(), normal)
