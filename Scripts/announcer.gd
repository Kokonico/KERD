extends CanvasLayer

const VOICE_DIR := "res://Audio/Voice/"
const VOICE_EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]
const CHIME_TIME := 0.7

var _voice_busy := false
var _chime_player: Node
var _blip_player: AudioStreamPlayer
var _fade: Tween
var _panel: PanelContainer
var _label: RichTextLabel
var _voice: AudioStreamPlayer
var _generation := 0

func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_PAUSABLE

	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.025, 0.03, 0.72)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(14)
	style.content_margin_left = 22
	style.content_margin_right = 22
	_panel.add_theme_stylebox_override(&"panel", style)
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 1.0
	_panel.anchor_bottom = 1.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_panel.offset_top = -150
	_panel.offset_bottom = -70
	_panel.offset_left = -460
	_panel.offset_right = 460
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.modulate.a = 0.0
	add_child(_panel)

	_label = RichTextLabel.new()
	_label.bbcode_enabled = true
	_label.fit_content = true
	_label.scroll_active = false
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override(&"normal_font_size", 22)
	_label.add_theme_font_size_override(&"bold_font_size", 22)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_label)

	_voice = AudioStreamPlayer.new()
	_voice.bus = &"Dialog"
	add_child(_voice)

func say(id: StringName) -> void:
	if id == &"":
		return
	if not AnnouncerLines.LINES.has(id):
		push_warning("Announcer line '%s' has no text in AnnouncerLines" % id)
	_yap(id)

func shut_up() -> void:
	_generation += 1
	_hush()
	_voice_busy = false
	_panel.modulate.a = 0.0

func still_yapping() -> bool:
	return _voice_busy

func _hush() -> void:
	_voice.stop()
	for player in [_chime_player, _blip_player]:
		if is_instance_valid(player):
			player.queue_free()
	_chime_player = null
	_blip_player = null

func _yap(id: StringName) -> void:
	_generation += 1
	var generation := _generation
	_hush()
	var text: String = AnnouncerLines.LINES.get(id, String(id)).replace("[[", "").replace("]]", "")
	var started := Time.get_ticks_msec()
	_voice_busy = true

	if Settings.subtitles:
		_label.text = "[color=#6cf272][b]ANNOUNCER:[/b][/color] " + text
		if _fade and _fade.is_valid():
			_fade.kill()
		_fade = create_tween()
		_fade.tween_property(_panel, "modulate:a", 1.0, 0.12)
	else:
		_panel.modulate.a = 0.0

	_chime_player = Audio.play(&"announcer_chime")
	await get_tree().create_timer(CHIME_TIME, false).timeout
	if generation != _generation:
		return

	var recording := _find_recording(id)
	var voice_length := 0.0
	if recording:
		_voice.stream = recording
		_voice.play()
		voice_length = recording.get_length()
	else:
		_blip_player = Audio.play(&"announcer_voice")
		voice_length = _blip_player.stream.get_length() if _blip_player and _blip_player.stream else 0.5
	await get_tree().create_timer(voice_length, false).timeout
	if generation != _generation:
		return
	_voice_busy = false

	var reading_time := 1.4 + text.split(" ").size() * 0.3
	var elapsed := (Time.get_ticks_msec() - started) / 1000.0
	var linger := maxf(reading_time - elapsed, 0.4)
	await get_tree().create_timer(linger, false).timeout
	if generation != _generation:
		return
	if _fade and _fade.is_valid():
		_fade.kill()
	_fade = create_tween()
	_fade.tween_property(_panel, "modulate:a", 0.0, 0.4)

func _find_recording(id: StringName) -> AudioStream:
	for extension in VOICE_EXTENSIONS:
		var path := "%s%s.%s" % [VOICE_DIR, id, extension]
		if ResourceLoader.exists(path):
			return load(path)
	return null
