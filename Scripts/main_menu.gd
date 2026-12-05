extends Control

const SETTINGS_SCENE := "res://Scenes/settings.tscn"

@onready var main_buttons: VBoxContainer = %MainButtons
@onready var new_game_button: Button = %NewGame
@onready var continue_game_button: Button = %ContinueGame
@onready var chapter_select_button: Button = %ChapterSelect
@onready var chapter_panel: Control = %ChapterPanel
@onready var chapter_list: VBoxContainer = %ChapterList

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	continue_game_button.disabled = not Levels.has_progress()
	if Levels.has_progress():
		continue_game_button.text = "Continue  ·  Chamber %02d" % (Levels.furthest_reached + 1)

	for i in Levels.count():
		var button := Button.new()
		button.text = "%02d   %s" % [i + 1, Levels.title(i)]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = i > Levels.furthest_reached
		if button.disabled:
			button.text = "%02d   ???" % (i + 1)
		button.pressed.connect(Levels.start_game.bind(i))
		chapter_list.add_child(button)

	(continue_game_button if Levels.has_progress() else new_game_button).grab_focus()

func _new_game() -> void:
	Levels.start_game(0)

func _continue_game() -> void:
	Levels.start_game(Levels.furthest_reached)

func _open_settings() -> void:
	get_tree().change_scene_to_file(SETTINGS_SCENE)

func _quit() -> void:
	get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("escape") and chapter_panel.visible:
		get_viewport().set_input_as_handled()
		Audio.play(&"ui_back")
		_hide_chapters()

func _show_chapters() -> void:
	main_buttons.visible = false
	chapter_panel.visible = true
	chapter_list.get_child(mini(Levels.furthest_reached, chapter_list.get_child_count() - 1)).grab_focus()

func _hide_chapters() -> void:
	chapter_panel.visible = false
	main_buttons.visible = true
	chapter_select_button.grab_focus()
