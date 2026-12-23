class_name ShopPanel
extends ColorRect
## Boutique du soir, entre le bilan et le jour suivant.

signal closed

## Emplacement choisi (0 à 11) et sa chambre, null si elle reste à construire.
var lot: int = 0
var room: Room
var _sim: HotelSim
var _box: VBoxContainer


func _init() -> void:
	color = Color(Pal.INK, 0.65)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(330, 0)
	center.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 3)
	panel.add_child(_box)


func open(sim: HotelSim) -> void:
	_sim = sim
	lot = 0
	# On montre d'abord une chambre où le bruit a gâché la nuit.
	for r in sim.rooms:
		if r.bad_night:
			lot = r.index
			break
	visible = true
	_rebuild()


func _rebuild() -> void:
	room = _sim.room_at(lot)
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	var title := PixelTheme.label("Boutique du soir", Pal.GOLD, 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(title)
	_box.add_child(PixelTheme.label("En caisse : %d €    Charges de demain soir : %d €" % [_sim.money, _sim.rules.daily_costs],
		Pal.GREEN if _sim.money > 0 else Pal.RED))
	for upgrade in _sim.shop.types:
		if not upgrade.per_room:
			_box.add_child(_row(upgrade, null))
	_box.add_child(_tabs("Rez-de-ch.", 0))
	_box.add_child(_tabs("Étage", 1))
	if room == null:
		_add_building()
	else:
		_add_upgrades()
	var done := PixelTheme.button("Ouvrir le jour %d" % (_sim.day + 1), closed.emit)
	done.name = "Done"
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(done)


func _add_upgrades() -> void:
	_box.add_child(PixelTheme.label("%s · standing %d/3 · %d €/nuit%s" % [
		room.type.title, room.standing(), room.price(), " · nuit gâchée par le bruit !" if room.bad_night else ""],
		Pal.ORANGE if room.bad_night else Pal.PAPER_DARK))
	for upgrade in _sim.shop.types:
		if upgrade.per_room:
			_box.add_child(_row(upgrade, room))


func _add_building() -> void:
	_box.add_child(PixelTheme.label("%d · à construire, prête demain matin · charges +%d €/jour" % [Room.number_for(lot), _sim.rules.room_upkeep], Pal.PAPER_DARK))
	for type in _sim.shop.buildable:
		_box.add_child(_build_row(type))


func _tabs(title: String, level: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var l := PixelTheme.label(title, Pal.GOLD)
	l.custom_minimum_size = Vector2(44, 0)
	row.add_child(l)
	for i in range(level * Room.PER_FLOOR, (level + 1) * Room.PER_FLOOR):
		var number := Room.number_for(i)
		var b := PixelTheme.button(str(number) if _sim.room_at(i) != null else "+ %d" % number, _show_lot.bind(i))
		b.name = "Room%d" % number
		b.toggle_mode = true
		b.set_pressed_no_signal(i == lot)
		row.add_child(b)
	return row


func _show_lot(index: int) -> void:
	lot = index
	_rebuild()


func _item(icon: String, title: String, description: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(PixelTheme.icon(icon))
	var name_label := PixelTheme.label(title)
	name_label.custom_minimum_size = Vector2(78, 0)
	row.add_child(name_label)
	var text := PixelTheme.label(description, Pal.PAPER_DARK)
	text.clip_text = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	return row


func _build_row(type: RoomTypeData) -> Control:
	var row := _item("icon_wrench", type.title, "%d place%s · standing %d/3 · %d €/nuit" % [type.capacity, "s" if type.capacity > 1 else "", type.standing, type.price])
	var b := PixelTheme.button("%d €" % type.build_price, _build.bind(type))
	b.name = "Build_%s" % type.id
	b.disabled = _sim.shop.build_refusal(_sim, lot, type) != ""
	b.custom_minimum_size = Vector2(62, 0)
	b.add_theme_color_override("font_disabled_color", Pal.RED)
	row.add_child(b)
	return row


func _build(type: RoomTypeData) -> void:
	_sim.shop.build(_sim, lot, type)
	_rebuild()


func _row(upgrade: UpgradeData, for_room: Room) -> Control:
	var row := _item(upgrade.icon, upgrade.title, upgrade.description)
	var reason := _sim.shop.refusal(_sim, upgrade, for_room)
	var full := reason != "" and reason != "Trop cher."
	var count := _sim.shop.count(upgrade, for_room)
	var caption := "%d €" % upgrade.price
	if full:
		caption = "Acheté" if count > 0 else "Maximum"
	elif upgrade.max_count > 1:
		caption = "%d € (%d/%d)" % [upgrade.price, count, upgrade.max_count]
	var b := PixelTheme.button(caption, _buy.bind(upgrade, for_room))
	b.name = "Buy_%s" % upgrade.id
	b.disabled = reason != ""
	b.custom_minimum_size = Vector2(62, 0)
	b.add_theme_color_override("font_disabled_color", Pal.GREEN if count > 0 and full else (Pal.PAPER_DARK if full else Pal.RED))
	row.add_child(b)
	return row


func _buy(upgrade: UpgradeData, for_room: Room) -> void:
	_sim.shop.buy(_sim, upgrade, for_room)
	_rebuild()
