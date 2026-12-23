extends SceneTree
## Équilibrage par simulation de masse : fait jouer des parties entières à
## plusieurs bots sur les vraies données et affiche des moyennes.
##
##   tools/balance.sh [parties]      (un processus par bot, en parallèle)
##   godot --headless --path . --script res://tools/balance.gd -- [parties] [bot]

const DECISION_STEP: float = 2.0


func _initialize() -> void:
	var games := 60
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and args[0].is_valid_int():
		games = args[0].to_int()
	var bots: Dictionary = {
		"passif": _bot_passive,
		"sans lessive": _bot_no_laundry,
		"chambres au hasard": _bot_random_rooms,
		"sans cuisine": _bot_no_kitchen,
		"sans réparer": _bot_no_repairs,
		"soigneux": _bot_careful,
		"investisseur": _bot_careful,
		"tout acheter": _bot_careful,
		"bâtisseur": _bot_careful,
		"soigneux à deux": _bot_team,
	}
	if args.size() > 1:
		bots = {args[1]: bots.get(args[1], _bot_careful)}
	print("%-20s %8s %8s %8s %8s %8s %8s %8s %8s %8s %8s" % ["bot", "argent", "étoiles", "réput.", "perdus", "avis", "bruit", "repas", "ratés", "réglés", "investi"])
	for bot_name: String in bots:
		var sum := {"money": 0.0, "stars": 0.0, "rep": 0.0, "lost": 0.0, "reviews": 0.0, "noise": 0.0, "meals": 0.0, "missed": 0.0, "fixed": 0.0, "broken": 0.0}
		for seed_value in games:
			var sim := Catalog.new_sim(seed_value + 1)
			while not sim.finished:
				(bots[bot_name] as Callable).call(sim)
				sim.tick(DECISION_STEP)
				if sim.day_over:
					sum["noise"] += sim.today["noise"]
					sum["meals"] += sim.today["meals"]
					sum["missed"] += sim.today["meals_missed"]
					sum["fixed"] += sim.today["fixed"]
					_shop(sim, bot_name)
					sim.start_next_day()
			sum["broken"] += sim.shop.spent
			sum["money"] += sim.money
			sum["stars"] += sim.average_stars()
			sum["rep"] += sim.reputation
			sum["lost"] += sim.totals["lost"]
			sum["reviews"] += sim.totals["reviews"]
			sim.dispose()
		var n := float(games)
		print("%-20s %8.0f %8.2f %8.2f %8.1f %8.1f %8.1f %8.1f %8.1f %8.1f %8.1f" % [
			bot_name, sum["money"] / n, sum["stars"] / n, sum["rep"] / n,
			sum["lost"] / n, sum["reviews"] / n, sum["noise"] / n, sum["meals"] / n, sum["missed"] / n, sum["fixed"] / n, sum["broken"] / n])
	quit(0)


# --- Bots -----------------------------------------------------------------------

func _bot_passive(_sim: HotelSim) -> void:
	pass


func _bot_no_laundry(sim: HotelSim) -> void:
	_serve(sim)
	_assign(sim, true)
	_clean(sim, sim.housekeeper())


func _bot_random_rooms(sim: HotelSim) -> void:
	_serve(sim)
	_assign(sim, false)
	_repair(sim, sim.housekeeper())
	_kitchen(sim, sim.cook())
	_laundry(sim, sim.housekeeper())
	_clean(sim, sim.housekeeper())


func _bot_careful(sim: HotelSim) -> void:
	_bot_no_kitchen(sim)
	_kitchen(sim, sim.cook())


## Joue bien, mais laisse toutes les pannes en l'état.
func _bot_no_repairs(sim: HotelSim) -> void:
	_serve(sim)
	_assign(sim, true)
	_laundry(sim, sim.housekeeper())
	_clean(sim, sim.housekeeper())
	_kitchen(sim, sim.cook())


func _bot_no_kitchen(sim: HotelSim) -> void:
	_serve(sim)
	_relocate(sim)
	_assign(sim, true)
	_repair(sim, sim.housekeeper())
	_laundry(sim, sim.housekeeper())
	_clean(sim, sim.housekeeper())


## La réception aide quand le hall est vide.
func _bot_team(sim: HotelSim) -> void:
	_bot_careful(sim)
	var quiet := sim.minute > 10.6 * 60.0 and sim.minute < 13.0 * 60.0
	if quiet:
		_clean(sim, sim.receptionist())


## Camille sert les clients dès que c'est possible.
func _serve(sim: HotelSim) -> void:
	for g in sim.guests:
		if sim.can_be_served(g):
			sim.order(sim.receptionist(), Staff.Task.SERVE, g)


## Noé cuisine un peu d'avance, sert, puis débarrasse.
func _kitchen(sim: HotelSim, who: Staff) -> void:
	if not who.queue.is_empty():
		return
	var hungry := sim.guests.filter(Restaurant.can_be_fed)
	hungry.sort_custom(func(a: Guest, b: Guest) -> bool: return a.meal_waited > b.meal_waited)
	if who.plates > 0 and not hungry.is_empty():
		sim.order(who, Staff.Task.FEED, hungry[0])
		return
	var soon := sim.guests.filter(func(g: Guest) -> bool:
		return g.meal == Guest.Meal.WAITING or (g.meal == Guest.Meal.PLANNED and g.meal_minute < sim.minute + 30.0)).size()
	if who.plates == 0 and sim.restaurant.plates > 0 and not hungry.is_empty():
		sim.order(who, Staff.Task.PLATES)
	elif sim.restaurant.plates + who.plates < soon and sim.incidents.out_of_order(IncidentData.Target.STOVE) == "":
		sim.order(who, Staff.Task.COOK)
	else:
		for table in sim.restaurant.tables:
			if table.dirty:
				sim.order(who, Staff.Task.CLEAR, table)
				return


