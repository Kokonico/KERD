class_name ChamberSign
extends Node3D

@export var number := 0
@export var title := ""
@export var model_scene: PackedScene
@export var completed_material: Material

@onready var number_label: Label3D = $NumberLabel
@onready var title_label: Label3D = $TitleLabel
@onready var progress_label: Label3D = $ProgressLabel
@onready var progress_bar: Node3D = $ProgressBar

func _ready() -> void:
	ModelSwap.apply(get_node_or_null("Model"), model_scene)
	var level := BaseLevel.of(self)
	var index := Levels.find_index(level.scene_file_path) if level else -1
	var shown_number := number if number > 0 else index + 1
	var total := Levels.count()
	number_label.text = "%02d" % maxi(shown_number, 0)
	if title != "":
		title_label.text = title
	elif level:
		title_label.text = level.chamber_title
	progress_label.text = "%02d / %02d" % [shown_number, total]

	for i in progress_bar.get_child_count():
		var segment := progress_bar.get_child(i) as MeshInstance3D
		segment.material_override = completed_material if i < shown_number else null
