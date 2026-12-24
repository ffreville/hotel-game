class_name Alerts
## Ce qui attend en ce moment, où que ce soit dans l'hôtel, et dont personne
## ne s'occupe encore.
## Chaque alerte : {"kind", "key", "icon", "text", "at"}. `kind` les regroupe,
## `key` reconnaît une alerte déjà vue, `at` est sa case sur la carte.


static func list(sim: HotelSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in sim.incidents.active:
		if not _taken(sim, Staff.Task.REPAIR, i):
			_add(out, &"incident", i, i.data.icon, i.data.title if i.room == null else "%d : %s" % [i.room.number, i.data.title.to_lower()], _incident_cell(i))
	for g in sim.unassigned_guests():
		_add(out, &"room", g, "icon_question", "%s : une chambre ?" % g.title(), g.pos)
	for g in sim.guests:
		if sim.can_be_served(g):
			if _taken(sim, Staff.Task.SERVE, g):
				continue
			_add(out, &"checkout" if g.checking_out else &"key", g, "icon_coin" if g.checking_out else "icon_bell",
				("%s : veut payer" if g.checking_out else "%s : attend sa clé") % g.title(), g.pos)
		elif Restaurant.can_be_fed(g):
			if _taken(sim, Staff.Task.FEED, g):
				continue
			_add(out, &"meal", g, "icon_plate", "%d : room service" % g.room.number if g.meal_in_room else "%s : a faim" % g.title(), g.pos)
		elif Leisure.waits_for_drink(g) and not _taken(sim, Staff.Task.DRINK, g):
			_add(out, &"drink", g, "icon_drink", "%s : attend un verre" % g.title(), g.pos)
	for r in sim.requests.active:
		if r.open(sim.minute) and not _taken(sim, r.task(), r):
			_add(out, &"request", r, r.icon(), "%s : une demande" % r.guest.title(), Vector2(r.guest.room.stay_spot()) if r.guest.room != null else r.guest.pos)
	if sim.leisure.full(sim) and not _taken(sim, Staff.Task.COINS, null):
		_add(out, &"coins", sim.leisure, "icon_games", "Machines pleines", Leisure.COINS_SPOT)
	if sim.washer.done() and not _taken(sim, Staff.Task.WASHER, null):
		_add(out, &"linen", sim.washer, "icon_linen_clean", "Lavage terminé", HotelMap.WASHER_SPOT)
	if sim.dryer.done() and not _taken(sim, Staff.Task.DRYER, null):
		_add(out, &"linen", sim.dryer, "icon_linen_clean", "Séchage terminé", HotelMap.DRYER_SPOT)
	for room in sim.rooms:
		if room.can_be_cleaned() and not room.blocked() and not _taken(sim, Staff.Task.CLEAN, room):
			_add(out, &"clean", room, "icon_broom", "%d : ménage à faire" % room.number, room.work_spot())
	for kid in sim.kids.active:
		if kid.stoppable() and not _taken(sim, Staff.Task.KID, kid):
			_add(out, &"kid", kid, "icon_kid", "Un enfant %s !" % kid.plan(), kid.pos)
	if sim.leisure.murky(sim) and not _taken(sim, Staff.Task.POOL, null):
		_add(out, &"pool", sim.leisure, "icon_pool", "Eau à traiter", HotelMap.POOL_SPOT)
	for mess in sim.filth.active:
		if not _taken(sim, Staff.Task.MOP, mess):
			_add(out, &"mess", mess, "icon_mop", mess.title(), mess.cell)
	return out


static func _taken(sim: HotelSim, task: Staff.Task, target: RefCounted) -> bool:
	return sim.staff.any(func(s: Staff) -> bool: return s.has_order(task, target))


static func _add(out: Array[Dictionary], kind: StringName, who: RefCounted, icon: String, text: String, at: Vector2) -> void:
	out.append({"kind": kind, "key": "%s%d" % [kind, who.get_instance_id()], "icon": icon, "text": text, "at": at})


static func _incident_cell(i: Incident) -> Vector2:
	return i.pos if i.data.target == IncidentData.Target.LOBBY else Vector2(i.spot())
