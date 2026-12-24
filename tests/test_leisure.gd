class_name TestLeisure
extends TestCase
## Bar et salle de jeux : chantier, porte, verres, pièces et sauvegarde.


func _with_wings() -> HotelSim:
	var sim := StartedHotel.make(1)
	sim.incidents.planned.clear()
	sim.rating.stars = 3
	sim.money = 2000
	for id: StringName in [&"bar", &"games"]:
		check_eq(sim.shop.buy(sim, _upgrade(sim, id)), "", "commande %s" % id)
	while not sim.works.jobs.is_empty():
		sim.works.step(sim, 60.0)
	return sim


func _upgrade(sim: HotelSim, id: StringName) -> UpgradeData:
	return sim.shop.types.filter(func(u: UpgradeData) -> bool: return u.id == id)[0]


## Un client dans sa chambre, en fin d'après-midi, avec une seule envie.
func _guest_going(sim: HotelSim, place: StringName) -> Guest:
	for other in sim.guests:
		other.meal = Guest.Meal.NONE
		Leisure.forget(other)
		other.bar_minute = -1.0
		other.games_minute = -1.0
	var g: Guest = sim.guests.filter(func(o: Guest) -> bool: return o.room != null)[0]
	g.teleport(g.room.stay_spot())
	g.state = Guest.State.IN_ROOM
	g.checkout_minute = -1.0
	g.out_minute = -1.0
	sim.minute = 18.0 * 60.0
	if place == &"bar":
		g.bar_minute = sim.minute
	else:
		g.games_minute = sim.minute
	return g


func _until(sim: HotelSim, done: Callable, limit: float = 90.0) -> void:
	while not done.call() and limit > 0.0:
		sim.tick(1.0)
		limit -= 1.0


func test_doors_open_when_built() -> void:
	var closed := StartedHotel.make(1).map
	var open := _with_wings().map
	for spot: Vector2i in Leisure.BAR + Leisure.BAR_STAFF + Leisure.GAMES + [Leisure.COINS_SPOT]:
		check(not closed.reachable(HotelMap.ENTRANCE, spot), "fermé sans la pièce : %s" % spot)
		check(open.reachable(HotelMap.ENTRANCE, spot), "on y va par la porte : %s" % spot)


func test_plan_and_furniture_match() -> void:
	for id: StringName in HotelMap.WINGS:
		var inside: Rect2i = HotelMap.WINGS[id]["inside"]
		for y in range(inside.position.y, inside.end.y):
			for x in range(inside.position.x, inside.end.x):
				check(HotelMap.tile_with(Vector2i(x, y), [id]) in ["b", "g", "p", "w"], "sol en %d,%d" % [x, y])
		for item: Dictionary in HotelMap.WINGS[id]["furniture"]:
			check(inside.encloses(item["rect"]), "meuble dans la pièce")


func test_nothing_changes_without_the_rooms() -> void:
	var sim := StartedHotel.make(3)
	while sim.day < 3:
		sim.tick(10.0)
		check(sim.guests.all(func(g: Guest) -> bool: return g.bar_minute < 0.0 and g.fun_place == &""), "personne au bar")
		if sim.day_over:
			sim.start_next_day()


func test_drink_must_be_served() -> void:
	var sim := _with_wings()
	var g := _guest_going(sim, &"bar")
	_until(sim, func() -> bool: return Leisure.waits_for_drink(g))
	check(Leisure.waits_for_drink(g), "il attend au bar")
	check(Alerts.list(sim).any(func(e: Dictionary) -> bool: return e["kind"] == &"drink"), "signalé au joueur")
	var bill := g.bill
	var joy := g.satisfaction
	sim.tick(5.0)
	check_eq(g.bill, bill, "rien sans le joueur")
	check_eq(sim.order(sim.cook(), Staff.Task.DRINK, g), "", "tout le monde peut servir")
	_until(sim, func() -> bool: return sim.cook().work_left > 0.0)
	check(sim.order(sim.receptionist(), Staff.Task.DRINK, g) != "", "une personne suffit")
	_until(sim, func() -> bool: return g.fun_left > 0.0)
	check_eq(g.bill, bill + sim.rules.drink_price * g.type.party_size, "sur sa note")
	check(g.satisfaction > joy, "content")
	_until(sim, func() -> bool: return g.state == Guest.State.IN_ROOM)
	check_eq([g.state, g.fun_place], [Guest.State.IN_ROOM, &""], "retour en chambre")


