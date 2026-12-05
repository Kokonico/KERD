extends StaticBody3D
@export var bounce_strength := 20.0
# how much incoming speed comes back out. 1.0 = chained bounces keep their height
@export var restitution := 1.0
# > 0 = always launch at exactly this speed no matter how fast you came in. beats the level's override
@export var launch_speed_override := 0.0

@export_group("Funnel")
# invisible funnel that sucks you onto the kerd if you're roughly headed at it (portal 2 style)
@export var funnel_enabled := true
# how far out it reaches
@export var funnel_length := 25.0
# how far off-center you can be and still get pulled in
@export var funnel_radius := 3.5
# how hard it steers you
@export var funnel_strength := 6.0
# gotta be moving at the kerd at least this fast
@export var funnel_min_approach_speed := 4.0
@export_group("")

@export var deployed := false

# cap so it can't yank you around right before you land
const FUNNEL_MAX_SIDE_SPEED := 30.0
const MOUNT_HEIGHT := 0.9

@onready var kerdmodel: Node3D = $KERDmodel
@onready var model_scale: Vector3 = kerdmodel.scale

var _squash_tween: Tween
var _packing_away := false

func _ready() -> void:
	add_to_group("kerds")
	if deployed:
		kerdmodel.scale = model_scale * 0.2
		var deploy_tween := create_tween()
		deploy_tween.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
		deploy_tween.tween_property(kerdmodel, "scale", model_scale, 0.5)

func is_launch_contact(body_position: Vector3) -> bool:
	var up := global_basis.y.normalized()
	var mount := global_position - up * MOUNT_HEIGHT
	return not _packing_away and (body_position - mount).dot(up) > 0.0

func bounce(incoming: Vector3) -> Vector3:
	var up := global_basis.y.normalized()
	var result := _bounce_velocity(incoming, up)
	Audio.play_at(&"kerd_bounce", global_position, 0.0, clampf(0.8 + result.length() / 160.0, 0.85, 1.3))
	_squash()
	return result

func _bounce_velocity(incoming: Vector3, up: Vector3) -> Vector3:
	var override_speed := _launch_speed_override()
	if override_speed > 0.0:
		return up * override_speed

	var side := incoming - up * incoming.dot(up)
	var downhill := Vector3.DOWN - up * Vector3.DOWN.dot(up)
	if downhill.length_squared() > 0.0001:
		downhill = downhill.normalized()
		side -= downhill * maxf(side.dot(downhill), 0.0)

	var out_speed := maxf(bounce_strength, (incoming - side).length() * restitution)
	return up * out_speed + side

# steer people heading at the kerd onto the middle of it
func funnel(body_position: Vector3, velocity: Vector3, delta: float) -> Vector3:
	if not funnel_enabled or _packing_away:
		return velocity
	var up := global_basis.y.normalized()
	var offset := body_position - global_position
	var distance := offset.dot(up)
	var approach_speed := -velocity.dot(up)
	if distance < 0.0 or distance > funnel_length or approach_speed < funnel_min_approach_speed:
		return velocity

	var side_offset := offset - up * distance
	var side_velocity := velocity - up * velocity.dot(up)
	var time_to_land := distance / approach_speed
	# only near misses, so you can still fly past on purpose
	if (side_offset + side_velocity * time_to_land).length() > funnel_radius:
		return velocity

	var target_side_velocity := (-side_offset / maxf(time_to_land, 0.05)).limit_length(FUNNEL_MAX_SIDE_SPEED)
	var new_side_velocity := side_velocity.lerp(target_side_velocity, 1.0 - exp(-funnel_strength * delta))
	var correction := new_side_velocity - side_velocity
	if absf(up.y) > 0.5:
		correction.y = 0.0
	return velocity + correction

func fold_up() -> void:
	if _packing_away:
		return
	_packing_away = true
	remove_from_group("deployed_kerds")
	remove_from_group("kerds")
	collision_layer = 0
	Audio.play_at(&"kerd_remove", global_position)
	var tween := create_tween().set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
	tween.tween_property(kerdmodel, "scale", model_scale * 0.05, 0.25)
	tween.tween_callback(queue_free)

func _squash() -> void:
	if _packing_away or (deployed and kerdmodel.scale.x < model_scale.x * 0.9):
		return
	if _squash_tween and _squash_tween.is_valid():
		_squash_tween.kill()
	kerdmodel.scale = model_scale * Vector3(1.08, 0.55, 1.08)
	_squash_tween = create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_ELASTIC)
	_squash_tween.tween_property(kerdmodel, "scale", model_scale, 0.45)

func _launch_speed_override() -> float:
	if launch_speed_override > 0.0:
		return launch_speed_override
	var level := get_tree().get_first_node_in_group("levels") as BaseLevel
	return level.kerd_launch_speed_override if level else 0.0
