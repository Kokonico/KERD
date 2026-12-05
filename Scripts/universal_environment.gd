extends Node3D

@onready var environment_node: WorldEnvironment = $EnvironmentNode
@onready var sun: DirectionalLight3D = $DirectionalLight3D

func _ready() -> void:
	if OS.has_feature("web"):
		# The doors start closed. Apply outdoor lighting when a chamber needs it.
		sun.hide()
	Settings.changed.connect(_apply_settings)
	_apply_settings()

func _apply_settings() -> void:
	var environment := environment_node.environment
	environment.ssao_enabled = Settings.ssao
	environment.ssil_enabled = Settings.ssil
	environment.glow_enabled = Settings.glow

func apply_level(level: BaseLevel) -> void:
	var environment := environment_node.environment
	sun.visible = level.outdoor
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = level.ambient_color
	environment.ambient_light_energy = level.ambient_energy
	environment.background_energy_multiplier = 1.0 if level.outdoor else 0.6
