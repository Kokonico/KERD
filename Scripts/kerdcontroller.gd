class_name KerdController
extends CharacterBody3D

signal kerdl_obtained
signal health_changed(health: float, max_health: float)
signal died
signal kerd_shot

@onready var camera_3d: Camera3D = $Pivot/Camera3D
@onready var pivot: Node3D = $Pivot
@onready var view_model: Node3D = $ViewModel
@onready var gun: Node3D = $ViewModel/Gun
@onready var kerdl_animation: AnimationPlayer = get_node_or_null("ViewModel/Gun/KERDL V2 DEMO/AnimationPlayer")
@onready var shooting_everywhere: GPUParticles3D = $ViewModel/Gun/ShootingEverywhere
@onready var hold_spring: SpringArm3D = $ViewModel/Gun/HoldSpring
@onready var hold_point: Node3D = $ViewModel/Gun/HoldSpring/HoldPoint
@onready var hud: PlayerHud = $HUD
@onready var kerdl_fx: Node3D = get_node_or_null("ViewModel/Gun/KerdlFX")
@onready var _body_shape: CollisionShape3D = $CollisionShape3D
@onready var _standing_shape := _body_shape.shape as CapsuleShape3D
@onready var _standing_transform := _body_shape.transform
@onready var _slide_sparks: GPUParticles3D = $SlideSparks
@onready var _slide_burst: GPUParticles3D = $SlideBurst

@export var speed := 12.0
@export var air_speed := 20.0
@export var jump_velocity := 9.0
@export var air_accel := 40.0
@export var gravity_scale := 2.0
@export var mouse_sensitivity := 0.003
@export var has_kerdl := true
@export var shot_trail_mesh: Mesh

@export_group("Health")
@export var max_health := 100.0
@export var regen_delay := 3.0
@export var regen_rate := 35.0
@export_group("")
var health := 100.0
var invulnerable := false
var _since_hurt := 99.0

const FLYING_KERD = preload("uid://dws2ata5x1mbo")
const AIR_MUSIC = preload("res://Audio/Music/MovingFast.wav")

const gun_weight := 15.0

# ignore the floor for a sec after a launch, or angled kerds count as floor and friction eats it
const LAUNCH_GRACE_TIME := 0.15
var launch_grace := 0.0

const COYOTE_TIME := 0.12
const JUMP_BUFFER_TIME := 0.14
var coyote_timer := 0.0
var jump_buffer := 0.0

const SLIDE_BOOST := 1.6
const SLIDE_CRUISE := 1.22
const SLIDE_DRAG := 6.8
const SLIDE_MIN_SPEED := 6.0
const SLIDE_STEER := 3.4
const SLIDE_FOV_BONUS := 4.0
const SLIDE_LEAN := 0.028
var _sliding := false
var _slide_ready := true
var _slide_shape: CapsuleShape3D
var _standing_query := PhysicsShapeQueryParameters3D.new()
var _stance_drop := 0.0
var _slide_lean := 0.0
var _scrape: AudioStreamPlayer3D

const SHOOT_COOLDOWN := 0.22
var shoot_cooldown := 0.0
const AIM_RANGE := 250.0

const FOOTSTEP_DISTANCE := 3.3
var footstep_travel := 0.0

const FOV_SPEED_SCALE := 0.25
const FOV_MAX_BONUS := 28.0
const FOV_SMOOTHING := 6.0
const PIVOT_HEIGHT := 0.6
var land_dip := 0.0
var land_dip_velocity := 0.0
var shake_trauma := 0.0
var shake_time := 0.0
var was_on_floor := true
var fall_speed := 0.0

var gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity") * gravity_scale

const ANIM_FIRE := &"ArmatureAction"
const ANIM_OPEN := &"ArmatureAction_001"
const ANIM_CLOSE := &"ArmatureAction_002"
const ANIM_BLEND := 0.08
const RECOIL_STIFFNESS := 260.0
const RECOIL_DAMPING := 22.0
const WALK_BOB_SPEED_THRESHOLD := 2.0
var recoil_pos := Vector3.ZERO
var recoil_pos_velocity := Vector3.ZERO
var recoil_rot := Vector3.ZERO
var recoil_rot_velocity := Vector3.ZERO
var bob_phase := 0.0
var bob_weight := 0.0
var air_lift := 0.0
var carry_amount := 0.0
var view_time := 0.0
var equip_amount := 0.0
var equip_tween: Tween

