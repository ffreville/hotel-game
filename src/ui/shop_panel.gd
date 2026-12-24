class_name ShopPanel
extends ColorRect
## Boutique, ouverte à toute heure : le jeu attend qu'elle se referme.

signal closed
## Un achat, une formation ou une embauche a été fait.
signal changed

enum Page { HOTEL, STAFF, WORKS, STARS, REGULARS, DECOR, RESTORE }

## Emplacement choisi (0 à 11) et sa chambre, null si elle reste à construire.
var lot: int = 0
var room: Room
## Pièce choisie (HotelMap.WINGS) plutôt qu'une chambre, ou "".
var wing: StringName = &""
var page: Page = Page.HOTEL
var _sim: HotelSim
var _box: VBoxContainer


func _init() -> void:
	color = Color(Pal.INK, 0.65)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	# Calé en haut : les onglets ne bougent pas quand la page change de hauteur.
	var top := VBoxContainer.new()
	top.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.offset_top = 14
	add_child(top)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(330, 0)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	top.add_child(panel)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 3)
	panel.add_child(_box)


## `at_lot` : emplacement montré d'abord, ou -1. `at_wing` : pièce montrée.
func open(sim: HotelSim, at_lot: int = -1, at_wing: StringName = &"") -> void:
	_sim = sim
	lot = 0
	wing = at_wing
	page = Page.RESTORE if sim.hotel.page != "" and at_lot < 0 and (at_wing == &"" or at_wing == &"kitchen") else Page.HOTEL
	if at_wing == &"kitchen":
		wing = &""
	# On montre d'abord une chambre où le bruit a gâché la nuit.
	for r in sim.rooms:
		if r.bad_night:
			lot = r.index
			break
	if at_lot >= 0:
		lot = at_lot
	visible = true
	_rebuild()


func _rebuild() -> void:
	room = _sim.room_at(lot)
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	var title := PixelTheme.label("Boutique", Pal.GOLD, 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(title)
	_box.add_child(PixelTheme.label("En caisse : %d €    Charges : %d € chaque matin à 7 h" % [_sim.money, _sim.daily_costs()],
		Pal.GREEN if _sim.money > 0 else Pal.RED))
	_box.add_child(PixelTheme.label("Prix orange : tu risques de ne plus pouvoir payer les charges.", Pal.PAPER_DARK))
	_box.add_child(_pages())
	match page:
		Page.HOTEL: _add_hotel()
		Page.STAFF: _add_staff()
		Page.WORKS: _add_works()
		Page.STARS: GoalList.fill(_box, _sim)
		Page.REGULARS: _add_regulars()
		Page.DECOR: _add_decor()
		Page.RESTORE: _add_restoration()
	var done := PixelTheme.button("Retour au jeu", closed.emit)
	done.name = "Done"
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(done)


func _pages() -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 3)
	var pages: Array[Page] = [Page.HOTEL, Page.DECOR, Page.STAFF, Page.WORKS, Page.STARS, Page.REGULARS]
	if _sim.hotel.page != "":
		pages.push_front(Page.RESTORE)
	for p in pages:
		var b := PixelTheme.button(["Hôtel", "Personnel", "Travaux %d" % _sim.works.jobs.size(), "Étoiles", "Habitués", "Objets", _sim.hotel.page][p], _show_page.bind(p))
		b.name = ["PageHotel", "PageStaff", "PageWorks", "PageStars", "PageRegulars", "PageDecor", "PageRestore"][p]
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(50, 0)
		b.set_pressed_no_signal(p == page)
		row.add_child(b)
	return row


func _show_page(p: Page) -> void:
	page = p
	_rebuild()


func _add_hotel() -> void:
	for upgrade in _sim.shop.types:
		if not upgrade.per_room and not upgrade.decor and not upgrade.wing and not upgrade.restoration:
			_box.add_child(_row(upgrade, null))
	_box.add_child(_tabs("Aile ouest", 0))
	_box.add_child(_tabs("Aile est", 1))
	_box.add_child(_wing_tabs())
	if wing != &"":
		_add_wing()
	elif room == null:
		_add_building()
	else:
		_add_upgrades()


# --- But de l'hôtel ----------------------------------------------------------------------

