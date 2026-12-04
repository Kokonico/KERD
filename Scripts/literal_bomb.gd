extends RigidBody3D
@onready var you_gonna_die: OmniLight3D = $you_gonna_die
@onready var bobm: MeshInstance3D = $bobm
@onready var bobm_shader: ShaderMaterial = bobm.mesh.material
@onready var deletethislater: Node3D = $deletethislater
@onready var collision_shape_3d: CollisionShape3D = $CollisionShape3D

var primed := false

var gonna_explode := false

signal held
signal thrown

func _ready() -> void:
	held.connect(func ():
		primed = true
	)
	thrown.connect(func ():
		gonna_explode = true
	)

func _explode():
	you_gonna_die.hide()
	deletethislater.hide()
	freeze = true
	collision_shape_3d.disabled = true
	var tween := create_tween()
	tween.tween_property(bobm_shader, 'shader_parameter/progress', 1.0, 2.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_EXPO)
	tween.finished.connect(queue_free)
	tween.play()


func _on_body_entered(_body: Node) -> void:
	if !primed:
		return
	print(linear_velocity.length())
	if linear_velocity.length() > 10.0 or gonna_explode:
		_explode()
