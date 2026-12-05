class_name PityPillar
extends Node3D
# hidden until you've died enough times, then it comes up out of the goo. pity :)

@export var deaths_needed := 5
@export var line: StringName
@export var rise_from := 30.0
@export var rise_time := 3.0

var _up := false

func _ready() -> void:
	_switch(false)
	var level := BaseLevel.of(self)
	if level:
		level.player_respawned.connect(_maybe_rise)

func _maybe_rise() -> void:
	var level := BaseLevel.of(self)
	if _up or level == null or level.deaths < deaths_needed:
		return
	_up = true
	_switch(true)
	var home := position
	position = home + Vector3.DOWN * rise_from
	create_tween().set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).tween_property(self, "position", home, rise_time)
	Audio.play_at(&"pity_rise", global_position + Vector3.UP * rise_from)
	if line != &"":
		Announcer.say(line)

func _switch(on: bool) -> void:
	visible = on
	process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