func _add_restoration() -> void:
	GoalList.restoration(_box, _sim)
	_box.add_child(PixelTheme.label("Grands travaux" if _sim.hotel.ruined() else "Matériel", Pal.GOLD))
	for upgrade in _sim.hotel.restorations:
		_box.add_child(_row(upgrade, null))
	if not _sim.hotel.ruined():
		return
	_box.add_child(PixelTheme.label("Chambres : clique une ruine sur la carte, ou choisis-la dans l'onglet Hôtel.", Pal.PAPER_DARK))
	if _sim.debt == 0:
		_box.add_child(PixelTheme.label("Dette : tout est remboursé !", Pal.GREEN))
		return
	_box.add_child(PixelTheme.label("Dette : %d € · intérêts : %d € chaque matin, moins si tu rembourses" % [_sim.debt, Restoration.interest(_sim)], Pal.GOLD))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	for amount: int in [100, 500, _sim.debt]:
		if amount > _sim.debt:
			continue
		var b := PixelTheme.button("Tout rembourser" if amount == _sim.debt else "Rembourser %d €" % amount, _repay.bind(amount))
		b.name = "RepayAll" if amount == _sim.debt else "Repay%d" % amount
		b.disabled = _sim.money < amount
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_warn(b, amount)
		row.add_child(b)
	_box.add_child(row)


func _repay(amount: int) -> void:
	Restoration.repay(_sim, amount)
	changed.emit()
	_rebuild()


# --- Objets -----------------------------------------------------------------------

func _add_decor() -> void:
	_box.add_child(PixelTheme.label("Ils se voient dans l'hôtel, et chacun aide un peu, pour toujours.", Pal.PAPER_DARK))
	for upgrade in _sim.shop.types:
		if upgrade.decor:
			_box.add_child(_row(upgrade, null))


# --- Habitués ---------------------------------------------------------------------

func _add_regulars() -> void:
	_box.add_child(PixelTheme.label("Respecte leur habitude : meilleur avis, et %d € de pourboire." % _sim.rules.regular_tip, Pal.PAPER_DARK))
	if _sim.regulars.book.is_empty():
		_box.add_child(PixelTheme.label("Personne encore. Un client à 5 étoiles peut le devenir."))
	for r in _sim.regulars.book:
		var here := _sim.guests.any(func(g: Guest) -> bool: return g.regular == r)
		var when := "aujourd'hui" if here else ("bientôt" if r.next_day <= _sim.day else "jour %d" % r.next_day)
		var row := _item("icon_heart", r.name, "%s · aime %s" % [r.type.title, r.wish_text()])
		row.add_child(PixelTheme.label("%s%s" % ["%d retour%s · " % [r.visits, "s" if r.visits > 1 else ""] if r.visits > 0 else "", when], Pal.GOLD))
		_box.add_child(row)


# --- Personnel --------------------------------------------------------------------

func _add_staff() -> void:
	_box.add_child(PixelTheme.label("Formation : %d €, %d h d'absence, -%d de forme, puis travail plus rapide." % [
		_sim.rules.training_price, _sim.rules.training_hours, _sim.rules.training_energy], Pal.PAPER_DARK))
	for who in _sim.staff:
		_add_training(who)
	for job in _sim.works.hires():
		_box.add_child(PixelTheme.label("%s arrive dans %s." % [job.person.name, job.time_left()], Pal.GREEN))
	var places := _sim.team.places(_sim)
	if places <= 0:
		_box.add_child(PixelTheme.label("L'équipe est au complet." if _sim.rating.unlocked(_sim.rules.hire_stars) else "Équipe au complet. Une place de plus à %d étoiles." % _sim.rules.hire_stars, Pal.PAPER_DARK))
		return
	_box.add_child(PixelTheme.label("À embaucher, encore %d place%s (salaire pris chaque matin, délai) :" % [places, "s" if places > 1 else ""], Pal.GOLD))
	if _sim.team.offers.is_empty():
		_box.add_child(PixelTheme.label("Plus personne aujourd'hui. D'autres demain matin.", Pal.PAPER_DARK))
	for data in _sim.team.offers:
		_box.add_child(_offer_row(data))


