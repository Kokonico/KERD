extends Node
# Audio.play(&"id") / play_at / play_on / play_loop. ids live in sound_bank.gd

const DEFAULT_DISTANCE := 40.0
const MIN_REPEAT_TIME := 0.03
const WEB_SAMPLE_BUDGET_USEC := 3000

var _streams := {}
var _looping_streams := {}
var _last_played := {}
var _missing_warned := {}
var _web_samples_started := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_node_showed_up)

func has_sound(id: StringName) -> bool:
	return SoundBank.SOUNDS.has(id)

func warm_web_samples() -> void:
	if not OS.has_feature("web") or _web_samples_started:
		return
	_web_samples_started = true
	var deadline := Time.get_ticks_usec() + WEB_SAMPLE_BUDGET_USEC
	for sound: Dictionary in SoundBank.SOUNDS.values():
		var looping: bool = sound.get("loop", false)
		for path: String in sound.files:
			var stream := _stream_at_path(path, looping)
			if stream and stream.can_be_sampled() and not AudioServer.is_stream_registered_as_sample(stream):
				AudioServer.register_stream_as_sample(stream)
			if Time.get_ticks_usec() >= deadline:
				await get_tree().process_frame
				deadline = Time.get_ticks_usec() + WEB_SAMPLE_BUDGET_USEC

func play(id: StringName, volume_db := 0.0, pitch_scale := 1.0) -> AudioStreamPlayer:
	var stream := _grab_stream(id, false)
	if stream == null or not _not_spammy(id):
		return null
	var player := AudioStreamPlayer.new()
	_set_it_up(player, id, stream, volume_db, pitch_scale)
	add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return player

func play_at(id: StringName, at: Vector3, volume_db := 0.0, pitch_scale := 1.0) -> AudioStreamPlayer3D:
	var stream := _grab_stream(id, false)
	if stream == null or not _not_spammy(id):
		return null
	var player := _make_3d(id, stream, volume_db, pitch_scale)
	add_child(player)
	player.global_position = at
	player.finished.connect(player.queue_free)
	player.play()
	return player

func play_on(id: StringName, node: Node3D, volume_db := 0.0, pitch_scale := 1.0) -> AudioStreamPlayer3D:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return null
	var stream := _grab_stream(id, false)
	if stream == null or not _not_spammy(id):
		return null
	var player := _make_3d(id, stream, volume_db, pitch_scale)
	node.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return player

func play_loop(id: StringName, node: Node3D = null, volume_db := 0.0) -> Node:
	var stream := _grab_stream(id, true)
	if stream == null:
		return null
	var player: Node
	if node:
		player = _make_3d(id, stream, volume_db, 1.0)
		node.add_child(player)
	else:
		player = AudioStreamPlayer.new()
		_set_it_up(player, id, stream, volume_db, 1.0)
		add_child(player)
	player.play()
	return player

func _make_3d(id: StringName, stream: AudioStream, volume_db: float, pitch_scale: float) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	_set_it_up(player, id, stream, volume_db, pitch_scale)
	var def: Dictionary = SoundBank.SOUNDS[id]
	player.max_distance = def.get("distance", DEFAULT_DISTANCE)
	player.unit_size = player.max_distance * 0.25
	player.attenuation_filter_cutoff_hz = 12000.0
	return player

func _set_it_up(player: Node, id: StringName, stream: AudioStream, volume_db: float, pitch_scale: float) -> void:
	var def: Dictionary = SoundBank.SOUNDS[id]
	var pitch_range: Array = def.get("pitch", [1.0, 1.0])
	player.stream = stream
	player.bus = def.get("bus", &"Sound Effects")
	player.volume_db = def.get("volume_db", 0.0) + volume_db
	player.pitch_scale = randf_range(pitch_range[0], pitch_range[1]) * pitch_scale
	player.process_mode = Node.PROCESS_MODE_ALWAYS if player.bus == &"UI" else Node.PROCESS_MODE_PAUSABLE

func _not_spammy(id: StringName) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_played.get(id, -1.0) < MIN_REPEAT_TIME:
		return false
	_last_played[id] = now
	return true

func _grab_stream(id: StringName, looping: bool) -> AudioStream:
	if not SoundBank.SOUNDS.has(id):
		_whine_once(id, "Unknown sound id '%s'. Add it to SoundBank.SOUNDS" % id)
		return null
	var files: Array = SoundBank.SOUNDS[id].files
	if files.is_empty():
		return null
	return _stream_at_path(files.pick_random(), looping)

func _stream_at_path(path: String, looping: bool) -> AudioStream:
	if looping:
		if not _looping_streams.has(path):
			var base := _load(path)
			_looping_streams[path] = _loopify(base) if base else null
		return _looping_streams[path]
	if not _streams.has(path):
		_streams[path] = _load(path)
	return _streams[path]

func _load(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		_whine_once(path, "Sound file missing: %s" % path)
		return null
	return load(path) as AudioStream

func _loopify(stream: AudioStream) -> AudioStream:
	var copy := stream.duplicate()
	if copy is AudioStreamWAV:
		copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
		copy.loop_begin = 0
		copy.loop_end = int(copy.get_length() * copy.mix_rate)
	elif "loop" in copy:
		copy.loop = true
	return copy

func _whine_once(key: Variant, message: String) -> void:
	if _missing_warned.has(key):
		return
	_missing_warned[key] = true
	push_warning(message)

func _node_showed_up(node: Node) -> void:
	if node is BaseButton:
		var button := node as BaseButton
		button.mouse_entered.connect(func() -> void:
			if not button.disabled:
				play(&"ui_hover"))
		if not button.has_meta(&"silent"):
			var sound := &"ui_back" if button.name.containsn("back") or button.name.containsn("resume") else &"ui_click"
			button.pressed.connect(play.bind(sound))
	elif node is Slider:
		(node as Slider).value_changed.connect(func(_v: float) -> void: play(&"ui_slider"))
