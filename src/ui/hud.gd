class_name Hud
extends Control
## Barre du haut, cartes du personnel, fiche d'information et messages.

signal staff_picked(who: Staff)
signal train_pressed(who: Staff)
signal auto_pressed(who: Staff)
signal refuse_pressed
signal zoom_pressed
## Notification cliquée : la case à montrer.
signal look_pressed(cell: Vector2)
signal menu_pressed
signal goals_pressed
signal shop_pressed

const TOP: int = 18
const BOTTOM_Y: int = 226
## Vitesses des trois boutons ; le dernier passe à ×20 la nuit.
const SPEEDS: Array[float] = [1.0, 2.0, 4.0]
const NIGHT_SPEED: float = 20.0

var _clock: Label
var _money: Label
var _reputation: Label
var _goals: Button
var _clean: Label
var _dirty: Label
var _plates: Label
var _machines: Label
var _speed_buttons: Array[Button] = []
var _cards: Array[StaffCard] = []
var _cards_box: HBoxContainer
var _info_title: Label
var _info_text: Label
var _refuse: Button
var _zoom: Button
## Une ligne par sorte d'alerte : kind -> {row, button, label, key, left, next, entries}.
var _alerts: Dictionary = {}
var _alerts_box: VBoxContainer
var _seen: Dictionary = {}
var _shop: Button
var _toast: Label
var _toast_left: float = 0.0
var _last_money: int = 0
var _gain_left: float = 0.0


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	_build_top()
	_build_bottom()
	_toast = PixelTheme.label()
	_toast.position = Vector2(116, TOP + 1)
	_toast.add_theme_stylebox_override("normal", PixelTheme.box(Pal.INK, Pal.INK, 5, 1))
	_toast.visible = false
	add_child(_toast)
	_zoom = PixelTheme.button("", zoom_pressed.emit)
	_zoom.name = "Zoom"
	add_child(_zoom)
	_alerts_box = VBoxContainer.new()
	_alerts_box.position = Vector2(1, TOP + 14)
	_alerts_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alerts_box.add_theme_constant_override("separation", 1)
	add_child(_alerts_box)
	_shop = PixelTheme.button("", shop_pressed.emit)
	_shop.name = "Shop"
	add_child(_shop)


func _build_top() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", PixelTheme.box(Pal.PANEL, Pal.INK, 5, 1))
	bar.position = Vector2.ZERO
	bar.size = Vector2(480, TOP)
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	bar.add_child(row)
	_goals = PixelTheme.button("", goals_pressed.emit)
	_goals.name = "Goals"
	_goals.icon = Sprites.texture("icon_star")
	_goals.add_theme_constant_override("h_separation", 1)
	row.add_child(_goals)
	_clock = _stat(row, "icon_clock", 52)
	_money = _stat(row, "icon_coin", 34)
	_reputation = _stat(row, "icon_heart", 14)
	_clean = _stat(row, "icon_linen_clean", 10)
	_dirty = _stat(row, "icon_linen_dirty", 10)
	_plates = _stat(row, "icon_plate", 10)
	_machines = PixelTheme.label()
	_machines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_machines.clip_text = true
	row.add_child(_machines)
	var menu := PixelTheme.button("Menu", menu_pressed.emit)
	menu.name = "Menu"
	row.add_child(menu)
	var group := ButtonGroup.new()
	var labels: Array[String] = ["II", "×1", "×2", "×4"]
	for i in labels.size():
		var b := PixelTheme.button(labels[i], func() -> void: set_speed(i))
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(18, 0)
		row.add_child(b)
		_speed_buttons.append(b)


func _stat(row: HBoxContainer, icon: String, width: int) -> Label:
	row.add_child(PixelTheme.icon(icon))
	var l := PixelTheme.label()
	l.custom_minimum_size = Vector2(width, 0)
	row.add_child(l)
	return l