func _add_training(who: Staff) -> void:
	var title := HBoxContainer.new()
	var l := PixelTheme.label("%s · %s · %s · %s" % [who.name, Staff.specialty_name(who.specialty), "en formation, encore %s" % _sim.works.training(who).time_left() if who.absent else "forme %d %%" % roundi(who.energy), who.character.title],
		Pal.ORANGE if who.tired(_sim.rules) else Pal.PAPER)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(l)
	if who.wage > 0:
		var leave := PixelTheme.button("Renvoyer (-%d €/jour)" % who.wage, _dismiss.bind(who))
		leave.name = "Dismiss_%s" % who.id
		title.add_child(leave)
	_box.add_child(title)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	for i in Staff.SKILL_NAMES.size():
		var reason := _sim.team.train_refusal(_sim, who, i as Staff.Skill)
		var b := PixelTheme.button("%s %d/%d" % [Staff.SKILL_NAMES[i], who.skills[i], _sim.rules.training_max], _train.bind(who, i))
		b.name = "Train_%s_%d" % [who.id, i]
		b.disabled = reason != ""
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_color_override("font_disabled_color", Pal.RED if reason == "Trop cher." else (Pal.GREEN if who.skills[i] > 0 else Pal.PAPER_DARK))
		_warn(b, _sim.rules.training_price)
		row.add_child(b)
	_box.add_child(row)


func _offer_row(data: StaffData) -> Control:
	var skill := ""
	for i in data.skills.size():
		if data.skills[i] > 0:
			skill = " Niveau %d." % data.skills[i]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	var name_label := PixelTheme.label(data.name, Pal.GOLD)
	name_label.custom_minimum_size = Vector2(28, 0)
	row.add_child(name_label)
	row.add_child(PixelTheme.icon(StaffCard.specialty_icon(data.specialty)))
	var job := PixelTheme.label(Staff.specialty_name(data.specialty) if data.specialty >= 0 else "-")
	job.custom_minimum_size = Vector2(34, 0)
	row.add_child(job)
	var text := PixelTheme.label(data.character.description + skill, Pal.PAPER_DARK)
	text.clip_text = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var b := PixelTheme.button("%d €/j · %s" % [data.wage, Job.duration_text(_sim.team.notice_hours(_sim, data) * 60.0)], _hire.bind(data))
	b.name = "Hire_%s" % data.id
	b.disabled = _sim.team.hire_refusal(_sim, data) != ""
	b.custom_minimum_size = Vector2(54, 0)
	b.add_theme_color_override("font_disabled_color", Pal.RED)
	row.add_child(b)
	return row


func _train(who: Staff, skill: int) -> void:
	_sim.team.train(_sim, who, skill as Staff.Skill)
	changed.emit()
	_rebuild()


func _hire(data: StaffData) -> void:
	_sim.team.hire(_sim, data)
	changed.emit()
	_rebuild()


func _dismiss(who: Staff) -> void:
	_sim.team.dismiss(_sim, who)
	changed.emit()
	_rebuild()


# --- Hôtel ------------------------------------------------------------------------


func _add_upgrades() -> void:
	_box.add_child(PixelTheme.label("%s · standing %d/3 · %d €/nuit%s" % [
		room.type.title, room.standing(), room.price() + _sim.star_fee(), " · nuit gâchée par le bruit !" if room.bad_night else ""],
		Pal.ORANGE if room.bad_night else Pal.PAPER_DARK))
	for upgrade in _sim.shop.types:
		if upgrade.per_room:
			_box.add_child(_row(upgrade, room))


func _add_building() -> void:
	_box.add_child(PixelTheme.label("%d · %s · charges +%d €/jour" % [Room.number_for(lot), "en ruine" if _sim.hotel.ruined() else "à construire", _sim.rules.room_upkeep + _sim.rules.star_upkeep * (_sim.rating.stars - 1)], Pal.PAPER_DARK))
	for type in _sim.shop.choices(_sim, lot):
		_box.add_child(_build_row(type))


