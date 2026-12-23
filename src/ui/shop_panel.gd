class_name ShopPanel
extends ColorRect
## Boutique du soir, entre le bilan et le jour suivant.

signal closed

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
	room = sim.rooms[0]
	# On montre d'abord une chambre où le bruit a gâché la nuit.
	for r in sim.rooms:
		if r.bad_night:
			room = r
			break
	visible = true
	_rebuild()


func _rebuild() -> void:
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
	_box.add_child(_tabs())
	_box.add_child(PixelTheme.label("%s · standing %d/3 · %d €/nuit%s" % [
		room.type.title, room.standing(), room.price(), " · nuit gâchée par le bruit !" if room.bad_night else ""],
		Pal.ORANGE if room.bad_night else Pal.PAPER_DARK))
	for upgrade in _sim.shop.types:
		if upgrade.per_room:
			_box.add_child(_row(upgrade, room))
	var done := PixelTheme.button("Ouvrir le jour %d" % (_sim.day + 1), closed.emit)
	done.name = "Done"
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(done)


func _tabs() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.add_child(PixelTheme.label("Chambre", Pal.GOLD))
	for r in _sim.rooms:
		var b := PixelTheme.button(str(r.number), _show_room.bind(r))
		b.name = "Room%d" % r.number
		b.toggle_mode = true
		b.set_pressed_no_signal(r == room)
		row.add_child(b)
	return row


func _show_room(r: Room) -> void:
	room = r
	_rebuild()


func _row(upgrade: UpgradeData, for_room: Room) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	row.add_child(PixelTheme.icon(upgrade.icon))
	var name_label := PixelTheme.label(upgrade.title)
	name_label.custom_minimum_size = Vector2(78, 0)
	row.add_child(name_label)
	var text := PixelTheme.label(upgrade.description, Pal.PAPER_DARK)
	text.clip_text = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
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