func _build_bottom() -> void:
	var back := ColorRect.new()
	back.color = Pal.INK
	back.position = Vector2(0, BOTTOM_Y)
	back.size = Vector2(480, 270 - BOTTOM_Y)
	add_child(back)
	_cards_box = HBoxContainer.new()
	_cards_box.position = Vector2(1, BOTTOM_Y + 1)
	_cards_box.add_theme_constant_override("separation", 1)
	add_child(_cards_box)

	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", PixelTheme.box(Pal.PANEL, Pal.INK, 4, 2))
	info.position = Vector2(280, BOTTOM_Y + 1)
	info.size = Vector2(199, 42)
	add_child(info)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	info.add_child(column)
	_info_title = PixelTheme.label("", Pal.GOLD)
	_info_title.clip_text = true
	column.add_child(_info_title)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(row)
	_info_text = PixelTheme.label()
	_info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_text.max_lines_visible = 3
	_info_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_info_text.size_flags_vertical = Control.SIZE_FILL
	row.add_child(_info_text)
	_refuse = PixelTheme.button("Refuser", refuse_pressed.emit)
	_refuse.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_refuse)


func setup(sim: HotelSim) -> void:
	show_team(sim)
	sim.message.connect(show_message)
	_last_money = sim.money
	_gain_left = 0.0
	_seen.clear()
	for entry: Dictionary in Alerts.list(sim):
		_seen[entry["key"]] = true


## Une carte par employé, à refaire quand l'équipe change.
func show_team(sim: HotelSim) -> void:
	for card in _cards:
		_cards_box.remove_child(card)
		card.queue_free()
	_cards.clear()
	for s in sim.staff:
		var card := StaffCard.new(s, sim.staff.size() > 3)
		card.picked.connect(staff_picked.emit)
		card.train_pressed.connect(train_pressed.emit)
		card.auto_pressed.connect(auto_pressed.emit)
		_cards_box.add_child(card)
		_cards.append(card)


## 0 : pause. 1, 2, 3 : vitesses ×1, ×2, puis ×4 (×20 la nuit).
func set_speed(index: int) -> void:
	GameState.paused = index == 0
	if index > 0:
		GameState.speed = NIGHT_SPEED if index == 3 and GameState.sim.night else SPEEDS[index - 1]


func show_message(text: String, important: bool) -> void:
	# Un message important n'est pas effacé par un message ordinaire.
	if not important and _toast_left > 1.5 and _toast.get_theme_color("font_color") == Pal.GOLD:
		return
	_toast.text = text
	_toast.add_theme_color_override("font_color", Pal.GOLD if important else Pal.PAPER)
	_toast.reset_size()
	_toast.visible = true
	_toast_left = 4.0


func show_zoom(small: bool) -> void:
	_zoom.text = "Agrandir (Z)" if small else "Dézoomer (Z)"
	_zoom.size = Vector2.ZERO
	_zoom.position = Vector2(464 - _zoom.get_combined_minimum_size().x, BOTTOM_Y - 14)


## Notifications : une icône par sorte de chose à faire, avec leur nombre. Une
## nouvelle s'annonce en toutes lettres quelques secondes.
func show_alerts(sim: HotelSim, delta: float) -> void:
	var groups := {}
	var keys := {}
	for entry in Alerts.list(sim):
		groups.get_or_add(entry["kind"], []).append(entry)
		keys[entry["key"]] = true
	for kind: StringName in _alerts:
		if not groups.has(kind):
			_alerts[kind]["row"].visible = false
			_alerts[kind]["left"] = 0.0
	for kind: StringName in groups:
		if not _alerts.has(kind):
			_alerts[kind] = _alert_row(kind)
		var line: Dictionary = _alerts[kind]
		var entries: Array = groups[kind]
		line["entries"] = entries
		line["left"] -= delta
		for entry: Dictionary in entries:
			if not _seen.has(entry["key"]):
				line["left"] = 5.0
				line["key"] = entry["key"]
				line["label"].text = entry["text"]
				line["label"].reset_size()
		if not keys.has(line["key"]):
			# Ce qui était annoncé est réglé.
			line["left"] = 0.0
		var b: Button = line["button"]
		b.icon = Sprites.texture(entries[0]["icon"])
		b.text = str(entries.size()) if entries.size() > 1 else ""
		b.tooltip_text = "\n".join(entries.map(func(e: Dictionary) -> String: return e["text"]))
		line["label"].visible = line["left"] > 0.0
		line["row"].visible = true
	_seen = keys