const DEATH_FADE_OUT_TIME := 0.25
const DEATH_HOLD_TIME := 0.35
const DEATH_FADE_IN_TIME := 0.5
var death_fade: ColorRect
var dying := false
var controls_enabled := true

# music goes full blast while you're flying, fades out when you land
const AIR_MUSIC_GAIN := 1.4 # ~+3 dB. was +12 and it buried the announcer
const AIR_MUSIC_FADE_IN_SPEED := 6.0 # per second
const AIR_MUSIC_FADE_OUT_SPEED := 1.5
var air_music: AudioStreamPlayer
var air_music_volume := 0.0
var kerd_launched := false

const WIND_START_SPEED := 26.0
const WIND_FULL_SPEED := 75.0
var wind: AudioStreamPlayer

# Source grab
@export_group("Grabbing")
@export var grab_range := 3.5
@export var max_grab_mass := 50.0
@export var hold_follow_speed := 15.0
@export var throw_speed := 20.0
@export var max_drop_speed := 12.0
@export var max_hold_radius := 0.75
@export var catch_range := 6.0
@export var catch_angle := 40.0
const CATCH_BUFFER_TIME := 0.3
const HOLD_MARGIN := 0.001
var catch_buffer := 0.0
var held_body: RigidBody3D

var held_local: Transform3D
var held_velocity := Vector3.ZERO
var held_saved_layer := 0
var held_saved_mask := 0
var held_saved_freeze := false
var held_saved_freeze_mode := RigidBody3D.FREEZE_MODE_STATIC
var hold_spring_shape: SphereShape3D
var hold_spring_default_radius := 0.0
var _web := OS.has_feature("web")
var _hud_update_elapsed := 0.0

func _ready() -> void:
	add_to_group("player")
	health = max_health
	gravity = ProjectSettings.get_setting("physics/3d/default_gravity") * gravity_scale
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	set_has_kerdl(has_kerdl)
	if shot_trail_mesh and RenderingServer.get_current_rendering_method() != "gl_compatibility":
		shooting_everywhere.draw_pass_1 = shot_trail_mesh
		shooting_everywhere.trail_enabled = true

	hold_spring.add_excluded_object(get_rid())
	hold_spring_shape = hold_spring.shape.duplicate()
	hold_spring.shape = hold_spring_shape
	hold_spring_default_radius = hold_spring_shape.radius
	_slide_shape = _standing_shape.duplicate()
	_slide_shape.height = maxf(_standing_shape.radius * 2.0, _standing_shape.height * 0.55)
	_standing_query.shape = _standing_shape
	_standing_query.exclude = [get_rid()]
	if _web:
		_slide_sparks.amount = 16
		_slide_burst.amount = 8

	var fade_layer := CanvasLayer.new()
	fade_layer.layer = 100
	death_fade = ColorRect.new()
	death_fade.color = Color.BLACK
	death_fade.modulate.a = 0.0
	death_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	death_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade_layer.add_child(death_fade)
	add_child(fade_layer)

	air_music = AudioStreamPlayer.new()
	air_music.stream = AIR_MUSIC
	air_music.bus = &"Music"
	air_music.volume_linear = 0.0
	# keep it going silently so the song carries on between flights
	air_music.finished.connect(air_music.play)
	add_child(air_music)
	air_music.play()

	wind = Audio.play_loop(&"wind", null, -80.0)
	camera_3d.fov = Settings.field_of_view

func _exit_tree() -> void:
	if is_instance_valid(wind):
		wind.queue_free()

