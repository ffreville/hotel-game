extends TestCase
## Tests de la boutique : achats, travaux et ce qu'ils changent.


func _sim(money: int = 1000) -> HotelSim:
	var sim := HotelSim.new(HotelRules.new(), Catalog.room_types(), Catalog.guest_types(), 1, [], Catalog.upgrade_types())
	sim._end_day()
	sim.money = money
	# Les limites de chantiers ont leur test dans test_works.gd.
	sim.rules.sites_max = 99
	return sim


## Attend la fin de tout ce qui est commandé.
func _finish(sim: HotelSim) -> void:
	while not sim.works.jobs.is_empty():
		sim.works.step(sim, 60.0)


func _upgrade(sim: HotelSim, id: StringName) -> UpgradeData:
	return sim.shop.types.filter(func(u: UpgradeData) -> bool: return u.id == id)[0]


func _guest(sim: HotelSim, room: int, noisy: bool = false, light: bool = false) -> Guest:
	var t := GuestTypeData.new()
	t.title = "Test"
	t.budget = 60
	t.noisy = noisy
	t.light_sleeper = light
	var g := Guest.new(t)
	sim._settle(g, sim.rooms[room])
	g.nights_left = 5
	return g


func test_purchase_costs_money_once() -> void:
	var sim := _sim()
	var bath := _upgrade(sim, &"bath")
	check_eq(sim.shop.buy(sim, bath, sim.rooms[0]), "", "achat")
	check_eq(sim.money, 1000 - bath.price, "payé")
	check(sim.shop.buy(sim, bath, sim.rooms[0]) != "", "pas deux baignoires dans la même chambre")
	check_eq(sim.shop.buy(sim, bath, sim.rooms[1]), "", "mais une dans la voisine")
	check(sim.shop.buy(sim, bath) != "", "il faut choisir une chambre")


func test_refused_without_money() -> void:
	var sim := _sim(10)
	var linen := _upgrade(sim, &"linen")
	check(sim.shop.buy(sim, linen) != "", "trop cher")
	check_eq(sim.money, 10, "rien n'est payé")
	sim.money = 1000
	sim.start_next_day()
	check_eq(sim.shop.buy(sim, linen), "", "ouvert en pleine journée")


func test_bed_raises_standing_and_price() -> void:
	var sim := _sim()
	var bed := _upgrade(sim, &"bed")
	check_eq(sim.shop.buy(sim, bed, sim.rooms[3]), "", "achat")
	_finish(sim)
	var g := _guest(sim, 3)
	var before := mini(sim.rooms[3].type.price, g.type.budget)
	check_eq(sim.rooms[3].standing(), 2, "standing")
	check_eq(g.stay_price(sim.rooms[3]), before + bed.night_fee, "supplément payé même à budget serré")
	check(sim.shop.buy(sim, bed, sim.rooms[5]) != "", "la suite est déjà au maximum")


func test_walls_stop_noise_both_ways() -> void:
	for insulated: int in [0, 1]:
		var sim := _sim()
		sim.shop.buy(sim, _upgrade(sim, &"walls"), sim.rooms[insulated])
		_finish(sim)
		sim.start_next_day()
		sim.guests.clear()
		_guest(sim, 0, true)
		var sleeper := _guest(sim, 1, false, true)
		sim._end_day()
		check(not sleeper.notes.has("voisins bruyants"), "nuit calme, chambre isolée %d" % insulated)
		check(not sim.rooms[1].bad_night, "nuit non signalée")


func test_noise_is_reported_on_the_room() -> void:
	var sim := _sim()
	sim.start_next_day()
	sim.guests.clear()
	_guest(sim, 0, true)
	_guest(sim, 1, false, true)
	sim._end_day()
	check(sim.rooms[1].bad_night, "la chambre du dormeur est signalée")


func test_hotel_upgrades() -> void:
	var sim := _sim()
	var linen := sim.linen_total()
	for i in 3:
		check_eq(sim.shop.buy(sim, _upgrade(sim, &"linen")), "", "parure %d" % i)
	check(sim.shop.buy(sim, _upgrade(sim, &"linen")) != "", "pas de quatrième")
	_finish(sim)
	check_eq(sim.linen_total(), linen + 3, "trois parures de plus")
	var wash := sim.rules.wash_minutes
	sim.shop.buy(sim, _upgrade(sim, &"machines"))
	_finish(sim)
	check_eq(sim.rules.wash_minutes, wash / 2.0, "lavage deux fois plus court")
	sim.shop.buy(sim, _upgrade(sim, &"stove"))
	_finish(sim)
	sim.start_next_day()
	sim.guests.clear()
	sim.order(sim.cook(), Staff.Task.COOK)
	sim.tick(30.0)
	check_eq(sim.restaurant.plates, 3, "trois assiettes par fournée")