func _alert_row(kind: StringName) -> Dictionary:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 1)
	var b := PixelTheme.button("", _look.bind(kind))
	b.name = "Alert_%s" % kind
	b.add_theme_stylebox_override("normal", PixelTheme.box(Pal.PAPER, Pal.INK, 2, 1))
	b.add_theme_stylebox_override("hover", PixelTheme.box(Pal.PAPER, Pal.GOLD, 2, 1))
	b.add_theme_stylebox_override("pressed", PixelTheme.box(Pal.GOLD, Pal.INK, 2, 1))
	for color: String in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(color, Pal.INK)
	b.add_theme_constant_override("h_separation", 1)
	row.add_child(b)
	var l := PixelTheme.label("", Pal.GOLD)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_stylebox_override("normal", PixelTheme.box(Pal.INK, Pal.INK, 3, 1))
	row.add_child(l)
	_alerts_box.add_child(row)
	return {"row": row, "button": b, "label": l, "key": "", "left": 0.0, "next": 0, "entries": []}


## D'un clic à l'autre, montre chaque endroit à son tour.
func _look(kind: StringName) -> void:
	var line: Dictionary = _alerts[kind]
	var entries: Array = line["entries"]
	line["next"] = (line["next"] + 1) % entries.size()
	look_pressed.emit(entries[line["next"] - 1]["at"])


## Bouton de la boutique, avec ce qui est en cours et le prochain délai.
func show_shop(sim: HotelSim) -> void:
	var job := sim.works.next()
	_shop.text = "Boutique (B)" + (" : %d en cours, %s" % [sim.works.jobs.size(), job.time_left()] if job != null else "")
	_shop.size = Vector2.ZERO
	_shop.position = Vector2(16, BOTTOM_Y - 14)


func refresh(sim: HotelSim, selected_staff: Staff, selected_guest: Guest, hovered: Variant, delta: float) -> void:
	_toast_left -= delta
	if _toast_left <= 0.0:
		_toast.visible = false
	if _cards.map(func(c: StaffCard) -> Staff: return c.who) != sim.staff:
		show_team(sim)
	show_shop(sim)
	_clock.text = "Jour %d  %s" % [sim.day, HotelSim.clock(sim.minute)]
	_money.text = "%d €" % sim.money
	# L'argent passe au vert un instant quand un client paie.
	if sim.money > _last_money:
		_gain_left = 1.5
	_last_money = sim.money
	_gain_left -= delta
	_money.add_theme_color_override("font_color", Pal.RED if sim.money < 0 else (Pal.GREEN if _gain_left > 0.0 else Pal.PAPER))
	_reputation.text = Rating.note_text(sim.reputation)
	_goals.text = str(sim.rating.stars)
	_clean.text = str(sim.shelf)
	_clean.add_theme_color_override("font_color", Pal.RED if sim.shelf == 0 else Pal.PAPER)
	_dirty.text = str(sim.dirty_bin)
	_plates.text = str(sim.restaurant.plates)
	_machines.text = "Lave : %s  Sèche : %s" % [machine_text(sim.washer), machine_text(sim.dryer)]
	_clock.add_theme_color_override("font_color", Pal.BLUE if sim.night else Pal.PAPER)
	_speed_buttons[3].text = "×20" if sim.night else "×4"
	var active := 0 if GameState.paused else (3 if GameState.speed == NIGHT_SPEED else SPEEDS.find(GameState.speed) + 1)
	for i in _speed_buttons.size():
		_speed_buttons[i].set_pressed_no_signal(i == active)
	for card in _cards:
		card.refresh(card.who == selected_staff)
	_refresh_info(sim, selected_staff, selected_guest, hovered)