func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("DispenseKERD") or not controls_enabled or dying:
		return
	# shooting while holding something throws it
	if is_instance_valid(held_body):
		_drop(true)
		_kick(0.6)
		return
	if not has_kerdl or shoot_cooldown > 0.0:
		return
	shoot_cooldown = SHOOT_COOLDOWN
	_shoot()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sensitivity := mouse_sensitivity * Settings.mouse_sensitivity
		view_model.rotate_y(event.relative.x * sensitivity)
		rotate_y(-event.relative.x * sensitivity)
		pivot.rotate_x(-event.relative.y * sensitivity)
		pivot.rotation.x = clamp(pivot.rotation.x, deg_to_rad(-89), deg_to_rad(89))
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _process(delta: float) -> void:
	var speed_bonus := maxf(velocity.length() - air_speed, 0.0) * FOV_SPEED_SCALE
	if _sliding:
		speed_bonus += SLIDE_FOV_BONUS
	speed_bonus = minf(speed_bonus, FOV_MAX_BONUS)
	camera_3d.fov = lerpf(camera_3d.fov, Settings.field_of_view + speed_bonus, 1.0 - exp(-FOV_SMOOTHING * delta))

	view_model.global_rotation.x = lerp_angle(view_model.global_rotation.x, camera_3d.global_rotation.x, delta * gun_weight)
	view_model.global_rotation.y = lerp_angle(view_model.global_rotation.y, camera_3d.global_rotation.y, delta * gun_weight)

	_wobble_camera(delta)
	_bob_gun(delta)
	_whoosh()
	if _web:
		_hud_update_elapsed += delta
		if _hud_update_elapsed < 1.0 / 30.0:
			return
		_hud_update_elapsed = 0.0
	_poke_hud()

func _physics_process(delta: float) -> void:
	launch_grace = maxf(launch_grace - delta, 0.0)
	shoot_cooldown = maxf(shoot_cooldown - delta, 0.0)
	var grounded := is_on_floor() and launch_grace <= 0.0
	coyote_timer = COYOTE_TIME if grounded else maxf(coyote_timer - delta, 0.0)
	jump_buffer = maxf(jump_buffer - delta, 0.0)
	if controls_enabled and not dying and Input.is_action_just_pressed("jump"):
		jump_buffer = JUMP_BUFFER_TIME

	# Gravity
	if not grounded:
		velocity.y -= gravity * delta

	# Jump
	if jump_buffer > 0.0 and coyote_timer > 0.0 and launch_grace <= 0.0:
		velocity.y = jump_velocity
		jump_buffer = 0.0
		coyote_timer = 0.0
		grounded = false
		Audio.play(&"jump")

	# relative to where we're looking
	var input_dir := Vector2.ZERO
	if controls_enabled and not dying:
		input_dir = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := (transform.basis * Vector3(input_dir.x, 0, input_dir.y)).normalized()

	if grounded:
		if not _slide_on_floor(direction, delta):
			_try_stand()
			var walk_speed := speed if _body_shape.shape == _standing_shape else speed * 0.45
			if direction:
				velocity.x = direction.x * walk_speed
				velocity.z = direction.z * walk_speed
			else:
				velocity.x = move_toward(velocity.x, 0, walk_speed)
				velocity.z = move_toward(velocity.z, 0, walk_speed)
	else:
		_stop_slide()
		_slide_ready = true
		_try_stand()
		_air_strafe(direction, delta)
		_funnel_toward_kerds(delta)

	if velocity.y < 0.0:
		fall_speed = maxf(fall_speed, -velocity.y)

	var pre_move_velocity := velocity
	move_and_slide()
	var bounced := _bounce_off_kerds(pre_move_velocity)
	if _sliding:
		if bounced:
			Levels.unlock_achievement(&"airmail")
		if bounced or not is_on_floor():
			_stop_slide()

	_check_landing(bounced)
	_stomp(delta)
	_update_air_music(delta)

	if controls_enabled and not dying and Input.is_action_just_pressed("grab"):
		if is_instance_valid(held_body):
			_drop()
		else:
			_use_thing()
	catch_buffer = maxf(catch_buffer - delta, 0.0)
	if catch_buffer > 0.0 and not is_instance_valid(held_body):
		var catchable := _catchable_bomb()
		if catchable:
			catch_buffer = 0.0
			_grab(catchable)
	_update_held(delta)
	_heal_up(delta)

