extends TestCase
## Resort : piscine, familles, et bêtises d'enfants.


func _resort() -> HotelSim:
	var sim := Catalog.new_sim(1, Catalog.RESORT)
	sim.guests.clear()
	sim.incidents.planned.clear()
	sim.rules.kid_chance = 0.0
	return sim


func _family(sim: HotelSim, room: int = 1) -> Guest:
	var type: GuestTypeData = sim.guest_types.filter(func(t: GuestTypeData) -> bool: return t.kids)[0]
	var g := Guest.new(type)
	g.nights = 2
	sim._settle(g, sim.rooms[room])
	g.nights_left = 2
	return g


func _until(sim: HotelSim, done: Callable, limit: float = 150.0) -> void:
	while not done.call() and limit > 0.0:
		sim.tick(1.0)
		limit -= 1.0


func test_pool_only_in_the_resort() -> void:
	var classic := Catalog.new_sim(1)
	check(not classic.shop.offers(&"pool") and not classic.map.reachable(HotelMap.ENTRANCE, HotelMap.POOL_SPOT), "pas au classique")
	var sim := _resort()
	for spot: Vector2i in Leisure.POOL + [HotelMap.POOL_SPOT, Kids.SOAP_SPOT]:
		check(sim.map.reachable(HotelMap.ENTRANCE, spot), "on y va : %s" % spot)
	var wings: Array[StringName] = [&"pool", &"bar"]
	check_eq(HotelMap.tile_with(Vector2i(6, 13), wings), "b", "le bar garde son sol")
	sim.map.open_wing(&"bar")
	check(sim.map.reachable(HotelMap.POOL_SPOT, Leisure.BAR[0]), "le bar à côté")
	var around := sim.map.path(Vector2(8, 14), Vector2i(20, 14))
	check(not around.any(func(c: Vector2i) -> bool: return HotelMap.POOL_WATER.has_point(c)), "on fait le tour du bassin")
	sim.dispose()
	classic.dispose()


func test_a_swim() -> void:
	var sim := _resort()
	var g := _family(sim)
	sim.minute = 10.0 * 60.0
	g.pool_minute = sim.minute
	var bill := g.bill
	_until(sim, func() -> bool: return sim.record("swims") > 0)
	check_eq(sim.record("swims"), 1, "baignade finie")
	check_eq(g.bill, bill + sim.rules.swim_price * 4, "sur la note")
	check_eq(sim.leisure.pool_dirt, sim.rules.pool_dirt, "l'eau se salit")
	check(g.notes.has("piscine"), "il a aimé")
	sim.dispose()


func test_dirty_water() -> void:
	var sim := _resort()
	var who := sim.staff[0]
	check(sim.order_refusal(who, Staff.Task.POOL) != "", "eau claire : rien à faire")
	sim.leisure.pool_dirt = 100.0
	check(Alerts.list(sim).any(func(a: Dictionary) -> bool: return a["kind"] == &"pool"), "signalée")
	var g := _family(sim)
	sim.minute = 10.0 * 60.0
	g.pool_minute = sim.minute
	sim.tick(1.0)
	check(g.notes.has("piscine fermée") and g.state == Guest.State.IN_ROOM, "fermée")
	check_eq(sim.order(who, Staff.Task.POOL), "", "on la traite")
	_until(sim, func() -> bool: return sim.leisure.pool_dirt == 0.0)
	check_eq(sim.leisure.pool_dirt, 0.0, "claire de nouveau")
	sim.dispose()


func test_every_prank() -> void:
	for prank: Kid.Prank in Kid.Prank.values():
		var sim := _resort()
		sim.minute = 10.0 * 60.0
		var g := _family(sim)
		var kid := sim.kids.escape(sim, g, prank)
		check(kid != null and sim.kids.of(g) == kid, "%d possible" % prank)
		_until(sim, func() -> bool: return sim.record("pranks") > 0)
		check_eq(sim.record("pranks"), 1, "bêtise %d faite" % prank)
		match prank:
			Kid.Prank.FUSE: check(sim.incidents.power_out(), "plus de courant")
			Kid.Prank.SOAP: check_eq(sim.leisure.pool_dirt, 100.0, "mousse")
			Kid.Prank.MESS: check_eq(sim.filth.active.size(), 1, "goûter par terre")
			_:
				check_eq(sim.incidents.active.size(), 1, "à réparer")
				check(sim.map.reachable(HotelMap.ENTRANCE, sim.incidents.active[0].spot()), "atteignable")
		_until(sim, func() -> bool: return sim.kids.active.is_empty())
		check(sim.kids.active.is_empty(), "rentré")
		sim.dispose()