static func machine_text(m: Machine) -> String:
	if m.empty():
		return "vide"
	return "%d min" % ceili(m.minutes_left) if m.running() else "prêt !"


func _refresh_info(sim: HotelSim, selected_staff: Staff, selected_guest: Guest, hovered: Variant) -> void:
	_refuse.visible = selected_guest != null and selected_guest.state == Guest.State.LOBBY
	if hovered is Room:
		_room_info(hovered as Room, selected_staff, selected_guest)
	elif hovered is Guest:
		_guest_info(hovered as Guest, hovered == selected_guest, selected_staff)
	elif hovered is Staff:
		var who := hovered as Staff
		_info_title.text = "%s · %s · forme %d %%" % [who.name, Staff.specialty_name(who.specialty), roundi(who.energy)]
		if who.absent:
			_info_text.text = "En formation, retour dans %s." % GameState.sim.works.training(who).time_left()
			return
		_info_text.text = "%s : %s\n%s" % [who.character.title, who.character.description, skills_text(who)]
	elif hovered is Mess:
		_info_title.text = (hovered as Mess).title()
		_info_text.text = "Dégoûte les clients qui passent. Clique : %s nettoie." % selected_staff.name
	elif hovered is Kid:
		var kid := hovered as Kid
		_info_title.text = "Un enfant · %s" % kid.parent.title()
		_info_text.text = "Il %s. Clique : %s l'arrête." % [kid.plan(), selected_staff.name] if kid.stoppable() else "Il retourne voir ses parents."
	elif hovered is HotelCat:
		_cat_info(hovered as HotelCat, selected_staff)
	elif hovered is Incident:
		_info_title.text = (hovered as Incident).data.title
		_info_text.text = "Elle fait peur aux clients du hall. Clique : %s l'attrape." % selected_staff.name
	elif hovered is DiningTable:
		_table_info(hovered as DiningTable, selected_staff)
	elif hovered is StringName:
		_zone_info(hovered as StringName, selected_staff)
	elif selected_guest != null:
		_guest_info(selected_guest, true, selected_staff)
	else:
		_arrivals_info(sim)


func _room_info(room: Room, who: Staff, selected_guest: Guest) -> void:
	_info_title.text = "%d %s · %d pl. · %s · %d €" % [
		room.number, room.type.title, room.type.capacity, stars_text(room.standing()), room.price() + GameState.sim.star_fee()]
	if room.closed:
		var job := GameState.sim.works.on_room(room)
		_info_text.text = "En travaux : %s, encore %s." % [job.upgrade.title.to_lower(), job.time_left()]
		return
	if selected_guest != null:
		_info_text.text = _fit_text(selected_guest, room)
		return
	if room.guest != null and Restaurant.can_be_fed(room.guest) and room.guest.meal_in_room:
		_info_text.text = "%s : room service ! Clique pour envoyer %s%s." % [
			room.guest.title(), who.name, "" if who.plates > 0 or who.has_order(Staff.Task.PLATES) else " (sans assiette en main !)"]
		return
	var request := GameState.sim.requests.of_guest(room.guest) if room.guest != null else null
	if request != null and room.incident == null:
		_info_text.text = "%s : %s" % [room.guest.title(), request.text(GameState.sim.minute)]
		return
	if room.incident != null:
		_info_text.text = "%s ! Clique pour envoyer %s%s.%s" % [
			room.incident.data.title, who.name, "" if who.has_tools or not room.incident.data.needs_tools else " (sans outils !)",
			" Clic droit : reloger." if GameState.sim.can_be_relocated(room.guest) else ""] if room.guest != null else "%s ! Clique pour envoyer %s%s." % [
			room.incident.data.title, who.name, "" if who.has_tools or not room.incident.data.needs_tools else " (sans outils !)"]
		return
	var lines: Array[String] = []
	if room.guest != null:
		lines.append("%s : %s" % ["Occupée" if room.state == Room.State.OCCUPIED else "Promise", room.guest.title()])
	match room.state:
		Room.State.READY:
			lines.append("Prête à recevoir.")
		Room.State.DIRTY:
			lines.append("À faire : envoie %s%s." % [who.name, "" if who.clean_linen > 0 or who.has_order(Staff.Task.TAKE) else " (sans draps en main !)"])
		Room.State.OCCUPIED:
			if room.needs_refresh:
				lines.append("Client sorti : clique pour rafraîchir.")
			else:
				lines.append("Note : %d €. %s" % [room.guest.bill,
					"Encore %d nuit(s)." % room.guest.nights_left if room.guest.nights_left > 0 else "Part ce matin."])
	_info_text.text = "\n".join(lines)