## Prend les outils s'il le faut, règle le problème, puis repose la caisse.
func _repair(sim: HotelSim, who: Staff) -> void:
	if not who.queue.is_empty():
		return
	if sim.incidents.active.is_empty():
		if who.has_tools:
			sim.order(who, Staff.Task.TOOLS)
		return
	var urgent := sim.incidents.active.duplicate()
	urgent.sort_custom(func(a: Incident, b: Incident) -> bool: return a.data.drain > b.data.drain)
	if urgent[0].data.needs_tools and not who.has_tools:
		sim.order(who, Staff.Task.TOOLS)
	sim.order(who, Staff.Task.REPAIR, urgent[0])


## Reloge les clients d'une chambre inhabitable si une autre est prête.
func _relocate(sim: HotelSim) -> void:
	for g in sim.guests:
		if sim.can_be_relocated(g) and g.room.blocked():
			for room in sim.rooms:
				if room.standing() >= mini(g.type.standing, g.room.standing()) and sim.relocate(g, room) == "":
					break


## Achats du soir. L'investisseur vise ce qui se rembourse avant la fin ;
## l'acheteur compulsif vide la caisse, même la veille du dernier jour.
func _shop(sim: HotelSim, bot_name: String) -> void:
	# "achat:bath" n'achète que cette amélioration, pour mesurer son effet seul.
	if bot_name.begins_with("achat:"):
		for upgrade in sim.shop.types:
			if upgrade.id == StringName(bot_name.get_slice(":", 1)) and sim.day <= 3:
				for room: Room in (sim.rooms if upgrade.per_room else [null]):
					sim.shop.buy(sim, upgrade, room)
		return
	# "chantier:double" ne construit que ce type de chambre.
	if bot_name == "bâtisseur" or bot_name.begins_with("chantier:"):
		var wanted := bot_name.get_slice(":", 1)
		for lot in range(Room.PER_FLOOR, Room.LOTS):
			for type in sim.shop.buildable:
				if sim.day <= 3 and (String(type.id) == wanted or bot_name == "bâtisseur" and type.id == [&"suite", &"family", &"double"][lot % 3]):
					sim.shop.build(sim, lot, type)
		return
	if bot_name != "investisseur" and bot_name != "tout acheter":
		return
	var smart := bot_name == "investisseur"
	for id: StringName in [&"linen", &"bath", &"bed", &"stove", &"machines", &"walls"]:
		for upgrade in sim.shop.types:
			if upgrade.id != id:
				continue
			if smart and (sim.day > 3 or id in [&"stove", &"machines", &"walls"]):
				continue
			for room: Room in (sim.rooms if upgrade.per_room else [null]):
				sim.shop.buy(sim, upgrade, room)


func _assign(sim: HotelSim, careful: bool) -> void:
	for g in sim.unassigned_guests():
		var best: Room = null
		var best_score := -INF
		for room in sim.rooms:
			if room.guest != null or room.blocked() or room.type.capacity < g.type.party_size:
				continue
			var score := _fit(sim, g, room) if careful else 0.0
			if score > best_score:
				best_score = score
				best = room
		if best != null:
			sim.assign(g, best)


func _fit(sim: HotelSim, g: Guest, room: Room) -> float:
	var score := float(g.stay_price(room))
	score -= 60.0 * maxi(0, g.type.standing - room.standing())
	score -= 25.0 * (room.type.capacity - g.type.party_size)
	score -= 20.0 if room.state == Room.State.DIRTY else 0.0
	for other in sim.rooms:
		if other.guest != null and room.hears(other):
			if (other.guest.type.noisy and g.type.light_sleeper) or (g.type.noisy and other.guest.type.light_sleeper):
				score -= 50.0
	return score


func _laundry(sim: HotelSim, who: Staff) -> void:
	if not who.queue.is_empty():
		return
	var washer_ok := sim.incidents.out_of_order(IncidentData.Target.WASHER) == ""
	var dryer_ok := sim.incidents.out_of_order(IncidentData.Target.DRYER) == ""
	if dryer_ok and sim.dryer.done():
		sim.order(who, Staff.Task.DRYER)
	elif not washer_ok:
		return
	elif sim.dryer.empty() and sim.washer.done():
		sim.order(who, Staff.Task.WASHER)
	elif sim.washer.empty() and sim.dirty_bin >= 2:
		sim.order(who, Staff.Task.WASHER)


func _clean(sim: HotelSim, who: Staff) -> void:
	if not who.queue.is_empty():
		return
	var work := sim.rooms.any(func(r: Room) -> bool: return r.can_be_cleaned() and not r.blocked())
	if who.dirty_linen >= sim.rules.carry_dirty or (who.dirty_linen > 0 and (who.clean_linen == 0 or not work)):
		sim.order(who, Staff.Task.DROP)
		return
	if who.clean_linen == 0:
		if work and sim.shelf > 0:
			sim.order(who, Staff.Task.TAKE)
		return
	# D'abord les chambres promises, puis les vides, puis les séjours.
	var best: Room = null
	var best_rank := 99
	for room in sim.rooms:
		if not room.can_be_cleaned() or room.blocked() or sim.staff.any(func(s: Staff) -> bool: return s.has_order(Staff.Task.CLEAN, room)):
			continue
		var rank := 0 if room.guest != null and room.state == Room.State.DIRTY else (1 if room.state == Room.State.DIRTY else 2)
		if rank < best_rank:
			best_rank = rank
			best = room
	if best != null:
		sim.order(who, Staff.Task.CLEAN, best)
