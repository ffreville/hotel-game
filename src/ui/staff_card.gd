class_name StaffCard
extends PanelContainer
## Carte d'un employé : ce qu'il fait et sa file d'ordres.

signal picked(who: Staff)
signal train_pressed(who: Staff)
signal auto_pressed(who: Staff)

## Par Staff.Skill.
const SKILL_ICONS: Array[String] = ["icon_bell", "icon_broom", "icon_plate", "icon_wrench"]

var who: Staff
var _compact: bool
var _status: Label
## Parures propres, sales et assiettes portées : icône et nombre, cachés à zéro.
var _carried: Array[Control] = []
var _chips: Array[Button] = []
var _specialty: TextureRect
var _train: Button
var _auto: Button


## `compact` : à quatre, les cartes perdent leur portrait pour tenir en largeur.
func _init(p_who: Staff, compact: bool = false) -> void:
	who = p_who
	_compact = compact
	custom_minimum_size = Vector2(69 if compact else 92, 42)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	add_child(row)
	var portrait := TextureRect.new()
	portrait.texture = Sprites.frame(String(who.id), 0, Sprites.PERSON_SIZE)
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.visible = not compact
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
	title.clip_text = compact
	header.add_child(title)
	for icon: String in ["icon_linen_clean", "icon_linen_dirty", "icon_plate", "icon_wrench"]:
		_carried.append(PixelTheme.icon(icon))
		_carried.append(PixelTheme.label())
	for part in _carried:
		header.add_child(part)
	_status = PixelTheme.label()
	_status.clip_text = true
	_status.custom_minimum_size = Vector2(61 if compact else 67, 0)
	column.add_child(_status)
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 1)
	column.add_child(chips)
	_specialty = PixelTheme.icon(specialty_icon(who.specialty))
	chips.add_child(_specialty)
	_auto = PixelTheme.button("Auto", func() -> void: auto_pressed.emit(who))
	_auto.name = "Auto"
	_auto.toggle_mode = true
	_auto.tooltip_text = "Enchaîne ses tâches (A)"
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		_auto.add_theme_stylebox_override(state, PixelTheme.box(Pal.GREEN if state.ends_with("pressed") else Pal.PANEL_LIGHT, Pal.GOLD if state.begins_with("hover") else Pal.INK, 2, 0))
	for color: String in ["font_pressed_color", "font_hover_pressed_color"]:
		_auto.add_theme_color_override(color, Pal.INK)
	chips.add_child(_auto)
	_train = PixelTheme.button("Former", func() -> void: train_pressed.emit(who))
	_train.name = "Train"
	_train.add_theme_stylebox_override("normal", PixelTheme.box(Pal.PANEL_LIGHT, Pal.INK, 2, 0))
	_train.add_theme_stylebox_override("hover", PixelTheme.box(Pal.INK, Pal.GOLD, 2, 0))
	chips.add_child(_train)
	for i in Staff.QUEUE_MAX:
		var chip := PixelTheme.button("", func() -> void: GameState.sim.cancel_order(who, i))
		chip.tooltip_text = "Annuler cet ordre"
		chip.add_theme_stylebox_override("normal", PixelTheme.box(Pal.PANEL_LIGHT, Pal.INK, 2, 0))
		chip.add_theme_stylebox_override("hover", PixelTheme.box(Pal.RED, Pal.INK, 2, 0))
		chips.add_child(chip)
		_chips.append(chip)


func refresh(selected: bool) -> void:
	add_theme_stylebox_override("panel", PixelTheme.box(Pal.PANEL, Pal.GOLD if selected else Pal.INK, 3, 2))
	# Sans ordre, la carte rappelle la spécialité.
	if who.absent:
		_status.text = "Formation %s" % GameState.sim.works.training(who).time_left()
	elif who.queue.is_empty():
		_status.text = "Se repose" if GameState.sim.night else Staff.specialty_name(who.specialty)
	else:
		_status.text = who.status
	# Ce qu'il a choisi seul se lit au-dessus : seuls tes ordres ont une case.
	var mine := range(who.queue.size()).filter(func(i: int) -> bool: return not who.queue[i].get("own", false))
	_auto.visible = not who.absent and (who.auto or mine.is_empty())
	_auto.set_pressed_no_signal(who.auto)
	_train.visible = mine.is_empty() and not who.absent
	_specialty.visible = not (_compact and _auto.visible and not mine.is_empty())
	queue_redraw()
	var counts: Array[int] = [who.clean_linen, who.dirty_linen, who.plates, 1 if who.has_tools else 0]
	for i in counts.size():
		_carried[i * 2].visible = counts[i] > 0
		_carried[i * 2 + 1].visible = counts[i] > 0
		(_carried[i * 2 + 1] as Label).text = str(counts[i])
		# À quatre, la place manque : une icône seule veut dire « un ».
		if _compact and counts[i] == 1:
			_carried[i * 2 + 1].visible = false
	for i in _chips.size():
		# Trois ordres tiennent dans la carte, ou deux à côté d'« Auto » ; les
		# suivants restent en file.
		_chips[i].visible = i in mine.slice(0, 2 if _auto.visible else 3)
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
		Staff.Task.BREAK: return "Caf"
		Staff.Task.TRASH: return "Pou"
		Staff.Task.PILLOW: return "Ore"
		Staff.Task.WAKE: return "Rév"
		Staff.Task.TAXI: return "Tax"
		Staff.Task.CAT: return "Cha"
		Staff.Task.DRINK: return "Bar"
		Staff.Task.COINS: return "Piè"
		Staff.Task.MOP: return "Sol"
		Staff.Task.KID: return "Enf"
		Staff.Task.POOL: return "Eau"
	return "Acc"


static func specialty_icon(skill: int) -> String:
	return SKILL_ICONS[skill] if skill >= 0 else "icon_anyone"


## Icône de la spécialité, à l'écran.
func specialty_rect() -> Rect2:
	return _specialty.get_global_rect().grow(1.0)


## Barre de forme, au bas de la carte.
func _draw() -> void:
	var rules := GameState.sim.rules
	var color := Pal.GREEN
	if who.tired(rules):
		color = Pal.RED if who.energy < rules.tired_below / 2.0 else Pal.ORANGE
	draw_rect(Rect2(3, size.y - 4, size.x - 6, 2), Pal.INK)
	draw_rect(Rect2(3, size.y - 4, roundf((size.x - 6) * who.energy / Staff.ENERGY_MAX), 2), color)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		picked.emit(who)
		accept_event()