func test_purchases_do_not_leak_into_the_next_game() -> void:
	var sim := StartedHotel.make(1)
	var wash := Catalog.RULES.wash_minutes
	sim.money = 1000
	sim.shop.buy(sim, _upgrade(sim, &"machines"))
	_finish(sim)
	check_eq(Catalog.RULES.wash_minutes, wash, "les règles communes n'ont pas bougé")
	check_eq(StartedHotel.make(1).rules.wash_minutes, wash, "la partie suivante repart de zéro")


func test_built_room_opens_after_the_works() -> void:
	var sim := _sim()
	var type := Catalog.DOUBLE
	var linen := sim.linen_total()
	var costs := sim.rules.daily_costs
	check(sim.shop.build(sim, 0, type) != "", "pas sur une chambre existante")
	check_eq(sim.shop.build(sim, 7, type), "", "construction")
	check(sim.shop.build(sim, 7, type) != "", "un seul chantier par emplacement")
	check(sim.room_at(7) == null, "pas encore là")
	_finish(sim)
	var room := sim.room_at(7)
	check_eq(room.number, 202, "numéro")
	check_eq(sim.money, 1000 - type.build_price, "payée")
	check_eq(sim.rules.daily_costs, costs + sim.rules.room_upkeep, "charges en plus")
	check_eq(sim.linen_total(), linen + 1, "une parure sur le lit")
	check(sim.map.reachable(HotelMap.ENTRANCE, room.stay_spot()), "accessible depuis l'entrée")
	check(sim.map.reachable(HotelMap.SHELF_SPOT, room.work_spot()), "accessible depuis le service")


func test_east_wing_can_be_cleaned() -> void:
	var sim := _sim()
	sim.shop.build(sim, 8, Catalog.SINGLE)
	_finish(sim)
	sim.start_next_day()
	sim.guests.clear()
	var room := sim.room_at(8)
	room.state = Room.State.DIRTY
	var lou := sim.housekeeper()
	sim.order(lou, Staff.Task.TAKE)
	sim.order(lou, Staff.Task.CLEAN, room)
	sim.order(lou, Staff.Task.DROP)
	sim.tick(120.0)
	check_eq(room.state, Room.State.READY, "chambre faite")
	check_eq(sim.dirty_bin, 1, "linge au bac")


func test_alerts_say_what_and_where() -> void:
	var sim := _sim()
	sim.shop.build(sim, 6, Catalog.SINGLE)
	_finish(sim)
	sim.start_next_day()
	sim.guests.clear()
	check(Alerts.list(sim).is_empty(), "rien à faire")
	sim.room_at(6).state = Room.State.DIRTY
	var first := Alerts.list(sim)
	check_eq([first.size(), first[0]["kind"], first[0]["at"]], [1, &"clean", Vector2(sim.room_at(6).work_spot())], "ménage dans l'aile est")
	var g := Guest.new(GuestTypeData.new())
	g.arrival_minute = sim.minute
	sim.guests.append(g)
	sim.incidents.start(sim, load("res://data/incidents/washer.tres"))
	sim.tick(10.0)
	check_eq(Alerts.list(sim).map(func(e: Dictionary) -> StringName: return e["kind"]), [&"incident", &"room", &"clean"], "panne, client, ménage")
	check_eq(Alerts.list(sim)[2]["key"], first[0]["key"], "la même alerte garde son nom")


func test_noise_stays_in_its_wing() -> void:
	var sim := _sim()
	sim.shop.build(sim, 6, Catalog.SINGLE)
	sim.shop.build(sim, 7, Catalog.SINGLE)
	_finish(sim)
	check(sim.room_at(6).hears(sim.room_at(7)), "201 et 202 sont voisines")
	check(not sim.rooms[5].hears(sim.room_at(6)), "106 et 201 non")


func test_purchases_show_in_the_report() -> void:
	var sim := StartedHotel.make(1)
	sim.money = 500
	var before: int = sim.report()["net"]
	check_eq(sim.shop.buy(sim, load("res://data/upgrades/stove.tres")), "", "fourneau commandé")
	check_eq(sim.team.train(sim, sim.cook(), Staff.Skill.values()[0]), "", "formation payée")
	var report := sim.report()
	check_eq(report["invested"], 500 - sim.money, "les deux dépenses sont au bilan")
	check_eq(report["net"], before, "à part du résultat de la journée")


func test_risky_purchases_are_flagged() -> void:
	var sim := StartedHotel.make(1)
	for g in sim.guests:
		g.bill = 0
	sim.money = sim.daily_costs() + 50
	check(not sim.risky(50), "il reste juste de quoi payer")
	check(sim.risky(51), "il manquerait un euro")
	sim.guests[0].bill = 20
	check(not sim.risky(70), "les notes à encaisser comptent")
