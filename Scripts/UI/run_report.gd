class_name RunReport
extends CanvasLayer

signal credits_requested
signal menu_requested

@onready var header: Label = %Header
@onready var totals: Label = %Totals
@onready var rows: GridContainer = %Rows
@onready var credits: Button = %Credits

var run: RunStats
var campaign := false
var _leaving := false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	header.text = "Campaign Report" if campaign else "Session Report"
	totals.text = "%s  ·  %d points" % [RunStats.format_time(run.total_msec), run.total_score]
	for label: String in ["Chamber", "Time", "Score", "Shots", "Deaths", "Restarts"]:
		_add_cell(label, label == "Chamber", true)
	for split in run.splits:
		_add_cell("%02d  %s" % [split.chamber + 1, Levels.title(split.chamber)], true)
		_add_cell(RunStats.format_time(split.time_msec))
		_add_cell(str(split.score))
		_add_cell(str(split.shots))
		_add_cell(str(split.deaths))
		_add_cell(str(split.restarts))
	credits.grab_focus()

func _add_cell(text: String, name_column := false, heading := false) -> void:
	var label := Label.new()
	label.text = text
	if name_column:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if heading:
		label.add_theme_color_override(&"font_color", Color(0.42, 0.95, 0.45))
	rows.add_child(label)

func _credits_pressed() -> void:
	if not _leaving:
		_leaving = true
		credits_requested.emit()

func _menu_pressed() -> void:
	if not _leaving:
		_leaving = true
		menu_requested.emit()
