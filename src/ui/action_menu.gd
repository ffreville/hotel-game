class_name ActionMenu
extends PanelContainer
## Petit menu ouvert à l'endroit du clic. Les actions impossibles sont grisées,
## avec la raison. Il suit la situation tant qu'il reste ouvert.

signal chosen(entry: Dictionary)

var target: Variant = null
var entries: Array[Dictionary] = []
## Endroit du clic.
var at: Vector2
var _title: String = ""
var _box: VBoxContainer


func _init() -> void:
	visible = false
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 1)
	add_child(_box)


func _ready() -> void:
	add_theme_stylebox_override("panel", PixelTheme.box(Pal.PANEL, Pal.GOLD, 4, 3))


func open(p_at: Vector2, p_target: Variant, title: String, p_entries: Array[Dictionary]) -> void:
	at = p_at
	target = p_target
	entries = []
	visible = true
	update(title, p_entries)


func close() -> void:
	visible = false
	target = null


## Ne refait les boutons que si quelque chose a changé.
func update(title: String, p_entries: Array[Dictionary]) -> void:
	if p_entries.is_empty():
		close()
		return
	if title == _title and p_entries == entries:
		return
	_title = title
	entries = p_entries
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	_box.add_child(PixelTheme.label(title, Pal.GOLD))
	for entry in entries:
		var reason: String = entry["reason"]
		var b := PixelTheme.button(entry["text"] + ("" if reason == "" else "  (%s)" % reason.trim_suffix(".")), chosen.emit.bind(entry))
		b.name = "Act_%s" % entry["id"]
		b.disabled = reason != ""
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_color_override("font_disabled_color", Color(Pal.PAPER_DARK, 0.75))
		_box.add_child(b)
	size = Vector2.ZERO
	var area := get_viewport_rect().size
	var wanted := get_combined_minimum_size()
	position = Vector2(
		clampf(at.x + 6.0, 1.0, area.x - wanted.x - 1.0),
		clampf(at.y + 4.0, Hud.TOP + 1.0, area.y - wanted.y - 1.0)).round()
