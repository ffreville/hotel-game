class_name TestDecor
extends TestCase
## Objets de la boutique : effet, livraison, sauvegarde et places réservées.


func _decor(sim: HotelSim) -> Array[UpgradeData]:
	return sim.shop.types.filter(func(u: UpgradeData) -> bool: return u.decor)


func _with_all() -> HotelSim:
	var sim := StartedHotel.make(1)
	sim.incidents.planned.clear()
	sim.money = 2000
	sim.rating.stars = 3
	for upgrade in _decor(sim):
		check_eq(sim.shop.buy(sim, upgrade), "", upgrade.title)
		check(sim.shop.buy(sim, upgrade) != "", "un seul : " + upgrade.title)
	sim.works.step(sim, 3.0 * 60.0)
	return sim


func test_delivered_with_their_effect() -> void:
	var sim := _with_all()
	check_eq(_decor(sim).size(), 5, "cinq objets")
	for upgrade in _decor(sim):
		check(sim.shop.has(upgrade.id), "livré : " + upgrade.title)
	check(is_equal_approx(sim.rules.welcome, 6.0), "accueil")
	check(is_equal_approx(sim.rules.meal_joy, 3.0), "repas")
	check(is_equal_approx(sim.rules.hall_wait, 0.85), "attente")
	check_eq(sim.rules.tip_jar, 2, "bocal")
	check(is_equal_approx(StartedHotel.make(1).rules.welcome, 0.0), "une nouvelle partie repart de zéro")


func test_jar_pays_for_happy_guests_only() -> void:
	for happy: bool in [true, false]:
		var income: Array[int] = []
		for jar: int in [0, 2]:
			var sim := _with_all()
			sim.rules.tip_jar = jar
			var g: Guest = sim.guests[0]
			g.satisfaction = 100.0 if happy else 5.0
			sim._leave_review(g)
			income.append(sim.today["income"])
		check_eq(income[1] - income[0], 2 if happy else 0, "client content : %s" % happy)


func test_saved_with_the_game() -> void:
	var copy := SaveGame.decode(SaveGame.encode(_with_all()))
	check(copy.shop.has(&"aquarium"), "toujours là")
	check(is_equal_approx(copy.rules.hall_wait, 0.85), "et son effet aussi, une seule fois")


func test_nobody_stuck_on_a_reserved_spot() -> void:
	# Ancienne partie : quelqu'un, ou le chat, se tenait là où l'objet se pose.
	for spot: Vector2i in [HotelMap.AQUARIUM, HotelMap.RADIO]:
		var sim := StartedHotel.make(1)
		sim.incidents.planned.clear()
		sim.adopt_cat()
		sim.cat.teleport(spot)
		sim.housekeeper().teleport(spot)
		sim.order(sim.housekeeper(), Staff.Task.CAT, sim.cat)
		sim.move_cat()
		sim.tick(90.0)
		check(Vector2i(sim.cat.pos.round()) != spot, "le chat repart de %s" % spot)
		check(sim.cat.fed, "nourri depuis %s" % spot)
		check(sim.map.path(Vector2(4, 6), spot).is_empty(), "la place reste prise : %s" % spot)
