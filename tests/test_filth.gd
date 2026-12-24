extends TestCase
## Saletés au sol : qui les laisse, qui elles dégoûtent, comment on nettoie.


func _day(sim: HotelSim) -> void:
	while not sim.day_over:
		sim.tick(5.0)
		for g in sim.unassigned_guests():
			for room in sim.rooms:
				if g.room == null:
					sim.assign(g, room)


func test_rare_in_the_classic_frequent_in_the_city() -> void:
	var dropped := {}
	for hotel: HotelData in [Catalog.CLASSIC, Catalog.CITY]:
		dropped[hotel] = 0
		for seed_value in 10:
			var sim := Catalog.new_sim(seed_value + 1, hotel)
			_day(sim)
			if hotel == Catalog.CLASSIC:
				check(sim.filth.active.is_empty(), "rien le premier jour du classique")
			for day in 2:
				sim.start_next_day()
				_day(sim)
			for mess in sim.filth.active:
				check(HotelMap.tile_with(mess.cell, []) in Filth.PLACES and not sim.map.blocked(mess.cell), "sur un sol qu'on peut atteindre")
			check(sim.filth.active.size() <= sim.rules.mess_max, "jamais trop")
			dropped[hotel] += sim.filth.active.size()
			sim.dispose()
	check(dropped[Catalog.CLASSIC] > 0, "le classique en a parfois")
	check(dropped[Catalog.CITY] > dropped[Catalog.CLASSIC] * 3, "Crassebourg bien plus : %s" % [dropped.values()])


func test_disgusts_each_guest_once() -> void:
	var sim := StartedHotel.make(1)
	var g := Guest.new(sim.guest_types[0])
	sim.filth.drop(sim, Mess.Kind.VOMIT, Vector2i(10, 6))
	g.teleport(Vector2i(8, 6))
	g.path = sim.map.path(g.pos, Vector2i(14, 6))
	var before := g.satisfaction
	while g.moving():
		sim.filth.walk(sim, g)
		g.advance(0.5)
	check_eq(g.satisfaction, before - sim.rules.mess_penalty, "une fois par saleté")
	g.path = sim.map.path(g.pos, Vector2i(8, 6))
	while g.moving():
		sim.filth.walk(sim, g)
		g.advance(0.5)
	check_eq(g.satisfaction, before - sim.rules.mess_penalty, "même en repassant")
	sim.dispose()


func test_cleaning() -> void:
	var sim := StartedHotel.make(1)
	var lou := sim.housekeeper()
	var mess := sim.filth.drop(sim, Mess.Kind.MUD, Vector2i(10, 6))
	check(Alerts.list(sim).any(func(a: Dictionary) -> bool: return a["kind"] == &"mess"), "signalée")
	check_eq(sim.order(lou, Staff.Task.MOP, mess), "", "on y va")
	check(not Alerts.list(sim).any(func(a: Dictionary) -> bool: return a["kind"] == &"mess"), "plus signalée")
	check(sim.order_refusal(lou, Staff.Task.MOP, mess) != "", "un seul ordre")
	for i in 60:
		sim.tick(1.0)
	check(sim.filth.active.is_empty() and sim.record("mopped") == 1, "propre")
	check(sim.order_refusal(lou, Staff.Task.MOP, mess) != "", "plus rien à faire")
	sim.dispose()


func test_autonomous_staff_clean() -> void:
	var sim := StartedHotel.make(1)
	sim.guests.clear()
	sim.incidents.planned.clear()
	for room in sim.rooms:
		room.guest = null
		room.state = Room.State.READY
	sim.set_auto(sim.housekeeper(), true)
	sim.filth.drop(sim, Mess.Kind.TRASH, Vector2i(12, 6))
	for i in 40:
		sim.tick(1.0)
	check(sim.filth.active.is_empty(), "sans qu'on le demande")
	sim.dispose()


func test_equipment() -> void:
	var sim := Catalog.new_sim(1, Catalog.CITY)
	var chance := sim.rules.mess_chance
	for upgrade in sim.hotel.restorations:
		sim.shop.install(sim, upgrade)
	check(is_equal_approx(sim.rules.mess_chance, chance * 0.5625) and is_equal_approx(sim.rules.mop_time, 0.5), "moins de saletés, plus vite nettoyées")
	check(is_equal_approx(Catalog.CITY.rules.mess_chance, chance), "le fichier partagé ne bouge pas")
	sim.dispose()


func test_goal_and_unlock() -> void:
	var known := Achievements.new()
	var inn := Catalog.new_sim(1, Catalog.INN)
	inn.rating.stars = 5
	check(known.progress_in(inn).is_empty(), "les étoiles de l'auberge ne suffisent pas")
	inn.add_record("restored")
	check_eq(known.progress_in(inn), [Catalog.CITY] as Array[HotelData], "restaurée : Crassebourg s'ouvre")
	check(known.progress_in(inn).is_empty(), "une fois")
	inn.dispose()
	var city := Catalog.new_sim(1, Catalog.CITY)
	city.records["mopped"] = city.hotel.clean_goal - 1
	city.records["clean_nights"] = city.hotel.clean_nights - 1
	city.rating.stars = city.hotel.goal_stars
	city.filth.evening(city)
	check(not city.celebrate, "il reste une saleté à nettoyer")
	city.filth.clean(city, city.filth.drop(city, Mess.Kind.PEE, Vector2i(10, 6)))
	check(city.celebrate, "but atteint")
	city.dispose()


func test_dirty_evenings_do_not_count() -> void:
	var sim := Catalog.new_sim(1, Catalog.CITY)
	sim.filth.active.clear()
	sim.filth.drop(sim, Mess.Kind.PEE, Vector2i(10, 6))
	sim.filth.evening(sim)
	check_eq(sim.record("clean_nights"), 1, "une trace passe")
	sim.filth.drop(sim, Mess.Kind.PEE, Vector2i(12, 6))
	sim.filth.evening(sim)
	check_eq(sim.record("clean_nights"), 1, "deux, non")
	sim.dispose()


func test_saved() -> void:
	var sim := Catalog.new_sim(3, Catalog.CITY)
	_day(sim)
	sim.start_next_day()
	for i in 200:
		sim.tick(3.0)
	var back := SaveGame.decode(bytes_to_var(var_to_bytes(SaveGame.encode(sim))))
	var where := func(s: HotelSim) -> Array: return s.filth.active.map(func(m: Mess) -> Array: return [m.kind, m.cell, m.seen.size()])
	check(not sim.filth.active.is_empty(), "il y en a")
	check_eq(where.call(back), where.call(sim), "mêmes saletés")
	for i in 60:
		sim.tick(3.0)
		back.tick(3.0)
	check_eq(where.call(back), where.call(sim), "et la même suite")
	back.dispose()
	sim.dispose()
