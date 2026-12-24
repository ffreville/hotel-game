extends TestCase
## Étoiles de l'hôtel, ce qu'elles ouvrent et la partie sans fin.


func _evening(sim: HotelSim) -> void:
	sim.guests.clear()
	for room in sim.rooms:
		room.guest = null
	sim._end_day()


func test_star_needs_every_goal() -> void:
	var sim := StartedHotel.make(1)
	var level := sim.rating.next()
	check_eq(level.stars, 2, "on vise la deuxième")
	sim.rating.happy = level.happy
	sim.rating.meals = level.meals
	sim.reputation = level.reputation - 0.1
	_evening(sim)
	check_eq(sim.rating.stars, 1, "réputation trop basse")
	check(not sim.report()["promoted"], "rien dans le bilan")
	sim.start_next_day()
	sim.reputation = 5.0
	_evening(sim)
	check_eq(sim.rating.stars, 2, "deuxième étoile")
	check(sim.report()["promoted"], "annoncée dans le bilan")
	check_eq(sim.rating.happy + sim.rating.meals, 0, "on repart de zéro pour la suivante")
	sim.start_next_day()
	sim.reputation = 0.0
	_evening(sim)
	check_eq(sim.rating.stars, 2, "jamais perdue")


func test_reviews_meals_and_calm_days_count() -> void:
	var sim := StartedHotel.make(1)
	var g := sim.guests[0]
	g.satisfaction = 90.0
	sim._leave_review(g)
	sim.guests[1].satisfaction = 40.0
	sim._leave_review(sim.guests[1])
	check_eq(sim.rating.happy, 1, "seuls les avis à 4 et 5 comptent")
	sim.today["meals"] = 3
	sim.today["fixed"] = 2
	_evening(sim)
	check_eq([sim.rating.meals, sim.rating.fixed, sim.rating.calm_days], [3, 2, 1], "compteurs du soir")
	sim.start_next_day()
	sim.today["refused"] = 1
	_evening(sim)
	check_eq(sim.rating.calm_days, 1, "un refus gâche la journée")


func test_stars_open_the_shop() -> void:
	var sim := StartedHotel.make(1)
	_evening(sim)
	sim.money = 5000
	var suite: RoomTypeData = Catalog.SUITE
	var palace: UpgradeData = load("res://data/upgrades/palace.tres")
	check(sim.shop.build(sim, 6, suite) != "", "pas de suite à une étoile")
	check(sim.shop.buy(sim, palace, sim.rooms[0]) != "", "pas de décor de palace")
	check(sim.team.hire(sim, sim.team.offers[0]) != "", "pas d'embauche")
	check_eq(sim.shop.build(sim, 6, Catalog.SINGLE), "", "une chambre simple, oui")
	sim.rating.stars = 4
	sim.rules.sites_max = 9
	check_eq(sim.shop.build(sim, 7, suite), "", "suite")
	check_eq(sim.shop.buy(sim, palace, sim.rooms[0]), "", "décor")
	check_eq(sim.team.hire(sim, sim.team.offers[0]), "", "embauche")


func test_better_hotel_brings_pickier_guests() -> void:
	var seen := {}
	for stars: int in [1, 5]:
		seen[stars] = {}
		for seed_value in 40:
			var sim := Catalog.build_sim(seed_value)
			sim.rating.stars = stars
			sim.open()
			for g in sim.expected_guests():
				seen[stars][g.type.id] = true
				check_eq(g.extra_fee, sim.rules.star_fee * (stars - 1), "supplément")
				check(g.patience <= g.type.patience and (stars == 1 or g.patience < g.type.patience), "patience")
			sim.dispose()
	for id: StringName in [&"executive", &"celebrity", &"ambassadors"]:
		check(not seen[1].has(id), "%s : pas à une étoile" % id)
		check(seen[5].has(id), "%s : à cinq étoiles" % id)


func test_every_level_opens_something() -> void:
	var sim := StartedHotel.make(1)
	for level in range(2, Rating.MAX + 1):
		check(sim.rating.opens(sim, level).size() >= 2, "étoile %d" % level)


func test_game_goes_on_after_the_week() -> void:
	var sim := StartedHotel.make(4)
	var income := 0
	while sim.day < 9:
		sim.tick(60.0)
		if sim.day_over:
			income += sim.today["income"]
			if sim.day == 7:
				check(sim.week_over(), "bilan de la semaine")
				check_eq(sim.week["income"], income, "le compte y est")
			sim.start_next_day()
	check_eq(sim.week_number(), 2, "deuxième semaine")
	check_eq(sim.last_week["lost"] + sim.today["lost"] <= sim.totals["lost"], true, "semaine précédente gardée")
	check(sim.week["income"] <= income, "remise à zéro")


func test_todays_meals_count_once() -> void:
	var sim := StartedHotel.make(1)
	sim.today["meals"] = 3
	var shown := func() -> float: return sim.rating.goals(sim).filter(func(g: Dictionary) -> bool: return g["text"] == "Repas servis")[0]["value"]
	check_eq(shown.call(), 3.0, "visible dans la journée")
	sim.day_over = true
	sim.rating.close_day(sim)
	check_eq(shown.call(), 3.0, "pas compté deux fois au bilan")
