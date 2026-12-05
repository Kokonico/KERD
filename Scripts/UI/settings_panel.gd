class_name SettingsPanel
extends TabContainer

const FPS_OPTIONS: Array = [0, 30, 60, 120, 144, 240]
const FPS_LABELS: Array = ["Unlimited", "30", "60", "120", "144", "240"]
const MSAA_OPTIONS: Array = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]
const MSAA_LABELS: Array = ["Off", "2x", "4x", "8x"]

@onready var graphics_grid: GridContainer = $Graphics/Grid
@onready var audio_grid: GridContainer = $Audio/Grid
@onready var controls_grid: GridContainer = $Controls/Grid

var _fullscreen_check: CheckButton

func _ready() -> void:
	_fullscreen_check = _add_check(graphics_grid, "Fullscreen", "fullscreen")
	_add_check(graphics_grid, "VSync", "vsync")
	_add_option(graphics_grid, "Max FPS", "max_fps", FPS_OPTIONS, FPS_LABELS)
	_add_slider(graphics_grid, "Render Scale", "render_scale", 0.25, 2.0, 0.05, _percent)
	_add_option(graphics_grid, "MSAA", "msaa", MSAA_OPTIONS, MSAA_LABELS)
	_add_check(graphics_grid, "FXAA", "fxaa")
	if OS.has_feature("web"):
		_add_check(graphics_grid, "Local Shadows", "web_shadows")
	else:
		_add_check(graphics_grid, "Ambient Occlusion", "ssao")
		_add_check(graphics_grid, "Indirect Lighting", "ssil")
	_add_check(graphics_grid, "Glow", "glow")

	_add_slider(audio_grid, "Master Volume", "master_volume", 0.0, 1.0, 0.01, _percent)
	_add_slider(audio_grid, "Music", "music_volume", 0.0, 1.0, 0.01, _percent)
	_add_slider(audio_grid, "Sound Effects", "sfx_volume", 0.0, 1.0, 0.01, _percent)
	_add_slider(audio_grid, "Announcer", "voice_volume", 0.0, 1.0, 0.01, _percent)

	_add_slider(controls_grid, "Mouse Sensitivity", "mouse_sensitivity", 0.1, 3.0, 0.05, func(v: float) -> String: return "%.2fx" % v)
	_add_slider(controls_grid, "Field of View", "field_of_view", 70.0, 110.0, 1.0, func(v: float) -> String: return "%d°" % roundi(v))
	_add_check(controls_grid, "Subtitles", "subtitles")
	_add_check(controls_grid, "Chamber Timer", "show_run_timer")
	_add_label(controls_grid, "Slide")
	_add_label(controls_grid, "Hold Ctrl or C")

	Settings.changed.connect(_on_settings_changed)

func focus_first() -> void:
	var grid := get_current_tab_control().get_node("Grid") as GridContainer
	for child in grid.get_children():
		if child is Control and child.focus_mode != Control.FOCUS_NONE:
			child.grab_focus()
			return
		for sub in child.get_children():
			if sub is Control and sub.focus_mode != Control.FOCUS_NONE:
				sub.grab_focus()
				return

func _on_settings_changed() -> void:
	_fullscreen_check.set_pressed_no_signal(Settings.fullscreen)

func _add_label(grid: GridContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(label)

func _add_check(grid: GridContainer, text: String, key: String) -> CheckButton:
	_add_label(grid, text)
	var check := CheckButton.new()
	check.button_pressed = Settings.get(key)
	check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	check.toggled.connect(func(on: bool) -> void: Settings.set_value(key, on))
	grid.add_child(check)
	return check

func _add_option(grid: GridContainer, text: String, key: String, values: Array, labels: Array) -> OptionButton:
	_add_label(grid, text)
	var option := OptionButton.new()
	for label: String in labels:
		option.add_item(label)
	option.selected = maxi(values.find(Settings.get(key)), 0)
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.item_selected.connect(func(i: int) -> void: Settings.set_value(key, values[i]))
	grid.add_child(option)
	return option

func _add_slider(grid: GridContainer, text: String, key: String, min_value: float, max_value: float, step: float, format: Callable) -> HSlider:
	_add_label(grid, text)
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.x = 260
	var slider := HSlider.new()
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = Settings.get(key)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var value_label := Label.new()
	value_label.custom_minimum_size.x = 64
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.text = format.call(slider.value)
	slider.value_changed.connect(func(v: float) -> void:
		value_label.text = format.call(v)
		Settings.set_value(key, v))
	row.add_child(slider)
	row.add_child(value_label)
	grid.add_child(row)
	return slider

func _percent(v: float) -> String:
	return "%d%%" % roundi(v * 100.0)