func _slide_on_floor(direction: Vector3, delta: float) -> bool:
	if not controls_enabled or dying or not Input.is_action_pressed("slide"):
		_slide_ready = true
		_stop_slide()
		return false
	if not _sliding and not _slide_ready:
		return false

	var horizontal := Vector3(velocity.x, 0, velocity.z)
	var slide_speed := horizontal.length()
	var heading := horizontal.normalized()
	var starting := not _sliding
	if starting:
		if slide_speed < SLIDE_MIN_SPEED and direction == Vector3.ZERO:
			return false
		if slide_speed < SLIDE_MIN_SPEED:
			heading = direction
		slide_speed = maxf(slide_speed, speed * SLIDE_BOOST)
		_start_slide()
	elif slide_speed < SLIDE_MIN_SPEED:
		_stop_slide()
		return false

	if direction != Vector3.ZERO:
		heading = heading.slerp(direction, minf(SLIDE_STEER * delta, 1.0)).normalized()
	slide_speed = maxf(speed * SLIDE_CRUISE, slide_speed - SLIDE_DRAG * delta)
	velocity.x = heading.x * slide_speed
	velocity.z = heading.z * slide_speed
	var floor_normal := get_floor_normal()
	_slide_sparks.global_basis = Basis.looking_at(heading.slide(floor_normal), floor_normal)
	if starting:
		_slide_burst.global_basis = _slide_sparks.global_basis
		_slide_burst.restart()
	if is_instance_valid(_scrape):
		var pitch := clampf(0.5 + slide_speed / maxf(speed, 0.01) * 0.36, 0.9, 1.2)
		if not is_equal_approx(_scrape.pitch_scale, pitch):
			_scrape.pitch_scale = pitch
	return true

func _start_slide() -> void:
	_sliding = true
	_slide_ready = false
	_body_shape.shape = _slide_shape
	_body_shape.position.y = _standing_transform.origin.y - (_standing_shape.height - _slide_shape.height) * 0.5
	_slide_sparks.emitting = true
	_scrape = Audio.play_loop(&"slide_scrape", self) as AudioStreamPlayer3D
	Audio.play(&"slide_start")
	Levels.unlock_achievement(&"floor_test")

func _stop_slide() -> void:
	if not _sliding:
		return
	_sliding = false
	_slide_sparks.emitting = false
	if is_instance_valid(_scrape):
		var scrape := _scrape
		_scrape = null
		var fade := scrape.create_tween()
		fade.tween_property(scrape, "volume_db", -42.0, 0.12)
		fade.tween_callback(scrape.queue_free)

func _try_stand() -> void:
	if _body_shape.shape == _standing_shape:
		return
	_standing_query.collision_mask = collision_mask
	_standing_query.transform = (global_transform * _standing_transform).translated(Vector3.UP * 0.01)
	if get_world_3d().direct_space_state.intersect_shape(_standing_query, 1).is_empty():
		_body_shape.shape = _standing_shape
		_body_shape.transform = _standing_transform

func set_has_kerdl(value: bool) -> void:
	has_kerdl = value
	if is_node_ready():
		view_model.visible = value

func give_kerdl() -> void:
	if has_kerdl:
		return
	set_has_kerdl(true)
	Audio.play(&"kerdl_pickup")
	equip_amount = 1.0
	if equip_tween and equip_tween.is_valid():
		equip_tween.kill()
	equip_tween = create_tween()
	equip_tween.tween_property(self, "equip_amount", 0.0, 0.85).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUINT)
	equip_tween.tween_callback(_kerdl_anim.bind(ANIM_OPEN))
	equip_tween.tween_interval(0.55)
	equip_tween.tween_callback(_kerdl_anim.bind(ANIM_CLOSE))
	kerdl_obtained.emit()

func _shoot() -> void:
	Audio.play(&"kerdl_shoot")
	_kick(1.0)
	_kerdl_anim(ANIM_FIRE)
	if shooting_everywhere.trail_enabled:
		shooting_everywhere.restart()
	if kerdl_fx:
		kerdl_fx.pew()
	var flying_kerd: FlyingKerd = FLYING_KERD.instantiate()
	# game clears this on level swap
	flying_kerd.add_to_group("player_kerds")
	get_tree().current_scene.add_child(flying_kerd)
	var aim := -camera_3d.global_basis.z
	var target := _aim_point()
	var muzzle := shooting_everywhere.global_position
	var start := camera_3d.global_position + aim * 0.4
	flying_kerd.launch(start, muzzle, (target - start).normalized(), velocity.dot(aim), [get_rid()])
	kerd_shot.emit()

func _aim_point() -> Vector3:
	var hit := _aim_ray(AIM_RANGE)
	if hit.is_empty():
		return camera_3d.global_position - camera_3d.global_basis.z * AIM_RANGE
	return hit.position