func test_stopped_in_time() -> void:
	var sim := _resort()
	sim.minute = 10.0 * 60.0
	var g := _family(sim)
	var before := g.satisfaction
	var kid := sim.kids.escape(sim, g, Kid.Prank.DRAW)
	check(Alerts.list(sim).any(func(a: Dictionary) -> bool: return a["kind"] == &"kid"), "signalé")
	check_eq(sim.order(sim.staff[0], Staff.Task.KID, kid), "", "on y va")
	_until(sim, func() -> bool: return sim.record("kids") > 0)
	check_eq(sim.record("kids"), 1, "arrêté")
	check(g.satisfaction > before, "les parents apprécient")
	check(sim.order_refusal(sim.staff[0], Staff.Task.KID, kid) != "", "une seule fois")
	_until(sim, func() -> bool: return sim.kids.active.is_empty())
	check(sim.incidents.active.is_empty() and sim.record("pranks") == 0, "le mur reste blanc")
	sim.dispose()


func test_autonomous_staff_stop_kids() -> void:
	var sim := _resort()
	sim.minute = 10.0 * 60.0
	sim.set_auto(sim.staff[0], true)
	sim.kids.escape(sim, _family(sim), Kid.Prank.MESS)
	_until(sim, func() -> bool: return sim.kids.active.is_empty())
	check_eq(sim.record("kids"), 1, "sans qu'on le demande")
	sim.dispose()


func test_kid_leaves_with_the_parents_and_sleeps() -> void:
	var sim := _resort()
	sim.minute = 10.0 * 60.0
	var g := _family(sim)
	sim.kids.escape(sim, g, Kid.Prank.BREAK)
	sim._start_checkout(g)
	sim.tick(1.0)
	check(sim.kids.active.is_empty(), "il suit ses parents")
	sim.dispose()


func test_many_families_and_equipment() -> void:
	var families := {}
	for hotel: HotelData in [Catalog.CLASSIC, Catalog.RESORT]:
		families[hotel] = 0
		for i in 12:
			var sim := Catalog.new_sim(i + 1, hotel)
			families[hotel] += sim.guests.filter(func(g: Guest) -> bool: return g.type.kids).size()
			sim.dispose()
	check(families[Catalog.RESORT] > families[Catalog.CLASSIC], "plus de familles : %s" % [families.values()])
	check_eq(Catalog.CLASSIC.rules.kid_chance, 0.0, "pas de bêtises ailleurs")
	var sim := Catalog.new_sim(1, Catalog.RESORT)
	var chance := sim.rules.kid_chance
	for upgrade in sim.hotel.restorations:
		sim.shop.install(sim, upgrade)
	check(sim.rules.kid_chance < chance and sim.rules.kid_minutes == 40.0 and sim.rules.pool_dirt == 6.0, "matériel")
	sim.dispose()


func test_goal_and_unlock() -> void:
	var known := Achievements.new()
	var city := Catalog.new_sim(1, Catalog.CITY)
	city.add_record("restored")
	check_eq(known.progress_in(city), [Catalog.RESORT] as Array[HotelData], "s'ouvre après Crassebourg")
	city.dispose()
	var sim := _resort()
	check_eq(Restoration.goals(sim).size(), 3, "trois buts")
	sim.records["kids"] = sim.hotel.kids_goal
	sim.records["swims"] = sim.hotel.swims_goal
	Restoration.check(sim)
	check(not sim.celebrate, "il manque les étoiles")
	sim.rating.stars = sim.hotel.goal_stars
	Restoration.check(sim)
	check(sim.celebrate, "but atteint")
	sim.dispose()


func test_saved() -> void:
	var sim := _resort()
	sim.minute = 10.0 * 60.0
	var g := _family(sim)
	sim.kids.escape(sim, g, Kid.Prank.DRAW)
	sim.leisure.pool_dirt = 40.0
	sim.incidents.place(sim, Kids.BROKEN, Vector2i(1, 2))
	sim.order(sim.staff[0], Staff.Task.KID, sim.kids.active[0])
	var back := SaveGame.decode(bytes_to_var(var_to_bytes(SaveGame.encode(sim))))
	check_eq(back.shop.owned, sim.shop.owned, "une seule piscine")
	check(back.map.reachable(HotelMap.ENTRANCE, HotelMap.POOL_SPOT), "toujours ouverte")
	check(back.kids.active[0].parent == back.guests[0], "le même parent")
	for i in 60:
		sim.tick(1.0)
		back.tick(1.0)
	check_eq([back.record("kids"), back.leisure.pool_dirt, back.incidents.active.size()], [sim.record("kids"), sim.leisure.pool_dirt, sim.incidents.active.size()], "même suite")
	back.dispose()
	sim.dispose()
