extends RefCounted

const MAX_PANELS_PER_LIGHT := 6
const BLOCK_CHUNK_SIZE := 16.0

static func optimize(level: Node3D) -> void:
	var unit_box := BoxMesh.new()
	unit_box.size = Vector3.ONE
	var fixtures := level.get_node_or_null("Lights") as Node3D
	if fixtures:
		_share_panel_lights(fixtures, unit_box)
	var geometry := level.get_node_or_null("Geometry") as Node3D
	if geometry:
		_batch_blocks(geometry, unit_box)

static func _share_panel_lights(fixtures: Node3D, unit_box: BoxMesh) -> void:
	var pending: Array[OmniLight3D] = []
	for child in fixtures.get_children():
		if child is not LightPanel:
			continue
		var light := child.get_node("Light") as OmniLight3D
		if not light.is_visible_in_tree() or light.light_energy <= 0.0:
			continue
		# Animated fixtures keep their own light and independently flickering panel.
		if child.flicker:
			_limit_light_distance(light)
		else:
			pending.append(light)

	while not pending.is_empty():
		var first: OmniLight3D = pending.pop_front()
		var group: Array[OmniLight3D] = [first]
		var center := first.global_position
		while group.size() < MAX_PANELS_PER_LIGHT:
			var nearest := -1
			var nearest_distance := INF
			for i in pending.size():
				var candidate := pending[i]
				var distance := center.distance_squared_to(candidate.global_position)
				if distance < nearest_distance and _can_share(first, candidate):
					nearest = i
					nearest_distance = distance
			if nearest == -1:
				break
			var next := pending[nearest]
			pending.remove_at(nearest)
			group.append(next)
			center += (next.global_position - center) / float(group.size())
		_merge_lights(group, center)
		if group.size() > 1:
			for mesh_name in [^"Frame", ^"Panel"]:
				var meshes: Array[MeshInstance3D] = []
				for light in group:
					var mesh := light.get_parent().get_node(mesh_name) as MeshInstance3D
					if mesh.is_visible_in_tree() and mesh.mesh is BoxMesh:
						meshes.append(mesh)
				_batch_box_meshes(fixtures, meshes, fixtures.to_local(center), unit_box)

static func _can_share(first: OmniLight3D, second: OmniLight3D) -> bool:
	if not first.light_color.is_equal_approx(second.light_color):
		return false
	if not is_equal_approx(first.omni_range, second.omni_range) or not is_equal_approx(first.light_energy, second.light_energy):
		return false
	var normal := first.global_basis.y.normalized()
	var separation := second.global_position - first.global_position
	# Parallel fixtures on the same ceiling or wall have similar coverage.
	return normal.dot(second.global_basis.y.normalized()) > 0.96 \
		and absf(separation.dot(normal)) <= 2.0 \
		and separation.length_squared() <= pow(first.omni_range * 0.85, 2)

static func _merge_lights(group: Array[OmniLight3D], center: Vector3) -> void:
	var representative := group[0]
	var spread := 0.0
	for light in group:
		if light.shadow_enabled:
			representative = light
		spread = maxf(spread, center.distance_to(light.global_position))
	for light in group:
		if light != representative:
			light.hide()
	if group.size() > 1:
		representative.global_position = center
		# Concentrating the total energy at a point would overexpose the center.
		representative.light_energy *= pow(float(group.size()), 0.66)
		representative.light_specular *= 0.65
		representative.omni_range += spread * 0.35
	_limit_light_distance(representative)

static func _limit_light_distance(light: OmniLight3D) -> void:
	light.distance_fade_enabled = true
	light.distance_fade_begin = maxf(26.0, light.omni_range * 1.15)
	light.distance_fade_shadow = maxf(18.0, light.omni_range * 0.75)
	light.distance_fade_length = 12.0

static func _batch_blocks(geometry: Node3D, unit_box: BoxMesh) -> void:
	var chunks := {}
	for child in geometry.get_children():
		if child is not LevelBlock or not child.world_space_textures or child.surface == LevelBlock.Surface.GLASS:
			continue
		# Keep walls with large bounds individually culled and lit.
		var mesh := child.get_node("Mesh") as MeshInstance3D
		if mesh.mesh is not BoxMesh or not mesh.is_visible_in_tree():
			continue
		var transform: Transform3D = child.transform * mesh.transform
		var bounds := transform * mesh.get_aabb()
		if bounds.size[bounds.size.max_axis_index()] > BLOCK_CHUNK_SIZE:
			continue
		var cell := Vector3i((bounds.get_center() / BLOCK_CHUNK_SIZE).floor())
		var key := Vector4i(cell.x, cell.y, cell.z, child.surface)
		if not chunks.has(key):
			var meshes: Array[MeshInstance3D] = []
			chunks[key] = meshes
		chunks[key].append(mesh)

	for key: Vector4i in chunks:
		var origin := Vector3(key.x, key.y, key.z) * BLOCK_CHUNK_SIZE
		_batch_box_meshes(geometry, chunks[key], origin, unit_box)

static func _batch_box_meshes(parent: Node3D, meshes: Array[MeshInstance3D], origin: Vector3, unit_box: BoxMesh) -> void:
	if meshes.size() < 2:
		return
	var instances := MultiMesh.new()
	instances.transform_format = MultiMesh.TRANSFORM_3D
	instances.mesh = unit_box
	instances.instance_count = meshes.size()
	var to_local := parent.global_transform.affine_inverse()
	for i in meshes.size():
		var mesh := meshes[i]
		var transform := (to_local * mesh.global_transform).translated(-origin)
		instances.set_instance_transform(i, transform.scaled_local((mesh.mesh as BoxMesh).size))
		mesh.hide()
	var batch := MultiMeshInstance3D.new()
	batch.multimesh = instances
	batch.material_override = meshes[0].get_active_material(0)
	batch.cast_shadow = meshes[0].cast_shadow
	batch.position = origin
	parent.add_child(batch)