func _aim_ray(distance: float, mask := FlyingKerd.HIT_MASK) -> Dictionary:
	var from := camera_3d.global_position
	var query := PhysicsRayQueryParameters3D.create(from, from - camera_3d.global_basis.z * distance, mask)
	query.exclude = [get_rid()]
	query.collide_with_areas = true
	return get_world_3d().direct_space_state.intersect_ray(query)

func shake(amount: float) -> void:
	shake_trauma = clampf(shake_trauma + amount, 0.0, 1.0)

func _wobble_camera(delta: float) -> void:
	land_dip_velocity += (-land_dip * 180.0 - land_dip_velocity * 18.0) * delta
	land_dip += land_dip_velocity * delta
	var target_drop := (_standing_shape.height - _slide_shape.height) * 0.5 if _body_shape.shape == _slide_shape else 0.0
	_stance_drop = move_toward(_stance_drop, target_drop, delta * 5.0)
	pivot.position.y = PIVOT_HEIGHT + land_dip - _stance_drop
	var view_y := PIVOT_HEIGHT - _stance_drop
	if view_model.position.y != view_y:
		view_model.position.y = view_y

	shake_time += delta
	shake_trauma = maxf(shake_trauma - delta * 1.4, 0.0)
	var amount := shake_trauma * shake_trauma
	_slide_lean = move_toward(_slide_lean, -SLIDE_LEAN if _sliding else 0.0, delta * 0.3)
	camera_3d.h_offset = amount * 0.12 * sin(shake_time * 51.0)
	camera_3d.v_offset = amount * 0.12 * sin(shake_time * 43.0 + 1.3)
	camera_3d.rotation.z = _slide_lean + amount * 0.05 * sin(shake_time * 37.0 + 2.1)

func _check_landing(bounced: bool) -> void:
	var on_floor := is_on_floor()
	if on_floor and not was_on_floor and not bounced:
		var impact := fall_speed
		if impact > 26.0:
			Audio.play(&"land_hard")
			shake(clampf(impact / 120.0, 0.15, 0.5))
		elif impact > 6.0:
			Audio.play(&"land_soft", linear_to_db(clampf(impact / 20.0, 0.3, 1.0)))
		land_dip_velocity -= clampf(impact * 0.08, 0.0, 3.2)
		footstep_travel = 0.0
	if on_floor or bounced:
		fall_speed = 0.0
	was_on_floor = on_floor

func _stomp(delta: float) -> void:
	if not is_on_floor() or _sliding:
		return
	var ground_speed := Vector2(velocity.x, velocity.z).length()
	if ground_speed < WALK_BOB_SPEED_THRESHOLD:
		footstep_travel = FOOTSTEP_DISTANCE * 0.6
		return
	footstep_travel += ground_speed * delta
	if footstep_travel >= FOOTSTEP_DISTANCE:
		footstep_travel = 0.0
		Audio.play(&"footstep")

func _whoosh() -> void:
	if not is_instance_valid(wind):
		return
	var t := clampf((velocity.length() - WIND_START_SPEED) / (WIND_FULL_SPEED - WIND_START_SPEED), 0.0, 1.0)
	var target := t * t
	wind.volume_linear = lerpf(wind.volume_linear, target, 0.15)

func _poke_hud() -> void:
	if not hud:
		return
	hud.has_kerdl = has_kerdl
	var placeable := false
	if has_kerdl and controls_enabled:
		var hit := _aim_ray(AIM_RANGE)
		placeable = not hit.is_empty() and FlyingKerd.sticks_to(hit.collider)
	hud.placeable = placeable

	var prompt := ""
	if controls_enabled and not dying:
		if is_instance_valid(held_body):
			prompt = "Drop" if not has_kerdl else "Drop      [Click] Throw"
		else:
			var target := _what_am_i_looking_at()
			if target is RigidBody3D:
				prompt = "Catch" if target.has_method("is_lobbed") and target.is_lobbed() else "Pick up"
			elif target:
				prompt = target.get("interact_prompt") if target.get("interact_prompt") else "Use"
			elif _catchable_bomb():
				prompt = "Catch"
	hud.set_prompt(prompt)
	hud.health = health / max_health
	var fuse := -1.0
	if is_instance_valid(held_body) and held_body.has_method("fuse_left"):
		fuse = held_body.fuse_left()
	hud.fuse = fuse

