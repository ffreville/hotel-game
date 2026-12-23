class_name StaffCard
extends PanelContainer
## Carte d'un employé : ce qu'il fait et sa file d'ordres.

signal picked(who: Staff)

var who: Staff
var _status: Label
## Parures propres, sales et assiettes portées : icône et nombre, cachés à zéro.
var _carried: Array[Control] = []
var _chips: Array[Button] = []


func _init(p_who: Staff) -> void:
	who = p_who
	custom_minimum_size = Vector2(92, 42)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	add_child(row)
	var portrait := TextureRect.new()
	portrait.texture = Sprites.frame(String(who.id), 0, Sprites.PERSON_SIZE)
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(portrait)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 0)
	row.add_child(column)
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 1)
	column.add_child(header)
	var title := PixelTheme.label(who.name, Pal.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	for icon: String in ["icon_linen_clean", "icon_linen_dirty", "icon_plate", "icon_wrench"]:
		_carried.append(PixelTheme.icon(icon))
		_carried.append(PixelTheme.label())
	for part in _carried:
		header.add_child(part)
	_status = PixelTheme.label()
	_status.clip_text = true
	_status.custom_minimum_size = Vector2(67, 0)
	column.add_child(_status)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 1)
	column.add_child(chips)
	for i in Staff.QUEUE_MAX:
		var chip := PixelTheme.button("", func() -> void: GameState.sim.cancel_order(who, i))
		chip.tooltip_text = "Annuler cet ordre"
		chip.add_theme_stylebox_override("normal", PixelTheme.box(Pal.PANEL_LIGHT, Pal.INK, 2, 0))
		chip.add_theme_stylebox_override("hover", PixelTheme.box(Pal.RED, Pal.INK, 2, 0))
		chips.add_child(chip)
		_chips.append(chip)


func refresh(selected: bool) -> void:
	add_theme_stylebox_override("panel", PixelTheme.box(Pal.PANEL, Pal.GOLD if selected else Pal.INK, 3, 2))
	_status.text = who.status
	var counts: Array[int] = [who.clean_linen, who.dirty_linen, who.plates, 1 if who.has_tools else 0]
	for i in counts.size():
		_carried[i * 2].visible = counts[i] > 0
		_carried[i * 2 + 1].visible = counts[i] > 0
		(_carried[i * 2 + 1] as Label).text = str(counts[i])
	for i in _chips.size():
		# Trois ordres tiennent dans la carte ; les suivants restent en file.
		_chips[i].visible = i < who.queue.size() and i < 3
		if _chips[i].visible:
			_chips[i].text = _order_label(who.queue[i])


static func _order_label(order: Dictionary) -> String:
	match order["task"]:
		Staff.Task.CLEAN: return str((order["target"] as Room).number)
		Staff.Task.TAKE: return "Dra"
		Staff.Task.DROP: return "Bac"
		Staff.Task.SERVE: return "Cli"
		Staff.Task.COOK: return "Cui"
		Staff.Task.PLATES: return "Pla"
		Staff.Task.FEED: return "Ser"
		Staff.Task.CLEAR: return "Tab"
		Staff.Task.TOOLS: return "Out"
		Staff.Task.REPAIR: return "Rép"
		Staff.Task.WASHER: return "Lav"
		Staff.Task.DRYER: return "Séc"
	return "Acc"


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		picked.emit(who)
		accept_event()
