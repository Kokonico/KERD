extends Control

const SETTINGS_SCENE := "res://Scenes/settings.tscn"
const ACCESS_CODE := [KEY_K, KEY_E, KEY_R, KEY_D]

@onready var main_buttons: VBoxContainer = %MainButtons
@onready var new_game_button: Button = %NewGame
@onready var continue_game_button: Button = %ContinueGame
@onready var chapter_select_button: Button = %ChapterSelect
@onready var chapter_panel: Control = %ChapterPanel
@onready var chapter_list: VBoxContainer = %ChapterList
@onready var records: Label = %Records
@onready var achievement_button: Button = %Achievements
@onready var achievement_panel: Control = %AchievementPanel
@onready var achievement_list: VBoxContainer = %List
@onready var achievement_back: Button = %AchievementBack

var _access_progress := 0

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = false
	continue_game_button.disabled = not Levels.has_progress()
	if Levels.has_progress():
		continue_game_button.text = "Continue  ·  Chamber %02d" % (Levels.furthest_reached + 1)
	_update_records()
	Levels.achievement_unlocked.connect(_on_achievement_unlocked)

	for i in Levels.count():
		var button := Button.new()
		button.text = "%02d   %s" % [i + 1, Levels.title(i)]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.disabled = i > Levels.furthest_reached
		if button.disabled:
			button.text = "%02d   ???" % (i + 1)
		else:
			button.tooltip_text = "Target  " + RunStats.format_time(RunStats.PAR_SECONDS[i] * 1000, true)
			if Levels.best_splits[i] > 0:
				button.text += "  ·  " + RunStats.format_time(Levels.best_splits[i], true)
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
	if event.is_action_pressed("escape") and (chapter_panel.visible or achievement_panel.visible):
		get_viewport().set_input_as_handled()
		Audio.play(&"ui_back")
		if chapter_panel.visible:
			_hide_chapters()
		else:
			_hide_achievements()

func _unhandled_key_input(event: InputEvent) -> void:
	if not main_buttons.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == ACCESS_CODE[_access_progress]:
		_access_progress += 1
		if _access_progress == ACCESS_CODE.size():
			_access_progress = 0
			Levels.unlock_achievement(&"terminal")
	else:
		_access_progress = 1 if event.keycode == ACCESS_CODE[0] else 0

func _show_chapters() -> void:
	main_buttons.visible = false
	chapter_panel.visible = true
	chapter_list.get_child(mini(Levels.furthest_reached, chapter_list.get_child_count() - 1)).grab_focus()

func _hide_chapters() -> void:
	chapter_panel.visible = false
	main_buttons.visible = true
	chapter_select_button.grab_focus()

func _update_records() -> void:
	var best_time := RunStats.format_time(Levels.best_time_msec) if Levels.best_time_msec > 0 else "—"
	var best_score := str(Levels.best_score) if Levels.best_score > 0 else "—"
	records.text = "Best time  %s  ·  Best score  %s" % [best_time, best_score]
	achievement_button.text = "Achievements  ·  %d/%d" % [Levels.achievements.size(), Levels.ACHIEVEMENTS.size()]

func _on_achievement_unlocked(_id: StringName) -> void:
	_update_records()

func _show_achievements() -> void:
	for child in achievement_list.get_children():
		achievement_list.remove_child(child)
		child.queue_free()
	for id: StringName in Levels.ACHIEVEMENTS:
		var achievement: Dictionary = Levels.ACHIEVEMENTS[id]
		var unlocked := Levels.achievements.has(String(id))
		var hidden := bool(achievement.get("secret", false)) and not unlocked
		var label := Label.new()
		if hidden:
			label.text = "???\nAccess restricted."
		else:
			label.text = "%s  ·  %s\n%s" % [achievement.title, "Recorded" if unlocked else "Pending", achievement.description]
		label.modulate.a = 1.0 if unlocked else 0.65
		label.add_theme_font_size_override(&"font_size", 17)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		achievement_list.add_child(label)
	main_buttons.hide()
	achievement_panel.show()
	achievement_back.grab_focus()

func _hide_achievements() -> void:
	achievement_panel.hide()
	main_buttons.show()
	achievement_button.grab_focus()
