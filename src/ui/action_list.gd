class_name ActionList
## Ce qu'on peut faire sur ce qu'on vient de cliquer, pour le petit menu.
## Chaque action : {"id", "text", "reason", "task", "target"}. `reason` dit
## pourquoi elle est grisée ("" : possible). `task` vaut -1 quand l'action ne
## demande pas d'employé (choisir une chambre, refuser un client).


static func for_target(sim: HotelSim, who: Staff, target: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if target is Room:
		_room(out, sim, who, target as Room)
	elif target is Guest:
		_guest(out, sim, who, target as Guest)
	elif target is Incident:
		_repair(out, sim, who, target as Incident)
	elif target is DiningTable:
		if (target as DiningTable).dirty:
			_order(out, sim, who, &"clear", "Débarrasser la table", Staff.Task.CLEAR, target as DiningTable)
	elif target is Mess:
		_order(out, sim, who, &"mop", "Nettoyer : %s" % (target as Mess).title().to_lower(), Staff.Task.MOP, target as Mess)
	elif target is Kid:
		_order(out, sim, who, &"kid", "L'arrêter", Staff.Task.KID, target as Kid)
	elif target is HotelCat:
		_order(out, sim, who, &"cat", "Nourrir le chat · %d €" % sim.rules.cat_food, Staff.Task.CAT, sim.cat)
		_add(out, &"movecat", "Envoyer le chat au service" if sim.cat.in_hall else "Appeler le chat dans le hall", "", -1, sim.cat)
	elif target is Staff:
		_training(out, sim, target as Staff)
	elif target is StringName:
		_zone(out, sim, who, target as StringName)
	return out


## Message quand il n'y a rien à faire ici.
static func nothing(target: Variant) -> String:
	if target is Room:
		if (target as Room).closed:
			return "La %d est en travaux." % (target as Room).number
		return "Rien à faire dans cette chambre."
	if target is Guest:
		return "Ce client n'a besoin de rien pour l'instant."
	if target is DiningTable:
		return "Cette table n'est pas à débarrasser."
	if target is StringName and target == &"bar":
		return "Personne à servir. On vient au bar de 17 h à 21 h."
	if target is StringName and target == &"pool":
		return "L'eau est claire. On se baigne de 9 h 30 à 19 h."
	if target is StringName and target == &"games":
		return "Les machines sont vides. On vient jouer de 14 h à 21 h."
	return "Le courant marche très bien." if target is StringName and target == &"fuse" else "Rien à faire ici."


static func title(who: Staff, target: Variant) -> String:
	if target is Staff:
		var rules := GameState.sim.rules
		return "Former %s : %d €, %d h d'absence" % [who.name, rules.training_price, rules.training_hours]
	if target is Room:
		return "%s · chambre %d" % [who.name, (target as Room).number]
	if target is HotelCat:
		return "%s · le chat" % who.name
	if target is Kid:
		return "%s · un enfant" % who.name
	if target is Guest:
		return "%s · %s" % [who.name, (target as Guest).title()]
	if target is DiningTable:
		return "%s · table %d" % [who.name, (target as DiningTable).index + 1]
	return who.name


# --- Par endroit ------------------------------------------------------------------

static func _room(out: Array[Dictionary], sim: HotelSim, who: Staff, room: Room) -> void:
	var g := room.guest
	if g != null:
		_request(out, sim, who, g)
	if g != null and g.meal_in_room and Restaurant.can_be_fed(g):
		_order(out, sim, who, &"feed", "Servir le room service", Staff.Task.FEED, g)
	if room.incident != null:
		_repair(out, sim, who, room.incident)
		if g != null and sim.can_be_relocated(g):
			_add(out, &"choose", "Reloger le client", "", -1, g)
	if room.can_be_cleaned() and not room.closed:
		_order(out, sim, who, &"clean", "Faire la chambre" if room.state == Room.State.DIRTY else "Rafraîchir la chambre", Staff.Task.CLEAN, room)


static func _request(out: Array[Dictionary], sim: HotelSim, who: Staff, g: Guest) -> void:
	var r := sim.requests.of_guest(g)
	if r != null:
		_order(out, sim, who, &"request", r.action(), r.task(), r)


static func _guest(out: Array[Dictionary], sim: HotelSim, who: Staff, g: Guest) -> void:
	_request(out, sim, who, g)
	if Restaurant.can_be_fed(g):
		_order(out, sim, who, &"feed", "Servir une assiette", Staff.Task.FEED, g)
	if Leisure.waits_for_drink(g):
		_drink(out, sim, who, g)
	if g.state != Guest.State.LOBBY:
		return
	if g.checking_out:
		_order(out, sim, who, &"serve", "Encaisser %d €" % g.bill, Staff.Task.SERVE, g)
		return
	if g.room != null:
		_order(out, sim, who, &"serve", "Remettre la clé de la %d" % g.room.number, Staff.Task.SERVE, g)
	_add(out, &"choose", "Choisir sa chambre" if g.room == null else "Changer de chambre", "", -1, g)
	_add(out, &"refuse", "Refuser ce client", "", -1, g)


static func _training(out: Array[Dictionary], sim: HotelSim, who: Staff) -> void:
	for skill in Staff.SKILL_NAMES.size():
		var reason := sim.team.train_refusal(sim, who, skill as Staff.Skill).to_lower()
		_add(out, StringName("train%d" % skill), "%s · niveau %d sur %d" % [Staff.SKILL_NAMES[skill], who.skills[skill], sim.rules.training_max], reason, -1, who)


static func _drink(out: Array[Dictionary], sim: HotelSim, who: Staff, g: Guest) -> void:
	_order(out, sim, who, StringName("drink%d" % g.fun_spot), "Servir à boire : %s · +%d €" % [g.title(), Leisure.drink_price(sim.rules, g)], Staff.Task.DRINK, g)


static func _zone(out: Array[Dictionary], sim: HotelSim, who: Staff, zone: StringName) -> void:
	var incident := sim.incidents.in_zone(zone)
	if incident != null:
		_repair(out, sim, who, incident)
	match zone:
		&"desk": _order(out, sim, who, zone, "Se placer à l'accueil", Staff.Task.DESK)
		&"shelf": _order(out, sim, who, zone, "Prendre des draps propres", Staff.Task.TAKE)
		&"bin": _order(out, sim, who, zone, "Déposer le linge sale", Staff.Task.DROP)
		&"washer": _order(out, sim, who, zone, "Passer le linge au sèche-linge" if sim.washer.load_count > 0 else "Lancer une lessive · %d €" % sim.rules.wash_cost, Staff.Task.WASHER)
		&"dryer": _order(out, sim, who, zone, "Ranger les draps secs", Staff.Task.DRYER)
		&"stove": _order(out, sim, who, zone, "Cuisiner %d assiettes · %d €" % [sim.rules.plates_per_batch, sim.rules.plates_per_batch * sim.rules.plate_cost], Staff.Task.COOK)
		&"pass": _order(out, sim, who, zone, "Prendre des assiettes", Staff.Task.PLATES)
		&"tools": _order(out, sim, who, zone, "Reposer les outils" if who.has_tools else "Prendre les outils", Staff.Task.TOOLS)
		&"coffee": _order(out, sim, who, zone, "Faire une pause café", Staff.Task.BREAK)
		&"pool":
			if sim.leisure.pool_dirt > 0.0:
				_order(out, sim, who, zone, "Traiter l'eau · %d €" % sim.rules.pool_cost, Staff.Task.POOL)
		&"bar":
			for g in sim.leisure.waiting(sim):
				_drink(out, sim, who, g)
		&"games":
			if sim.leisure.coins > 0:
				_order(out, sim, who, &"coins", "Relever les pièces · +%d €" % sim.leisure.coins, Staff.Task.COINS)
		&"trash":
			_order(out, sim, who, zone, "Jeter les assiettes", Staff.Task.TRASH)
			if who.dirty_linen > 0:
				_add(out, &"linen", "Jeter le linge sale", "il se lave : bac près des draps", -1, null)


static func _repair(out: Array[Dictionary], sim: HotelSim, who: Staff, incident: Incident) -> void:
	_order(out, sim, who, &"repair", ("Réparer : %s" if incident.data.needs_tools else "S'en occuper : %s") % incident.data.title.to_lower() + (" · %d €" % incident.data.cost if incident.data.cost > 0 else ""), Staff.Task.REPAIR, incident)


# --- Possible ou grisé --------------------------------------------------------------

static func _add(out: Array[Dictionary], id: StringName, text: String, reason: String, task: int, target: RefCounted) -> void:
	out.append({"id": id, "text": text, "reason": reason, "task": task, "target": target})


static func _order(out: Array[Dictionary], sim: HotelSim, who: Staff, id: StringName, text: String, task: Staff.Task, target: RefCounted = null) -> void:
	var reason := ""
	if who.absent:
		reason = "en formation"
	elif task == Staff.Task.SERVE and not sim.can_be_served(target as Guest):
		reason = "chambre pas prête"
	else:
		reason = _missing(sim, who, task, target)
		if reason != "" and who.auto:
			# Autonome : va chercher seul ce qui lui manque.
			var first := Initiative.needs(sim, who, task, target)
			if not first.is_empty() and Initiative.can_prepare(sim, who, first, true):
				reason = ""
		if reason == "":
			reason = sim.order_refusal(who, task, target)
	var before := sim.replaced(who, task, target)
	if before != null and reason == "":
		text += " (au lieu de %s)" % before.name
	_add(out, id, text, reason, task, target)


## Ce qui ferait échouer l'ordre une fois sur place, en comptant ce que les
## ordres déjà en file vont apporter.
static func _missing(sim: HotelSim, who: Staff, task: Staff.Task, target: RefCounted) -> String:
	var kept := sim.kept_orders(who)
	var queued := func(t: Staff.Task) -> int:
		return kept.filter(func(o: Dictionary) -> bool: return o["task"] == t).size()
	var rules := sim.rules
	# Avec d'autres ordres avant, la situation aura changé : on laisse essayer.
	var now := kept.is_empty()
	match task:
		Staff.Task.CLEAN:
			if who.clean_linen + queued.call(Staff.Task.TAKE) * rules.carry_clean - queued.call(Staff.Task.CLEAN) <= 0:
				return "prends d'abord des draps"
			if who.dirty_linen + queued.call(Staff.Task.CLEAN) >= rules.carry_dirty and queued.call(Staff.Task.DROP) == 0:
				return "dépose d'abord le linge sale"
		Staff.Task.TAKE:
			if now and who.clean_linen >= rules.carry_clean:
				return "mains pleines"
			if now and sim.shelf == 0:
				return "étagère vide"
		Staff.Task.DROP:
			if who.dirty_linen + queued.call(Staff.Task.CLEAN) == 0:
				return "rien à déposer"
		Staff.Task.FEED:
			if who.plates + queued.call(Staff.Task.PLATES) * rules.carry_plates - queued.call(Staff.Task.FEED) <= 0:
				return "prends d'abord une assiette"
		Staff.Task.PLATES:
			if now and who.dirty_linen > 0:
				return "dépose d'abord le linge sale"
			if now and who.plates >= rules.carry_plates:
				return "mains pleines"
			if now and sim.restaurant.plates == 0:
				return "rien de prêt, cuisine d'abord"
		Staff.Task.TRASH:
			if who.plates + queued.call(Staff.Task.PLATES) == 0:
				return "rien à jeter"
		Staff.Task.REPAIR:
			if (target as Incident).data.needs_tools and not who.has_tools and queued.call(Staff.Task.TOOLS) == 0:
				return "prends d'abord les outils"
		Staff.Task.TOOLS:
			if not who.has_tools and not sim.tools_available():
				return "quelqu'un les a déjà"
		Staff.Task.COOK:
			if now and sim.out_of_order(IncidentData.Target.STOVE) != "":
				return "ne marche pas"
			if now and sim.restaurant.plates + rules.plates_per_batch > rules.pass_capacity:
				return "le passe est plein"
		Staff.Task.WASHER:
			if now and sim.out_of_order(IncidentData.Target.WASHER) != "":
				return "ne marche pas"
			if now and sim.washer.minutes_left > HotelSim.MACHINE_WAIT:
				return "tourne encore"
			if now and sim.washer.empty() and sim.dirty_bin == 0:
				return "bac de linge vide"
			if now and sim.washer.done() and not sim.dryer.empty():
				return "sèche-linge plein"
		Staff.Task.DRYER:
			if now and sim.out_of_order(IncidentData.Target.DRYER) != "":
				return "ne marche pas"
			if now and sim.dryer.empty():
				return "sèche-linge vide"
			if now and sim.dryer.minutes_left > HotelSim.MACHINE_WAIT:
				return "tourne encore"
		Staff.Task.BREAK:
			if who.energy > Staff.ENERGY_MAX - 5.0:
				return "en pleine forme"
	return ""