func die(respawn: Transform3D) -> void:
	if dying:
		return
	dying = true
	died.emit()
	Audio.play(&"death")
	shake(0.35)
	if is_instance_valid(held_body):
		_drop()
	var fade := create_tween()
	fade.tween_property(death_fade, "modulate:a", 1.0, DEATH_FADE_OUT_TIME)
	fade.tween_callback(func() -> void:
		teleport(respawn)
		health = max_health
		_since_hurt = 99.0
		health_changed.emit(health, max_health))
	fade.tween_interval(DEATH_HOLD_TIME)
	fade.tween_callback(func() -> void:
		dying = false
		Audio.play(&"respawn"))
	fade.tween_property(death_fade, "modulate:a", 0.0, DEATH_FADE_IN_TIME)

func teleport(to: Transform3D) -> void:
	_stop_slide()
	_slide_ready = true
	_body_shape.shape = _standing_shape
	_body_shape.transform = _standing_transform
	_stance_drop = 0.0
	_slide_lean = 0.0
	var forward := -to.basis.z
	forward.y = 0.0
	global_position = to.origin
	if forward.length_squared() > 0.001:
		global_basis = Basis.looking_at(forward.normalized(), Vector3.UP)
	pivot.rotation.x = 0.0
	view_model.global_rotation = camera_3d.global_rotation
	velocity = Vector3.ZERO
	fall_speed = 0.0
	kerd_launched = false
	reset_physics_interpolation()

func fade_to(alpha: float, duration: float, color := Color.BLACK) -> Tween:
	death_fade.color = color
	var fade := create_tween()
	fade.tween_property(death_fade, "modulate:a", alpha, duration)
	return fade

func _update_air_music(delta: float) -> void:
	# after the bounce, so a fresh launch doesn't get cancelled by this frame's floor
	if is_on_floor() and launch_grace <= 0.0:
		kerd_launched = false

	var target := 1.0 if kerd_launched else 0.0
	var fade_speed := AIR_MUSIC_FADE_IN_SPEED if target > air_music_volume else AIR_MUSIC_FADE_OUT_SPEED
	air_music_volume = move_toward(air_music_volume, target, fade_speed * delta)
	air_music.volume_linear = air_music_volume * AIR_MUSIC_GAIN

# Quake strafing
func _air_strafe(direction: Vector3, delta: float) -> void:
	if direction == Vector3.ZERO:
		return
	var current_speed := Vector3(velocity.x, 0.0, velocity.z).dot(direction)
	var add_speed := clampf(air_speed - current_speed, 0.0, air_accel * delta)
	velocity += direction * add_speed

func _bounce_off_kerds(incoming: Vector3) -> bool:
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var kerd := collision.get_collider()
		if kerd and kerd.has_method("bounce") and kerd.is_launch_contact(global_position):
			velocity = kerd.bounce(incoming)
			launch_grace = LAUNCH_GRACE_TIME
			kerd_launched = true
			coyote_timer = 0.0
			shake(0.12)
			land_dip_velocity -= 1.2
			return true
	return false

func _funnel_toward_kerds(delta: float) -> void:
	for kerd in get_tree().get_nodes_in_group("kerds"):
		var funneled: Vector3 = kerd.funnel(global_position, velocity, delta)
		if funneled != velocity:
			velocity = funneled
			return

func _kick(strength: float) -> void:
	recoil_pos_velocity += Vector3(0.0, 0.6, 5.0) * strength
	recoil_rot_velocity += Vector3(2.6, randf_range(-0.35, 0.35), randf_range(-0.7, 0.7)) * strength

func _kerdl_anim(animation: StringName) -> void:
	if kerdl_animation and kerdl_animation.has_animation(animation):
		kerdl_animation.stop()
		kerdl_animation.play(animation, ANIM_BLEND)