func test_nobody_at_the_bar() -> void:
	var sim := _with_wings()
	var g := _guest_going(sim, &"bar")
	var joy := g.satisfaction
	_until(sim, func() -> bool: return g.satisfaction < joy)
	check(is_equal_approx(g.satisfaction, joy - sim.rules.drink_penalty), "déçu")
	check(g.notes.has("personne au bar"), "et il le dira")


func test_coins_wait_for_someone() -> void:
	var sim := _with_wings()
	var g := _guest_going(sim, &"games")
	check(sim.order(sim.cook(), Staff.Task.COINS) != "", "rien à relever")
	_until(sim, func() -> bool: return sim.leisure.coins > 0)
	check_eq(sim.leisure.coins, sim.rules.play_price * g.type.party_size, "dans la machine")
	var money := sim.money
	var coins := sim.leisure.coins
	check_eq(sim.order(sim.cook(), Staff.Task.COINS), "", "ordre")
	_until(sim, func() -> bool: return sim.cook().work_left > 0.0)
	check(sim.order(sim.receptionist(), Staff.Task.COINS) != "", "une personne suffit")
	coins = sim.leisure.coins
	money = sim.money
	_until(sim, func() -> bool: return sim.leisure.coins == 0)
	check(sim.money >= money + coins, "en caisse")


func test_full_machines_stop() -> void:
	var sim := _with_wings()
	var g := _guest_going(sim, &"games")
	sim.leisure.coins = sim.rules.coins_max
	sim.tick(30.0)
	check_eq(g.state, Guest.State.IN_ROOM, "il ne joue pas")


func test_night_empties_the_rooms() -> void:
	var sim := _with_wings()
	var g := _guest_going(sim, &"bar")
	_until(sim, func() -> bool: return Leisure.waits_for_drink(g))
	sim.order(sim.cook(), Staff.Task.DRINK, g)
	sim._begin_night()
	check_eq([g.state, g.fun_place, g.bar_minute], [Guest.State.IN_ROOM, &"", -1.0], "au lit")
	check(not sim.cook().has_order(Staff.Task.DRINK, g), "ordre oublié")


func test_saved_in_the_middle_of_a_drink() -> void:
	var sim := _with_wings()
	var g := _guest_going(sim, &"bar")
	_until(sim, func() -> bool: return Leisure.waits_for_drink(g))
	sim.leisure.coins = 12
	var copy := SaveGame.decode(SaveGame.encode(sim))
	check_eq(copy.leisure.coins, 12, "les pièces")
	check(copy.map.reachable(HotelMap.ENTRANCE, Leisure.BAR[0]), "la porte reste ouverte")
	var again := copy.leisure.waiting(copy)
	check_eq(again.size(), 1, "il attend toujours")
	copy.order(copy.cook(), Staff.Task.DRINK, again[0])
	_until(copy, func() -> bool: return again[0].fun_left > 0.0)
	check(again[0].fun_left > 0.0, "et peut être servi")


## Plusieurs jours avec les deux pièces : tout le monde rentre, rien ne se bloque.
func test_long_game_with_both_rooms() -> void:
	var sim := _with_wings()
	var served := 0
	var played := 0
	while sim.day < 6:
		for g in sim.unassigned_guests():
			for room in sim.rooms:
				if sim.assign(g, room) == "":
					break
		for g in sim.guests:
			if sim.can_be_served(g):
				sim.order(sim.receptionist(), Staff.Task.SERVE, g)
		for g in sim.leisure.waiting(sim):
			if sim.order(sim.housekeeper(), Staff.Task.DRINK, g) == "":
				served += 1
		if sim.leisure.coins > 0 and sim.order(sim.cook(), Staff.Task.COINS) == "":
			played += 1
		for room in sim.rooms:
			if room.state == Room.State.DIRTY:
				room.state = Room.State.READY
		var spots := sim.guests.filter(func(g: Guest) -> bool: return g.fun_place != &"").map(func(g: Guest) -> String: return "%s%d" % [g.fun_place, g.fun_spot])
		for spot: String in spots:
			check_eq(spots.count(spot), 1, "une place chacun")
		sim.tick(2.0)
		if sim.day_over:
			sim.start_next_day()
	check(served > 3 and played > 0, "le bar et les jeux servent (%d, %d)" % [served, played])