func _fit_text(g: Guest, room: Room) -> String:
	if room.type.capacity < g.type.party_size:
		return "Trop petite pour %d." % g.type.party_size
	if room.guest != null and room.guest != g:
		return "Déjà prise."
	if room.blocked():
		return "Inhabitable : %s." % room.incident.data.title.to_lower()
	if g.state == Guest.State.IN_ROOM:
		return "Clique pour le reloger ici." if room.state == Room.State.READY else "Pas prête."
	var warnings: Array[String] = []
	var sim := GameState.sim
	if g.regular != null and g.regular.wish == Regular.Wish.ROOM:
		warnings.append("C'est sa chambre !" if g.regular.room_number == room.number else "Ce n'est pas sa chambre : la %d." % g.regular.room_number)
	for other in sim.guests:
		if other != g and other.room == null and other.wants(room) and not other.checking_out:
			warnings.append("Promise à %s, qui l'aime." % other.title())
	if room.standing() < g.type.standing:
		warnings.append("Trop modeste pour ce client.")
	if HotelView.noise_conflict(g, room):
		warnings.append("Voisinage bruyant : il y aura des plaintes.")
	if room.state == Room.State.DIRTY:
		warnings.append("Pas encore faite : il devra attendre.")
	if warnings.is_empty():
		warnings.append("Convient très bien.")
	return "Clique pour réserver (%d €/nuit).\n%s" % [g.stay_price(room), " ".join(warnings.slice(0, 2))]


func _guest_info(g: Guest, selected: bool, who: Staff) -> void:
	_info_title.text = "%s · %d pers. · %s · %d n." % [
		g.title(), g.type.party_size, stars_text(g.type.standing), g.nights]
	if g.state == Guest.State.AT_TABLE:
		if g.meal == Guest.Meal.EATING:
			_info_text.text = "Mange tranquillement."
		else:
			_info_text.text = "Attend son %s. Clique pour que %s le serve%s." % [
				"dîner" if g.meal_is_dinner else "petit-déjeuner", who.name, "" if who.plates > 0 or who.has_order(Staff.Task.PLATES) else " (sans assiette en main !)"]
		return
	if g.state == Guest.State.AT_FUN and g.fun_place == &"pool":
		_info_text.text = "Profite de la piscine."
		return
	if g.state == Guest.State.AT_FUN:
		_info_text.text = "Attend un verre. Clique : %s va le servir au comptoir." % who.name if Leisure.waits_for_drink(g) else "Savoure son verre."
		return
	if g.state == Guest.State.IN_ROOM:
		_info_text.text = "%s ! Clique une chambre prête pour le reloger." % g.room.incident.data.title if GameState.sim.can_be_relocated(g) else "Dans sa chambre."
		return
	var request := GameState.sim.requests.of_guest(g)
	if request != null:
		_info_text.text = request.text(GameState.sim.minute)
		return
	if g.checking_out:
		_info_text.text = "Veut régler %d € et partir. Clique pour que %s l'encaisse." % [g.bill, who.name]
		return
	var traits: Array[String] = [g.regular.wish_help() if g.regular != null else "Budget %d €/nuit." % g.type.budget]
	if g.type.noisy:
		traits.append("Bruyant.")
	if g.type.light_sleeper and (g.regular == null or g.regular.wish != Regular.Wish.QUIET):
		traits.append("Sommeil léger.")
	if g.allergic and GameState.sim.cat != null:
		traits.append("Allergique au chat.")
	var hint := "Clique une chambre." if selected else "Clique pour choisir sa chambre."
	if g.room != null:
		if g.room.blocked():
			hint = "La %d est inhabitable. Clique : changer." % g.room.number
		elif g.room.state == Room.State.READY:
			hint = "%d prête : clique, %s donne la clé." % [g.room.number, who.name]
		else:
			hint = "Attend la %d, à faire. Clique : changer." % g.room.number
	_info_text.text = "%s\n%s" % [" ".join(traits), hint]