func _tabs(title: String, side: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var l := PixelTheme.label(title, Pal.GOLD)
	l.custom_minimum_size = Vector2(44, 0)
	row.add_child(l)
	for i in range(side * Room.PER_WING, (side + 1) * Room.PER_WING):
		var number := Room.number_for(i)
		var b := PixelTheme.button(str(number) if _sim.room_at(i) != null else "+ %d" % number, _show_lot.bind(i))
		b.name = "Room%d" % number
		b.toggle_mode = true
		b.set_pressed_no_signal(i == lot and wing == &"")
		row.add_child(b)
	return row


## Bar et salle de jeux, sur la même page que les chambres à construire.
func _wing_tabs() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	var l := PixelTheme.label("Pièces", Pal.GOLD)
	l.custom_minimum_size = Vector2(44, 0)
	row.add_child(l)
	for upgrade in _sim.shop.types:
		if upgrade.wing and not _sim.hotel.gifts.has(upgrade):
			var b := PixelTheme.button(upgrade.title if _sim.shop.has(upgrade.id) else "+ " + upgrade.title, _show_wing.bind(upgrade.id))
			b.name = "Wing_%s" % upgrade.id
			b.toggle_mode = true
			b.set_pressed_no_signal(upgrade.id == wing)
			row.add_child(b)
	return row


func _show_wing(id: StringName) -> void:
	wing = id
	_rebuild()


func _add_wing() -> void:
	_box.add_child(PixelTheme.label("Sa porte donnera dans le restaurant." if wing == &"bar" else "Sa porte sera au bout du couloir, à droite.", Pal.PAPER_DARK))
	for upgrade in _sim.shop.types:
		if upgrade.id == wing:
			_box.add_child(_row(upgrade, null))


func _show_lot(index: int) -> void:
	lot = index
	wing = &""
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


## Prix en orange quand la dépense met les charges du matin en danger.
func _warn(button: Button, price: int) -> void:
	if _sim.risky(price):
		button.add_theme_color_override("font_color", Pal.ORANGE)
		button.add_theme_color_override("font_hover_color", Pal.ORANGE)


func _build_row(type: RoomTypeData) -> Control:
	var row := _item("icon_wrench", type.title, "%d place%s · standing %d/3 · %d €/nuit" % [type.capacity, "s" if type.capacity > 1 else "", type.standing, type.price])
	var b := PixelTheme.button("%d € · %s" % [type.build_price, Job.duration_text(type.build_hours * 60.0)], _build.bind(type))
	b.name = "Build_%s" % type.id
	_warn(b, type.build_price)
	var locked := not _sim.hotel.ruined() and not _sim.rating.unlocked(type.stars)
	if locked:
		b.text = "%d étoiles" % type.stars
	var reason := _sim.shop.build_refusal(_sim, lot, type)
	if not locked and reason not in ["", "Trop cher."]:
		b.text = reason
	b.disabled = reason != ""
	b.custom_minimum_size = Vector2(74, 0)
	b.add_theme_color_override("font_disabled_color", Pal.RED if reason == "Trop cher." else Pal.PAPER_DARK)
	row.add_child(b)
	return row


func _build(type: RoomTypeData) -> void:
	_sim.shop.build(_sim, lot, type)
	changed.emit()
	_rebuild()


func _row(upgrade: UpgradeData, for_room: Room) -> Control:
	var count := _sim.shop.count(upgrade, for_room)
	var row := _item(upgrade.icon, upgrade.title, upgrade.description if upgrade.max_count == 1 else "%s (%d/%d)" % [upgrade.description, count, upgrade.max_count])
	var reason := _sim.shop.refusal(_sim, upgrade, for_room)
	var full := reason not in ["", "Trop cher."]
	var caption := reason if full else "%d € · %s%s" % [upgrade.price, "arrêt " if upgrade.per_room or not upgrade.closes.is_empty() else "", Job.duration_text(upgrade.hours * 60.0)]
	if not _sim.rating.unlocked(upgrade.stars):
		caption = "%d étoiles" % upgrade.stars
	var b := PixelTheme.button(caption, _buy.bind(upgrade, for_room))
	b.name = "Buy_%s" % upgrade.id
	_warn(b, upgrade.price)
	b.disabled = reason != ""
	b.custom_minimum_size = Vector2(74, 0)
	b.add_theme_color_override("font_disabled_color", Pal.GREEN if reason == "Acheté" else (Pal.PAPER_DARK if full else Pal.RED))
	row.add_child(b)
	return row


# --- En cours ---------------------------------------------------------------------

func _add_works() -> void:
	_box.add_child(PixelTheme.label("Chantiers : %d sur %d en même temps." % [_sim.works.sites(), _sim.rules.sites_max], Pal.PAPER_DARK))
	if _sim.works.jobs.is_empty():
		_box.add_child(PixelTheme.label("Rien en cours."))
	for job in _sim.works.jobs:
		var row := HBoxContainer.new()
		var l := PixelTheme.label(job.label())
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var back := ColorRect.new()
		back.color = Pal.INK
		back.custom_minimum_size = Vector2(80, 5)
		back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var bar := ColorRect.new()
		bar.color = Pal.GREEN
		bar.position = Vector2.ONE
		bar.size = Vector2(roundf(78.0 * job.progress()), 3)
		back.add_child(bar)
		row.add_child(back)
		var time := PixelTheme.label(job.time_left(), Pal.GOLD)
		time.custom_minimum_size = Vector2(44, 0)
		time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(time)
		_box.add_child(row)


func _buy(upgrade: UpgradeData, for_room: Room) -> void:
	_sim.shop.buy(_sim, upgrade, for_room)
	changed.emit()
	_rebuild()
