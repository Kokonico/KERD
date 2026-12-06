extends Node

signal changed

const SAVE_PATH := "user://settings.cfg"
const DEFAULT_RENDER_SCALE := 1.0
const LEGACY_WEB_RENDER_DEFAULTS := {0: 0.85, 1: 0.25}
const WEB_SETTINGS_VERSION := 2

const VOLUME_BUSES := {
	"master_volume": [&"Master"],
	"music_volume": [&"Music"],
	"sfx_volume": [&"Sound Effects", &"UI"],
	"voice_volume": [&"Dialog"],
}

var fullscreen := false
var vsync := true
# 0 means unlimited
var max_fps := 0
var render_scale := DEFAULT_RENDER_SCALE
var msaa := Viewport.MSAA_DISABLED
var fxaa := false
var ssao := true
var ssil := true
var glow := true
var web_shadows := false

var master_volume := 0.8
var music_volume := 0.7
var sfx_volume := 0.8
var voice_volume := 1.0

var mouse_sensitivity := 1.0
var field_of_view := 90.0
var subtitles := true
var show_run_timer := true

const SAVED_KEYS: Array[String] = [
	"fullscreen", "vsync", "max_fps", "render_scale", "msaa", "fxaa", "ssao", "ssil", "glow",
	"master_volume", "music_volume", "sfx_volume", "voice_volume",
	"mouse_sensitivity", "field_of_view", "subtitles", "show_run_timer",
]

var _window_was_fullscreen := false
var _save_queued := false
var _render_scale_timer: Timer

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	vsync = DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	_render_scale_timer = Timer.new()
	_render_scale_timer.one_shot = true
	_render_scale_timer.wait_time = 0.12
	_render_scale_timer.timeout.connect(func() -> void:
		apply()
		save())
	add_child(_render_scale_timer)
	_load()
	_window_was_fullscreen = _is_window_fullscreen()
	apply()

func _process(_delta: float) -> void:
	var is_fullscreen := _is_window_fullscreen()
	if is_fullscreen == _window_was_fullscreen:
		return
	_window_was_fullscreen = is_fullscreen
	if is_fullscreen != fullscreen:
		fullscreen = is_fullscreen
		changed.emit()
		save()

func apply() -> void:
	var target_mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if fullscreen != _is_window_fullscreen():
		DisplayServer.window_set_mode(target_mode)
		_window_was_fullscreen = fullscreen
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = max_fps

	var viewport := get_viewport()
	viewport.scaling_3d_scale = render_scale
	viewport.msaa_3d = msaa
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if fxaa else Viewport.SCREEN_SPACE_AA_DISABLED
	if OS.has_feature("web"):
		viewport.positional_shadow_atlas_size = 1024 if web_shadows else 0

	apply_volumes()
	changed.emit()

func apply_volumes() -> void:
	for key: String in VOLUME_BUSES:
		var linear: float = get(key)
		for bus_name: StringName in VOLUME_BUSES[key]:
			var bus := AudioServer.get_bus_index(bus_name)
			if bus == -1:
				continue
			AudioServer.set_bus_volume_linear(bus, linear)
			AudioServer.set_bus_mute(bus, linear <= 0.001)

func set_value(key: String, value: Variant) -> void:
	set(key, value)
	if _render_scale_timer and key == "render_scale":
		# Wait for the slider to settle before reallocating Web render targets.
		_render_scale_timer.start()
		return
	if key in VOLUME_BUSES:
		apply_volumes()
		changed.emit()
	else:
		apply()
	save()

func save() -> void:
	if _save_queued:
		return
	_save_queued = true
	_write.call_deferred()

func _write() -> void:
	_save_queued = false
	var config := ConfigFile.new()
	for key in SAVED_KEYS:
		config.set_value("settings", key, get(key))
	if OS.has_feature("web"):
		config.set_value("settings", "web_shadows", web_shadows)
		config.set_value("settings", "web_settings_version", WEB_SETTINGS_VERSION)
	config.save(SAVE_PATH)

func _load() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) != OK:
		fullscreen = _is_window_fullscreen()
		return
	for key in SAVED_KEYS:
		var current: Variant = get(key)
		var value: Variant = config.get_value("settings", key, current)
		if typeof(value) == typeof(current):
			set(key, value)
		elif typeof(current) == TYPE_FLOAT and typeof(value) == TYPE_INT:
			set(key, float(value))
	if OS.has_feature("web"):
		web_shadows = config.get_value("settings", "web_shadows", false) == true
		var version: Variant = config.get_value("settings", "web_settings_version", 0)
		if LEGACY_WEB_RENDER_DEFAULTS.has(version) and is_equal_approx(render_scale, LEGACY_WEB_RENDER_DEFAULTS[version]):
			render_scale = DEFAULT_RENDER_SCALE

func _is_window_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
