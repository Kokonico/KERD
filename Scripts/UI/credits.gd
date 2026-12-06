extends CanvasLayer

signal finished

const SCROLL_SPEED := 55.0
const SKIP_DELAY := 2.0

const ENTRIES: Array = [
	["", "KERDL"],
	["", "Kinetic Energy Redirection Device Launcher"],
	["", ""],
	["Design, Code & Art", "Kokonico, and RobertFlexx"],
	["Models", "Spillypasta"],
	["Music", "\"Bet You Can ver 2\" Kevin MacLeod (incompetech.com)
Licensed under Creative Commons: By Attribution 4.0 License
http://creativecommons.org/licenses/by/4.0/, Robertflexx"],
	["Sound Effects · OpenGameArt", "Kenney, rubberduck, yd, fvcalderan\nTinyWorlds, Luke.RUSTLTD"],
	["Slide Scrape · OpenGameArt", "Scrapes · AntumDeluge\nCC0 1.0"],
	["Achievement Sound · OpenGameArt", "Achievement awarded SFX · SkyleTheFrench\nCC0 1.0"],
	["Sound Effects · Pixabay", "Universfield, u_xg7ssi08yr"],
	["Explosion Shader", "gennai (gennai.itch.io)"],
	["Engine", "Godot"],
	["", ""],
	["Testing Initiative Status", "Discontinued"],
	["Estimated Survivors", "[[1]]"],
	["", ""],
	["", "Thanks for playing."],
]

@onready var background: ColorRect = $Background
@onready var scroller: VBoxContainer = $Scroller

var _time := 0.0
var _done := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for entry: Array in ENTRIES:
		if entry[0] != "":
			var heading := Label.new()
			heading.text = entry[0].to_upper()
			heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			heading.add_theme_font_size_override(&"font_size", 16)
			heading.add_theme_color_override(&"font_color", Color(0.42, 0.95, 0.45))
			scroller.add_child(heading)
		var name_label := Label.new()
		name_label.text = entry[1]
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_font_size_override(&"font_size", 44 if entry == ENTRIES[0] else 26)
		name_label.add_theme_color_override(&"font_color", Color(0.1, 0.1, 0.12))
		scroller.add_child(name_label)
		var gap := Control.new()
		gap.custom_minimum_size.y = 22
		scroller.add_child(gap)
	scroller.position.y = get_viewport().get_visible_rect().size.y

func _process(delta: float) -> void:
	_time += delta
	scroller.position.y -= SCROLL_SPEED * delta
	scroller.position.x = (get_viewport().get_visible_rect().size.x - scroller.size.x) * 0.5
	if scroller.position.y + scroller.size.y < -40.0:
		_roll_out()

func _unhandled_input(event: InputEvent) -> void:
	if _time < SKIP_DELAY:
		return
	if event.is_action_pressed("escape") or event.is_action_pressed("jump") or (event is InputEventMouseButton and event.pressed):
		_roll_out()

func _roll_out() -> void:
	if _done:
		return
	_done = true
	finished.emit()