func _bob_gun(delta: float) -> void:
	view_time += delta
	recoil_pos_velocity += (-recoil_pos * RECOIL_STIFFNESS - recoil_pos_velocity * RECOIL_DAMPING) * delta
	recoil_pos += recoil_pos_velocity * delta
	recoil_rot_velocity += (-recoil_rot * RECOIL_STIFFNESS - recoil_rot_velocity * RECOIL_DAMPING) * delta
	recoil_rot += recoil_rot_velocity * delta

	var ground_speed := Vector2(velocity.x, velocity.z).length() if is_on_floor() else 0.0
	bob_weight = lerpf(bob_weight, clampf(ground_speed / speed, 0.0, 1.0), 1.0 - exp(-8.0 * delta))
	bob_phase += delta * ground_speed / FOOTSTEP_DISTANCE * PI
	var bob := Vector3(sin(bob_phase) * 0.016, -absf(cos(bob_phase)) * 0.02, 0.0) * bob_weight
	var bob_roll := sin(bob_phase) * 0.03 * bob_weight

	var idle := 1.0 - bob_weight
	var breathe := Vector3(0.0, sin(view_time * 1.4) * 0.005, 0.0) * idle
	var breathe_rot := Vector3(sin(view_time * 1.1) * 0.006, 0.0, sin(view_time * 0.7) * 0.004) * idle

	var lift_target := clampf(-velocity.y * 0.0015, -0.04, 0.04) if not is_on_floor() else 0.0
	air_lift = lerpf(air_lift, lift_target, 1.0 - exp(-6.0 * delta))

	carry_amount = lerpf(carry_amount, 1.0 if is_instance_valid(held_body) else 0.0, 1.0 - exp(-10.0 * delta))

	gun.position = recoil_pos + bob + breathe \
		+ Vector3(0.0, air_lift + land_dip * 0.6, 0.0) \
		+ Vector3(0.02, -0.07, 0.05) * carry_amount \
		+ Vector3(0.05, -0.55, 0.2) * equip_amount
	gun.rotation = recoil_rot + breathe_rot \
		+ Vector3(-air_lift * 0.6, 0.0, bob_roll) \
		+ Vector3(-0.1, 0.0, 0.05) * carry_amount \
		+ Vector3(-0.9, 0.25, 0.1) * equip_amount

func _what_am_i_looking_at() -> Node:
	var from := camera_3d.global_position
	var to := from - camera_3d.global_basis.z * grab_range
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 8)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var body: Node = hit.collider
	if body.has_method("interact"):
		return body
	if body is RigidBody3D and body.is_in_group("grabbable") and body.mass <= max_grab_mass:
		return body
	return null

func _use_thing() -> void:
	var target := _what_am_i_looking_at()
	if target == null:
		catch_buffer = CATCH_BUFFER_TIME
		return
	if target.has_method("interact"):
		target.interact(self)
	elif target is RigidBody3D:
		_grab(target)

func _grab(body: RigidBody3D) -> void:
	held_body = body
	held_saved_layer = body.collision_layer
	held_saved_mask = body.collision_mask
	held_saved_freeze = body.freeze
	held_saved_freeze_mode = body.freeze_mode
	# dont crap yourself
	body.collision_layer = 0
	body.collision_mask = held_saved_mask & hold_spring.collision_mask
	body.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	body.freeze = true
	held_local = global_transform.affine_inverse() * body.global_transform
	held_velocity = body.linear_velocity
	hold_spring_shape.radius = minf(_bounding_radius(body), max_hold_radius)
	Audio.play(&"grab")
	_kerdl_anim(ANIM_OPEN)
	if kerdl_fx and has_kerdl:
		kerdl_fx.beam_onto(body)
	if body.has_signal("held"):
		body.held.emit()

func let_go() -> void:
	if is_instance_valid(held_body):
		_drop()

func snag(body: RigidBody3D) -> bool:
	if dying or not controls_enabled or is_instance_valid(held_body):
		return false
	_grab(body)
	return true

func is_holding(body: Node) -> bool:
	return is_instance_valid(held_body) and held_body == body

func _drop(throw := false) -> void:
	var body := held_body
	held_body = null
	hold_spring_shape.radius = hold_spring_default_radius
	if not is_instance_valid(body):
		return
	_kerdl_anim(ANIM_CLOSE)
	if kerdl_fx:
		kerdl_fx.beam_onto(null)
	body.collision_layer = held_saved_layer
	body.collision_mask = held_saved_mask
	body.freeze_mode = held_saved_freeze_mode
	body.freeze = held_saved_freeze
	var release_velocity := velocity + (held_velocity - velocity).limit_length(max_drop_speed)
	if throw:
		release_velocity += -camera_3d.global_basis.z * throw_speed
	body.linear_velocity = release_velocity
	body.angular_velocity = Vector3.ZERO
	body.sleeping = false
	if throw:
		Audio.play(&"throw")
		if body.has_signal("thrown"):
			body.thrown.emit()
	else:
		Audio.play(&"drop")
		if body.has_signal("dropped"):
			body.dropped.emit()