func _cat_info(cat: HotelCat, who: Staff) -> void:
	_info_title.text = "Le chat de l'hôtel"
	if not cat.fed:
		_info_text.text = "Il a faim et boude. Clique : %s le nourrit." % who.name
	elif cat.in_hall:
		_info_text.text = "Bien nourri : le hall patiente mieux. Attention aux allergiques."
	else:
		_info_text.text = "Bien nourri, au service. Clique pour l'appeler dans le hall."


## Panne liée à une zone cliquable, ou null.
static func zone_incident(zone: StringName) -> Incident:
	return GameState.sim.incidents.in_zone(zone)


func _zone_info(zone: StringName, who: Staff) -> void:
	var incident := zone_incident(zone)
	if incident != null:
		_info_title.text = incident.data.title
		_info_text.text = "Clique : %s s'en occupe%s." % [who.name, " (sans outils !)" if incident.data.needs_tools and not who.has_tools else ""]
		return
	var targets := {&"washer": IncidentData.Target.WASHER, &"dryer": IncidentData.Target.DRYER, &"stove": IncidentData.Target.STOVE}
	if targets.has(zone) and GameState.sim.works.closing(targets[zone]) != null:
		_info_title.text = "En travaux"
		_info_text.text = "Encore %s." % GameState.sim.works.closing(targets[zone]).time_left()
		return
	match zone:
		&"desk":
			_info_title.text = "Accueil"
			_info_text.text = "Clique pour y placer %s. Pour servir quelqu'un, clique le client." % who.name
		&"shelf":
			_info_title.text = "Étagère de draps propres"
			_info_text.text = "Clique : %s en prend jusqu'à deux parures." % who.name
		&"bin":
			_info_title.text = "Bac de linge sale"
			_info_text.text = "Clique : %s y dépose le linge sale porté." % who.name
		&"trash":
			_info_title.text = "Poubelle"
			_info_text.text = "Clique : %s y jette les assiettes portées." % who.name
		&"fuse":
			_info_title.text = "Tableau électrique"
			_info_text.text = "Tout va bien. À cliquer en cas de coupure."
		&"tools":
			_info_title.text = "Caisse à outils"
			_info_text.text = "Il n'y en a qu'une. Clique : %s la %s." % [who.name, "repose" if who.has_tools else "prend"]
		&"pool":
			var dirt := GameState.sim.leisure.pool_dirt
			_info_title.text = "Piscine · eau %s" % ("impossible, fermée" if dirt >= 100.0 else "trouble" if GameState.sim.leisure.murky(GameState.sim) else "claire")
			_info_text.text = "Chaque baignade la salit : %d %%. Clique : %s la traite." % [roundi(dirt), who.name]
		&"bar":
			var thirsty := GameState.sim.leisure.waiting(GameState.sim).size()
			_info_title.text = "Bar"
			_info_text.text = "%d à servir. Clique : %s s'en occupe." % [thirsty, who.name] if thirsty > 0 else "Les clients y viennent de 17 h à 21 h. Il faut les servir."
		&"games":
			var leisure := GameState.sim.leisure
			_info_title.text = "Salle de jeux · %d € sur %d" % [leisure.coins, GameState.sim.rules.coins_max]
			_info_text.text = "Caisse pleine, plus personne ne joue ! Clique : %s la vide." % who.name if leisure.full(GameState.sim) else "Clique : %s relève les pièces." % who.name
		&"no_bar", &"no_games":
			_info_title.text = "Terrain libre"
			_info_text.text = "Place pour %s. Clique pour voir la boutique." % ("un bar" if zone == &"no_bar" else "une salle de jeux")
		&"lot":
			var ruin := GameState.sim.hotel.ruined()
			_info_title.text = "Chambre en ruine" if ruin else "Emplacement libre"
			_info_text.text = "Clique pour la restaurer." if ruin else "Clique pour y construire une chambre."
		&"no_kitchen":
			_info_title.text = "Restaurant fermé"
			_info_text.text = "Cuisine et salle sont à restaurer. Clique pour voir les grands travaux."
		&"stove":
			_info_title.text = "Fourneau"
			_info_text.text = "Clique : %s prépare %d assiettes. Une assiette nourrit un groupe." % [who.name, GameState.sim.rules.plates_per_batch]
		&"pass":
			_info_title.text = "Passe : assiettes prêtes"
			_info_text.text = "Clique : %s en prend jusqu'à deux." % who.name
		&"coffee":
			_info_title.text = "Machine à café"
			_info_text.text = "Clique : %s fait une pause de %d min (+%d de forme). Sous %d, on ralentit." % [who.name, GameState.sim.rules.break_minutes, GameState.sim.rules.break_energy, GameState.sim.rules.tired_below]
		&"washer":
			_info_title.text = "Lave-linge"
			_info_text.text = "Clique : %s lance le linge du bac (4 parures), ou passe le linge lavé au sèche-linge." % who.name
		&"dryer":
			_info_title.text = "Sèche-linge"
			_info_text.text = "Clique : %s range les draps secs sur l'étagère." % who.name


