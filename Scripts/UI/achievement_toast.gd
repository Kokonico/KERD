extends CanvasLayer

@onready var panel: PanelContainer = $Toast
@onready var title: Label = %Title
@onready var description: Label = %Description

var _pending: Array[StringName] = []

func _ready() -> void:
	Levels.achievement_unlocked.connect(_on_achievement_unlocked)

func _on_achievement_unlocked(id: StringName) -> void:
	_pending.append(id)
	if not panel.visible:
		_show_next()

func _show_next() -> void:
	if _pending.is_empty():
		return
	var achievement: Dictionary = Levels.ACHIEVEMENTS[_pending.pop_front()]
	title.text = achievement.title
	description.text = achievement.description
	panel.modulate.a = 0.0
	panel.show()
	Audio.play(&"achievement")

	var animation := create_tween()
	animation.tween_property(panel, "modulate:a", 1.0, 0.14)
	animation.tween_interval(3.0)
	animation.tween_property(panel, "modulate:a", 0.0, 0.24)
	animation.tween_callback(panel.hide)
	animation.tween_callback(_show_next)
