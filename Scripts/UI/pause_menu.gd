class_name PauseMenu
extends CanvasLayer

signal restart_requested
signal main_menu_requested

@onready var root: Control = $Root
@onready var chamber_label: Label = %ChamberLabel
@onready var main_page: Control = %MainPage
@onready var options_page: Control = %OptionsPage
@onready var resume_button: Button = %ResumeButton
@onready var settings_panel: SettingsPanel = %SettingsPanel
@onready var run_status: Label = %RunStatus

var allowed := true
var run: RunStats

func _restart_pressed() -> void:
	close()
	restart_requested.emit()

func _menu_pressed() -> void:
	close(false)
	main_menu_requested.emit()

func _quit_pressed() -> void:
	get_tree().quit()

func is_open() -> bool:
	return root.visible

func set_chamber_text(text: String) -> void:
	chamber_label.text = text

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("escape"):
		return
	get_viewport().set_input_as_handled()
	if not is_open():
		open()
	elif options_page.visible:
		Audio.play(&"ui_back")
		_show_main()
	else:
		close()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not is_open() and allowed and is_inside_tree():
		open()

func open() -> void:
	if not allowed or is_open():
		return
	get_tree().paused = true
	if run and (run.timing or not run.splits.is_empty()):
		var elapsed := run.total_msec + (run.elapsed_msec() if run.timing else 0)
		run_status.text = "Run  %s  ·  %d points" % [RunStats.format_time(elapsed), run.total_score]
		run_status.show()
	root.visible = true
	_show_main()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Audio.play(&"pause_open")

func close(capture_mouse := true) -> void:
	if not is_open():
		return
	root.visible = false
	get_tree().paused = false
	if capture_mouse:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Audio.play(&"pause_close")

func _show_main() -> void:
	options_page.visible = false
	main_page.visible = true
	resume_button.grab_focus()

func _show_options() -> void:
	main_page.visible = false
	options_page.visible = true
	settings_panel.focus_first()
