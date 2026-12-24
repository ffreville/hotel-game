extends TestCase
## L'auberge à restaurer : ruines, grands travaux, dette, et son déblocage.


func _inn(seed_value: int = 1) -> HotelSim:
	return Catalog.new_sim(seed_value, Catalog.INN)


func _finish_works(sim: HotelSim) -> void:
	for job: Job in sim.works.jobs:
		job.left = 0.0
	sim.works.step(sim, 1.0)


func test_starts_in_ruins() -> void:
	var sim := _inn()
	check_eq(sim.rooms.size(), 3, "trois chambres en état")
	check_eq(sim.debt, 2500, "la dette")
	check(not sim.serves_meals(), "cuisine fermée")
	check(not sim.expected_guests().is_empty(), "des clients dès le premier jour")
	check_eq(Restoration.interest(sim), 25, "intérêts")
	check_eq(Catalog.new_sim(1).debt, 0, "rien de tout ça dans le classique")
	check(Catalog.new_sim(1).serves_meals(), "où la cuisine marche")
	sim.dispose()


func test_no_meals_before_the_kitchen() -> void:
	var sim := _inn()
	for day in 4:
		while not sim.day_over:
			sim.tick(5.0)
			for g in sim.unassigned_guests():
				for room in sim.rooms:
					if sim.assign(g, room) == "":
						break
			check(sim.guests.all(func(g: Guest) -> bool: return g.meal == Guest.Meal.NONE), "personne n'a faim")
		sim.start_next_day()
	check(sim.out_of_order(IncidentData.Target.STOVE) != "", "le fourneau dit pourquoi")
	for type in Catalog.incident_types():
		if type.id == &"stove":
			check(sim.incidents.start(sim, type) == null, "et ne peut pas tomber en panne")
	sim.money = 5000
	for upgrade in sim.hotel.restorations:
		if upgrade.id == &"kitchen":
			check_eq(sim.shop.buy(sim, upgrade), "", "on lance les travaux")
	_finish_works(sim)
	check(sim.serves_meals(), "le restaurant ouvre")
	sim.dispose()


func test_a_ruin_keeps_its_type() -> void:
	var sim := _inn()
	sim.money = 5000
	check(sim.shop.build(sim, 3, Catalog.SUITE) != "", "pas de suite à la place d'une simple")
	check(sim.shop.build(sim, 0, Catalog.SINGLE) != "", "la 101 est déjà ouverte")
	check_eq(sim.shop.build(sim, 3, sim.hotel.rooms[3]), "", "la 104 se restaure")
	check_eq(sim.shop.build(sim, 4, Catalog.FAMILY), "", "sans attendre d'étoile")
	_finish_works(sim)
	check(sim.room_at(3) != null and sim.room_at(4) != null, "elles ouvrent")
	var classic := Catalog.new_sim(1)
	classic.money = 5000
	classic.rooms.remove_at(3)
	check(classic.shop.build(classic, 3, Catalog.SINGLE) != "", "l'aile ouest du classique ne se construit pas")
	classic.dispose()
	sim.dispose()


func test_the_debt() -> void:
	var sim := _inn()
	sim.money = 600
	var costs := sim.daily_costs()
	check_eq(Restoration.repay(sim, 500), "", "remboursé")
	check_eq([sim.money, sim.debt, sim.daily_costs()], [100, 2000, costs - 5], "moins de dette, moins d'intérêts")
	check(Restoration.repay(sim, 500) != "", "pas plus que la caisse")
	sim.money = 9000
	Restoration.repay(sim, 9000)
	check_eq([sim.money, sim.debt], [7000, 0], "jamais plus que la dette")
	sim.dispose()


func test_restored_once() -> void:
	var sim := _inn()
	sim.money = 20000
	for upgrade in sim.hotel.restorations:
		sim.shop.install(sim, upgrade)
	for lot in range(3, 12):
		sim.shop.open_room(sim, lot, sim.hotel.rooms[lot])
	Restoration.check(sim)
	check(not sim.celebrate, "il reste la dette")
	Restoration.repay(sim, 2500)
	check(sim.celebrate and sim.record("restored") == 1, "restaurée")
	check(Achievements.reached(sim, &"inn") and Achievements.reached(sim, &"debt"), "deux succès")
	sim.celebrate = false
	Restoration.check(sim)
	check(not sim.celebrate, "une seule fête")
	var classic := Catalog.new_sim(1)
	Restoration.check(classic)
	check(not classic.celebrate and not Achievements.reached(classic, &"debt"), "rien dans le classique")
	classic.dispose()
	sim.dispose()


func test_saved_with_its_hotel() -> void:
	var sim := _inn(4)
	sim.money = 3000
	Restoration.repay(sim, 700)
	sim.shop.build(sim, 3, sim.hotel.rooms[3])
	# Une règle revenue à la valeur du classique doit survivre aussi.
	sim.rules.daily_costs = Catalog.RULES.daily_costs
	for i in 300:
		sim.tick(2.0)
	var back := SaveGame.decode(bytes_to_var(var_to_bytes(SaveGame.encode(sim))))
	check_eq([back.hotel, back.debt, back.money, back.rooms.size()], [Catalog.INN, 1800, sim.money, sim.rooms.size()], "la même auberge")
	check_eq(back.rules.daily_costs, Catalog.RULES.daily_costs, "ses charges")
	check(not back.serves_meals(), "sa cuisine")
	for i in 200:
		sim.tick(2.0)
		back.tick(2.0)
	check_eq([back.money, back.minute], [sim.money, sim.minute], "et la même suite")
	back.dispose()
	sim.dispose()


func test_unlocked_by_the_classic() -> void:
	var known := Achievements.new()
	var classic := Catalog.new_sim(1)
	classic.rating.stars = 2
	check(known.progress_in(classic).is_empty(), "deux étoiles : pas encore")
	classic.rating.stars = 3
	check_eq(known.progress_in(classic), [Catalog.INN] as Array[HotelData], "trois : l'auberge s'ouvre")
	check(known.progress_in(classic).is_empty(), "annoncée une fois")
	check(not known.finished.has(&"classic"), "pas encore terminé")
	classic.rating.stars = 5
	known.progress_in(classic)
	check(known.finished.has(&"classic"), "terminé à cinq étoiles")
	classic.dispose()
	var inn := _inn()
	inn.rating.stars = 3
	check(known.progress_in(inn).is_empty() and known.best(&"inn") == 3, "l'auberge ne débloque rien")
	inn.dispose()
