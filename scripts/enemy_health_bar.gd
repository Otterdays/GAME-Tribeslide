extends Node3D

## Reusable billboard health bar for floating enemies.
## The enemy owns health; this node only renders the current value.

@export var display_name := "DRONE"
@export var max_value := 55.0
@export var value := 55.0

@onready var fill: MeshInstance3D = $Fill
@onready var fill_highlight: MeshInstance3D = $FillHighlight
@onready var label: Label3D = $Label
@onready var name_tag: Label3D = $NameTag

var fill_material: StandardMaterial3D

func _ready() -> void:
	if fill and fill.material_override is StandardMaterial3D:
		fill_material = (fill.material_override as StandardMaterial3D).duplicate()
		fill.material_override = fill_material
	if not name_tag and has_node("NameTag"):
		name_tag = get_node("NameTag")
	_refresh()

func set_health(current: float, maximum: float) -> void:
	max_value = maxf(maximum, 0.1)
	value = clampf(current, 0.0, max_value)
	_refresh()

func set_name_tag(text: String) -> void:
	if name_tag:
		name_tag.text = text

func _process(_delta: float) -> void:
	# Billboard materials handle orientation; this subtle hover keeps the UI alive
	# with the drone without changing the enemy's gameplay transform.
	if label:
		label.modulate.a = 0.86 + sin(Time.get_ticks_msec() * 0.004) * 0.08

func _refresh() -> void:
	if not fill:
		return
	var ratio := clampf(value / max_value, 0.0, 1.0)
	# The bar is left-anchored while scaling so damage removes its right edge.
	fill.scale.x = ratio
	fill.position.x = -0.8 * (1.0 - ratio)
	if fill_highlight:
		fill_highlight.scale.x = ratio
		fill_highlight.position.x = -0.8 * (1.0 - ratio)
	if fill_material:
		if ratio <= 0.3:
			fill_material.albedo_color = Color(1.0, 0.12, 0.12, 1.0)
		elif ratio <= 0.6:
			fill_material.albedo_color = Color(1.0, 0.62, 0.12, 1.0)
		else:
			fill_material.albedo_color = Color(0.2, 0.95, 0.72, 1.0)
	if label:
		label.text = "%d%%" % int(round(ratio * 100.0))
