class_name PlayerHud
extends CanvasLayer

const RING_ON := Color(0.42, 0.95, 0.45, 0.95)
const RING_OFF := Color(1.0, 1.0, 1.0, 0.32)
const HURT_COLOR := Color(1.0, 0.18, 0.12, 0.9)
const HIT_MARKER_TIME := 1.1

@onready var crosshair: Control = $Crosshair
@onready var prompt_label: Label = $Prompt
@onready var vignette: ColorRect = get_node_or_null("DamageVignette")
@onready var health_bar: Control = get_node_or_null("HealthBar")
@onready var run_timer: Label = $RunTimer

var has_kerdl := false
var placeable := false
var health := 1.0
var fuse := -1.0
var _ring_color := RING_OFF
var _ring_scale := 1.0
var _was_placeable := false
var _flash := 0.0
var _shown_health := 1.0
var _bar_alpha := 0.0
var _hit_markers: Array[Vector2] = []
var _time := 0.0
var _web := OS.has_feature("web")
var _redraw_elapsed := 0.0
var _timed_chamber := -1
var _timer_tick := -1
var _split_finished := false

func _ready() -> void:
	Settings.changed.connect(_update_timer_visibility)

func set_run_time(chamber: int, time_msec: int, finished := false) -> void:
	var tick := time_msec if finished else floori(time_msec / 100.0)
	if _timed_chamber == chamber and _timer_tick == tick and _split_finished == finished:
		return
	_timed_chamber = chamber
	_timer_tick = tick
	_split_finished = finished
	var caption := "Split" if finished else "Chamber"
	run_timer.text = "%s %02d  ·  %s" % [caption, chamber + 1, RunStats.format_time(time_msec, not finished)]
	_update_timer_visibility()

func _update_timer_visibility() -> void:
	run_timer.visible = Settings.show_run_timer and _timed_chamber >= 0

func _process(delta: float) -> void:
	if _web:
		_redraw_elapsed += delta
		if _redraw_elapsed < 1.0 / 30.0:
			return
		delta = _redraw_elapsed
		_redraw_elapsed = 0.0
	_time += delta
	if placeable and not _was_placeable:
		_ring_scale = 1.35
	_was_placeable = placeable
	_ring_scale = lerpf(_ring_scale, 1.0, 1.0 - exp(-12.0 * delta))
	_ring_color = _ring_color.lerp(RING_ON if placeable else RING_OFF, 1.0 - exp(-18.0 * delta))

	_flash = maxf(_flash - delta * 1.6, 0.0)
	_shown_health = lerpf(_shown_health, health, 1.0 - exp(-6.0 * delta))
	if vignette:
		var low := clampf((0.6 - health) / 0.6, 0.0, 1.0) * 0.75
		var amount := maxf(_flash, low)
		vignette.visible = amount > (0.001 if _web else 0.0)
		if vignette.visible:
			(vignette.material as ShaderMaterial).set_shader_parameter(&"amount", amount)
	var bar_was_visible := _bar_alpha > 0.01
	_bar_alpha = move_toward(_bar_alpha, 1.0 if health < 0.995 else 0.0, delta * (4.0 if health < 0.995 else 1.2))
	for i in range(_hit_markers.size() - 1, -1, -1):
		_hit_markers[i].y -= delta
		if _hit_markers[i].y <= 0.0:
			_hit_markers.remove_at(i)
	crosshair.queue_redraw()
	if health_bar and (bar_was_visible or _bar_alpha > 0.01):
		health_bar.queue_redraw()

func set_prompt(text: String) -> void:
	if not is_node_ready():
		return
	if text != "":
		prompt_label.text = "[E]  " + text
	var target := 1.0 if text != "" else 0.0
	prompt_label.modulate.a = move_toward(prompt_label.modulate.a, target, 0.2)

func owie(strength: float, direction: float) -> void:
	_flash = clampf(maxf(_flash, 0.35 + strength * 0.9), 0.0, 1.0)
	if not is_nan(direction):
		_hit_markers.append(Vector2(direction, HIT_MARKER_TIME))

func _draw_crosshair() -> void:
	var center := crosshair.size * 0.5
	crosshair.draw_circle(center, 2.5, Color(0, 0, 0, 0.5))
	crosshair.draw_circle(center, 1.6, Color(1, 1, 1, 0.95))
	for marker in _hit_markers:
		var alpha := clampf(marker.y / HIT_MARKER_TIME, 0.0, 1.0)
		var angle := marker.x - PI * 0.5
		var color := Color(HURT_COLOR, HURT_COLOR.a * alpha)
		crosshair.draw_arc(center, 64.0, angle - 0.32, angle + 0.32, 16, Color(0, 0, 0, 0.4 * alpha), 9.0, true)
		crosshair.draw_arc(center, 64.0, angle - 0.3, angle + 0.3, 16, color, 6.0, true)
	if fuse >= 0.0:
		var urgent := fuse < 0.3
		var fuse_color := Color(1.0, 0.85, 0.2).lerp(Color(1.0, 0.15, 0.1), 1.0 - fuse)
		if urgent and fmod(_time * 8.0, 1.0) < 0.4:
			fuse_color = Color(1, 1, 1)
		crosshair.draw_arc(center, 24.0, 0.0, TAU, 48, Color(0, 0, 0, 0.35), 5.0, true)
		crosshair.draw_arc(center, 24.0, -PI * 0.5, -PI * 0.5 + TAU * fuse, 48, fuse_color, 3.0, true)
	if not has_kerdl:
		return
	var radius := 12.0 * _ring_scale
	crosshair.draw_arc(center, radius, 0.0, TAU, 48, Color(0, 0, 0, 0.35), 4.0, true)
	crosshair.draw_arc(center, radius, 0.0, TAU, 48, _ring_color, 2.0, true)
	if placeable:
		for i in 4:
			var dir := Vector2.from_angle(i * TAU / 4.0 + TAU / 8.0)
			crosshair.draw_line(center + dir * (radius + 3.0), center + dir * (radius + 8.0), _ring_color, 2.0, true)

func _draw_health_bar() -> void:
	if _bar_alpha <= 0.01:
		return
	var bar_size := health_bar.size
	var back := Rect2(Vector2.ZERO, bar_size)
	health_bar.draw_rect(back, Color(0, 0, 0, 0.45 * _bar_alpha))
	var inner := back.grow(-3.0)
	var color := Color(0.42, 0.95, 0.45).lerp(HURT_COLOR, clampf((0.5 - _shown_health) / 0.5, 0.0, 1.0))
	if _shown_health > health + 0.01:
		health_bar.draw_rect(Rect2(inner.position, Vector2(inner.size.x * _shown_health, inner.size.y)), Color(1, 1, 1, 0.5 * _bar_alpha))
	health_bar.draw_rect(Rect2(inner.position, Vector2(inner.size.x * health, inner.size.y)), Color(color, 0.95 * _bar_alpha))
