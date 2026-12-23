extends TestCase
## Tests des repas, avec les règles par défaut du script.


func _sim() -> HotelSim:
	return HotelSim.new(HotelRules.new(), Catalog.room_types(), Catalog.guest_types(), 1)


## Client installé qui veut manger tout de suite.
func _hungry(sim: HotelSim, room: int, in_room: bool, size: int = 1) -> Guest:
	var t := GuestTypeData.new()
	t.title = "Test"
	t.party_size = size
	t.budget = 100
	var g := Guest.new(t)
	sim._settle(g, sim.rooms[room])
	g.meal = Guest.Meal.PLANNED
	g.meal_in_room = in_room
	g.meal_minute = sim.minute
	return g


func test_breakfast_from_stove_to_table() -> void:
	var sim := _sim()
	var g := _hungry(sim, 0, false, 2)
	var noe := sim.cook()
	var bill := g.bill
	sim.order(noe, Staff.Task.COOK)
	sim.order(noe, Staff.Task.PLATES)
	sim.tick(20.0)
	check_eq(g.state, Guest.State.AT_TABLE, "le client est à table")
	check_eq(noe.plates, 2, "deux assiettes en main")
	check_eq(sim.today["food"], 12, "ingrédients payés")
	check_eq(sim.order(noe, Staff.Task.FEED, null, g), "", "ordre de servir accepté")
	sim.tick(20.0)
	check_eq(g.meal, Guest.Meal.EATING, "il mange")
	check_eq(g.bill, bill + 16, "deux petits-déjeuners sur la note")
	check_eq(noe.plates, 1, "une assiette servie")
	sim.tick(40.0)
	check_eq(g.state, Guest.State.IN_ROOM, "il remonte dans sa chambre")
	check(sim.restaurant.tables[0].dirty, "la table est à débarrasser")
	sim.order(noe, Staff.Task.CLEAR, null, null, sim.restaurant.tables[0])
	sim.tick(20.0)
	check(sim.restaurant.tables[0].available(), "table de nouveau libre")


func test_room_service() -> void:
	var sim := _sim()
	var g := _hungry(sim, 5, true)
	g.meal_is_dinner = true
	var bill := g.bill
	sim.tick(1.0)
	check_eq(g.state, Guest.State.IN_ROOM, "il attend dans sa chambre")
	sim.cook().plates = 1
	sim.order(sim.cook(), Staff.Task.FEED, null, g)
	sim.tick(20.0)
	check_eq(g.meal, Guest.Meal.EATING, "servi en chambre")
	check_eq(g.bill, bill + 26, "dîner et supplément de room service")
	sim.tick(25.0)
	check(not sim.restaurant.tables.any(func(t: DiningTable) -> bool: return t.dirty), "aucune table salie")


func test_unserved_meal_is_missed() -> void:
	var sim := _sim()
	var g := _hungry(sim, 0, false)
	var before := g.satisfaction
	sim.tick(90.0)
	check_eq(g.meal, Guest.Meal.NONE, "il a renoncé")
	check_eq(sim.today["meals_missed"], 1, "repas raté compté")
	check(g.satisfaction < before, "client mécontent")
	check(sim.restaurant.tables[0].available(), "sa table est libre et propre")


func test_guest_eats_before_checking_out() -> void:
	var sim := _sim()
	var g := _hungry(sim, 0, false)
	g.checkout_minute = sim.minute + 5.0
	sim.tick(15.0)
	check_eq(g.state, Guest.State.AT_TABLE, "il mange d'abord")
	check(not g.checking_out, "il ne part pas pendant le repas")
	sim.tick(80.0)
	check(g.checking_out, "puis il vient régler")


func test_no_table_left() -> void:
	var sim := _sim()
	for table in sim.restaurant.tables:
		table.dirty = true
	var g := _hungry(sim, 0, false)
	sim.tick(10.0)
	check_eq(g.state, Guest.State.IN_ROOM, "sans table propre, il attend")
	sim.restaurant.tables[2].dirty = false
	sim.tick(20.0)
	check_eq(g.table, sim.restaurant.tables[2], "il prend la première table libérée")


func test_kitchen_refusals() -> void:
	var sim := _sim()
	var g := _hungry(sim, 5, true)
	sim.tick(1.0)
	var noe := sim.cook()
	sim.order(noe, Staff.Task.PLATES)
	sim.order(noe, Staff.Task.FEED, null, g)
	sim.tick(5.0)
	check(noe.queue.is_empty() and noe.plates == 0, "rien à prendre, rien à servir")
	check_eq(g.meal, Guest.Meal.WAITING, "le client attend toujours")
	sim.restaurant.plates = 2
	noe.dirty_linen = 1
	sim.order(noe, Staff.Task.PLATES)
	sim.tick(10.0)
	check_eq(noe.plates, 0, "pas d'assiettes avec du linge sale en main")
	sim.restaurant.plates = sim.rules.pass_capacity
	sim.order(noe, Staff.Task.COOK)
	sim.tick(30.0)
	check_eq(sim.restaurant.plates, sim.rules.pass_capacity, "le passe ne déborde pas")


func test_evening_closes_restaurant() -> void:
	var sim := _sim()
	var g := _hungry(sim, 0, false)
	sim.tick(20.0)
	sim.restaurant.plates = 3
	sim._end_day()
	check_eq(g.state, Guest.State.IN_ROOM, "tout le monde au lit")
	check_eq(g.table, null, "plus personne à table")
	check_eq(sim.today["meals_missed"], 1, "le repas en attente est raté")
	check_eq(sim.restaurant.plates, 0, "les restes sont jetés")
