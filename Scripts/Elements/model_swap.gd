class_name ModelSwap
# swaps the placeholder meshes under Model for your own blender scene, see the readme

static func apply(holder: Node, scene: PackedScene, keep: Array[StringName] = []) -> Node:
	if holder == null or scene == null:
		return null
	for child in holder.get_children():
		if child.name in keep:
			continue
		holder.remove_child(child)
		child.queue_free()
	var instance := scene.instantiate()
	holder.add_child(instance)
	return instance

static func part(holder: Node, part_name: String) -> Node:
	if holder == null:
		return null
	return holder.find_child(part_name, true, false)

static func paint(node: Node, material: Material) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).material_override = material

static func sized(parent: Node, current: Node3D, scene: PackedScene, stretch: Vector3, offset := Vector3.ZERO) -> Node3D:
	if current and (scene == null or not current.has_meta(&"model_scene") or current.get_meta(&"model_scene") != scene):
		current.queue_free()
		current = null
	if scene == null:
		return null
	if current == null:
		current = scene.instantiate() as Node3D
		if current == null:
			return null
		current.set_meta(&"model_scene", scene)
		parent.add_child(current, false, Node.INTERNAL_MODE_FRONT)
	current.scale = stretch
	current.position = offset
	return current
