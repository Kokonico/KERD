@tool
class_name LevelBlock
extends StaticBody3D

enum Surface { KERDABLE, ANTI, METAL, DAMPENING, GLASS }

const MATERIALS := {
	Surface.KERDABLE: preload("res://Materials/new/Panels.tres"),
	Surface.ANTI: preload("res://Materials/new/Antipanels.tres"),
	Surface.METAL: preload("res://Materials/new/metal.tres"),
	Surface.DAMPENING: preload("res://Materials/surface_dampening.tres"),
	Surface.GLASS: preload("res://Materials/glass_panel.tres"),
}

const MOVING_MATERIALS := {
	Surface.KERDABLE: preload("res://Materials/surface_kerdable_moving.tres"),
	Surface.ANTI: preload("res://Materials/surface_anti_moving.tres"),
	Surface.METAL: preload("res://Materials/surface_metal_moving.tres"),
	Surface.DAMPENING: preload("res://Materials/surface_dampening_moving.tres"),
	Surface.GLASS: preload("res://Materials/glass_panel.tres"),
}

static var _unit_box: BoxMesh

@export var size := Vector3(4, 1, 4):
	set(value):
		size = value.max(Vector3.ONE * 0.01)
		_update_geometry()
@export var surface := Surface.ANTI:
	set(value):
		surface = value
		_update_geometry()
@export var world_space_textures := true:
	set(value):
		world_space_textures = value
		_update_geometry()

@onready var _mesh_instance: MeshInstance3D = $Mesh
@onready var _collision: CollisionShape3D = $CollisionShape3D

func _ready() -> void:
	_update_geometry()

func _update_geometry() -> void:
	if not is_node_ready():
		return
	var share_mesh := world_space_textures and (OS.has_feature("web") or (not Engine.is_editor_hint() and surface != Surface.GLASS))
	if share_mesh:
		if _unit_box == null:
			_unit_box = BoxMesh.new()
		_mesh_instance.mesh = _unit_box
		_mesh_instance.scale = size
	else:
		if _mesh_instance.mesh == _unit_box:
			_mesh_instance.mesh = BoxMesh.new()
			_mesh_instance.scale = Vector3.ONE
		(_mesh_instance.mesh as BoxMesh).size = size
	var materials := MATERIALS if world_space_textures else MOVING_MATERIALS
	_mesh_instance.material_override = materials[surface]
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if surface == Surface.GLASS else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	(_collision.shape as BoxShape3D).size = size
	if surface == Surface.KERDABLE:
		add_to_group("KERDable")
	elif is_in_group("KERDable"):
		remove_from_group("KERDable")
