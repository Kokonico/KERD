extends Control

const MAIN_MENU_SCENE := "res://Scenes/main_menu.tscn"

@onready var back_button: Button = %BackButton

func _ready() -> void:
	back_button.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("escape"):
		get_viewport().set_input_as_handled()
		Audio.play(&"ui_back")
		_on_back_pressed()

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)