func _table_info(table: DiningTable, who: Staff) -> void:
	_info_title.text = "Table %d" % (table.index + 1)
	if table.dirty:
		_info_text.text = "À débarrasser : clique pour envoyer %s." % who.name
	else:
		_info_text.text = "Libre." if table.guest == null else "Occupée : %s." % table.guest.title()


func _arrivals_info(sim: HotelSim) -> void:
	var expected := sim.expected_guests()
	var broken: Array = sim.incidents.active.map(func(i: Incident) -> String: return i.label())
	_info_title.text = "Réservés : %d%s%s" % [expected.size(),
		" · À régler : %d" % broken.size() if not broken.is_empty() else "",
		" · Critique !" if sim.critic_today else ""]
	if expected.any(func(g: Guest) -> bool: return g.regular != null):
		_info_title.text += " · Habitué !"
	if not broken.is_empty():
		_info_text.text = ", ".join(broken) + "."
		return
	var parts: Array[String] = []
	for g in expected.slice(0, 4):
		var tags: Array[String] = []
		if g.regular != null:
			tags.append(g.regular.wish_tag())
		if g.allergic and sim.cat != null:
			tags.append("allergique")
		parts.append("%s %s%s" % [HotelSim.clock(g.arrival_minute), g.title(), " (%s)" % ", ".join(tags) if not tags.is_empty() else ""])
	_info_text.text = " · ".join(parts) if not parts.is_empty() else ("La nuit est calme. ×20 pour l'accélérer ; elle ralentit s'il se passe quelque chose." if sim.night else ("Plus de réservation. Quelqu'un peut encore venir à l'improviste." if sim.day >= 2 else "Plus personne aujourd'hui."))


static func skills_text(who: Staff) -> String:
	var parts: Array[String] = []
	for i in who.skills.size():
		if who.skills[i] > 0:
			parts.append("%s %d" % [Staff.SKILL_NAMES[i], who.skills[i]])
	return "Sans formation." if parts.is_empty() else "Formation : %s." % ", ".join(parts)


static func stars_text(count: int) -> String:
	return "standing %d/3" % count