func _update_held(delta: float) -> void:
	if held_body == null:
		return
	if not is_instance_valid(held_body) or not held_body.is_inside_tree():
		# got freed out from under us (level swap etc)
		held_body = null
		hold_spring_shape.radius = hold_spring_default_radius
		if kerdl_fx:
			kerdl_fx.beam_onto(null)
		return
	# keep whatever spin it had relative to us when grabbed
	var weight := 1.0 - exp(-hold_follow_speed * delta)
	held_local.origin = held_local.origin.lerp(to_local(hold_point.global_position), weight)
	var target := global_transform * held_local
	var from := held_body.global_position
	held_body.move_and_collide(target.origin - from)
	target.origin = held_body.global_position
	if not target.basis.is_equal_approx(held_body.global_basis):
		if not held_body.test_move(target, Vector3.ZERO, null, HOLD_MARGIN, true):
			held_body.global_basis = target.basis
	held_local.origin = to_local(target.origin)
	held_velocity = (target.origin - from) / delta

func _catchable_bomb() -> RigidBody3D:
	var from := camera_3d.global_position
	var aim := -camera_3d.global_basis.z
	var best: RigidBody3D = null
	var best_score := INF
	for node in get_tree().get_nodes_in_group("grabbable"):
		var body := node as RigidBody3D
		if body == null or not body.has_method("can_catch") or not body.can_catch():
			continue
		var offset := body.global_position - from
		var distance := offset.length()
		if distance > catch_range or distance < 0.01:
			continue
		var angle := rad_to_deg(aim.angle_to(offset))
		if angle > catch_angle:
			continue
		var score := distance + angle * 0.1
		if score < best_score:
			best_score = score
			best = body
	return best

func hurt(amount: float, from := Vector3.INF) -> void:
	if dying or invulnerable or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	_since_hurt = 0.0
	health_changed.emit(health, max_health)
	var strength := clampf(amount / max_health, 0.0, 1.0)
	shake(0.25 + strength * 0.6)
	land_dip_velocity -= 1.5 + strength * 3.0
	if hud:
		var direction := NAN
		if from != Vector3.INF:
			var local := camera_3d.global_transform.affine_inverse() * from
			direction = atan2(local.x, -local.z)
		hud.owie(strength, direction)
	if from != Vector3.INF:
		var push := global_position - from
		push.y = maxf(push.y, 0.0) + 0.5
		velocity += push.normalized() * 9.0 * strength
	if health <= 0.0:
		var level: BaseLevel = get_tree().get_first_node_in_group("levels") as BaseLevel
		if level:
			level.kill_player(self)
		else:
			die(global_transform)
	else:
		Audio.play(&"hurt", linear_to_db(0.5 + strength * 0.5))

func _heal_up(delta: float) -> void:
	_since_hurt += delta
	if health < max_health and _since_hurt > regen_delay and not dying:
		health = minf(health + regen_rate * delta, max_health)
		health_changed.emit(health, max_health)

# furthest any collision shape reaches from the origin, sizes the spring cast
func _bounding_radius(body: RigidBody3D) -> float:
	var radius := 0.0
	for child in body.get_children():
		if child is CollisionShape3D and child.shape:
			var shape: Shape3D = child.shape
			var size := Vector3.ZERO
			if shape is BoxShape3D:
				size = shape.size
			elif shape is SphereShape3D:
				size = Vector3.ONE * shape.radius * 2.0
			var bounds := shape.get_debug_mesh().get_aabb() if size == Vector3.ZERO else AABB(-size * 0.5, size)
			var shape_aabb: AABB = child.transform * bounds
			for i in 8:
				radius = maxf(radius, shape_aabb.get_endpoint(i).length())
	var body_scale := body.global_basis.get_scale()
	return radius * maxf(body_scale.x, maxf(body_scale.y, body_scale.z))
