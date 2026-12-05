class_name Wiring
extends RefCounted
# buttons/targets/triggers -> anything with an inputs array (doors, dispensers...)

const COLOR_OFF := Color(1.0, 0.42, 0.08)
const COLOR_ON := Color(0.2, 0.85, 1.0)

static func watch(inputs: Array[Node], require_all: bool, on_change: Callable) -> void:
	var update := func() -> void:
		on_change.call(is_it_on(inputs, require_all))
	for source in inputs:
		if source and source.has_signal("activated_changed"):
			source.activated_changed.connect(update.unbind(1))
	update.call()

static func is_it_on(inputs: Array[Node], require_all: bool) -> bool:
	var any_valid := false
	for source in inputs:
		if source == null or not "active" in source:
			continue
		any_valid = true
		if source.active and not require_all:
			return true
		if not source.active and require_all:
			return false
	return any_valid and require_all

static func lamp_mat() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = COLOR_OFF * 0.6
	material.emission_enabled = true
	material.emission = COLOR_OFF
	material.emission_energy_multiplier = 2.5
	return material

static func light_lamp(material: StandardMaterial3D, on: bool) -> void:
	var color := COLOR_ON if on else COLOR_OFF
	material.albedo_color = color * 0.6
	material.emission = color
