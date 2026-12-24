class_name TestCat
extends TestCase
## Le chat : adoption, repas, place, souris et allergies.

const SALESMAN: GuestTypeData = preload("res://data/guests/salesman.tres")


func _sim() -> HotelSim:
	var sim := StartedHotel.make(1)
	sim.incidents.planned.clear()
	sim.guests.clear()
	for room in sim.rooms:
		room.guest = null
	sim.adopt_cat()
	return sim


func _wait(sim: HotelSim, minutes: float) -> void:
	sim.tick(minutes)


func _in_lobby(sim: HotelSim, allergic: bool = false) -> Guest:
	var g := Guest.new(SALESMAN)
	g.state = Guest.State.LOBBY
	g.allergic = allergic
	g.satisfaction = 78.0
	g.teleport(HotelMap.LOBBY_SPOTS[0])
	sim.guests.append(g)
	return g


func test_bought_in_the_shop() -> void:
	var sim := StartedHotel.make(1)
	var upgrade: UpgradeData = sim.shop.types.filter(func(u: UpgradeData) -> bool: return u.id == &"cat")[0]
	sim.money = 500
	check_eq(sim.shop.buy(sim, upgrade), "", "adopté")
	check_eq(sim.works.sites(), 0, "ce n'est pas un chantier")
	sim.works.step(sim, 24.0 * 60.0)
	check(sim.cat != null and not sim.cat.fed, "arrivé, affamé")
	check(sim.shop.buy(sim, upgrade) != "", "un seul chat")


func test_fed_once_a_day() -> void:
	var sim := _sim()
	check_eq(sim.order(sim.housekeeper(), Staff.Task.CAT, sim.cat), "", "ordre")
	_wait(sim, 60.0)
	check(sim.cat.fed, "nourri")
	check_eq(sim.today["food"], sim.rules.cat_food, "payé")
	check(sim.order(sim.housekeeper(), Staff.Task.CAT, sim.cat) != "", "pas deux fois")
	sim._end_day()
	sim.start_next_day()
	check(not sim.cat.fed, "faim le lendemain")


func test_goes_where_told() -> void:
	var sim := _sim()
	_wait(sim, 30.0)
	check(sim.cat.among_guests(), "dans le hall")
	sim.move_cat()
	_wait(sim, 60.0)
	check(HotelCat.SERVICE.has_point(Vector2i(sim.cat.pos.round())), "au service")


func test_makes_the_wait_shorter_when_fed() -> void:
	var waited: Array[float] = []
	for fed: bool in [false, true]:
		var sim := _sim()
		sim.cat.teleport(Vector2i(3, 6))
		sim.cat.fed = fed
		var g := _in_lobby(sim)
		_wait(sim, 20.0)
		waited.append(g.waited)
	check(is_equal_approx(waited[0], 20.0) and is_equal_approx(waited[1], 15.0), "attente : %s" % [waited])


func test_allergic_guest_sneezes_once() -> void:
	var sim := _sim()
	sim.cat.teleport(Vector2i(3, 6))
	var g := _in_lobby(sim, true)
	_wait(sim, 12.0)
	check(g.sneezed and "allergique au chat" in g.notes, "éternue")
	check(is_equal_approx(g.satisfaction, 78.0 - sim.rules.cat_allergy_penalty), "une seule fois")
	sim = _sim()
	sim.cat.in_hall = false
	sim.cat.teleport(Vector2i(25, 5))
	g = _in_lobby(sim, true)
	_wait(sim, 12.0)
	check(not g.sneezed, "tranquille quand le chat est au service")


func test_fed_cat_catches_the_mouse_in_the_end() -> void:
	var mouse: IncidentData = load("res://data/incidents/mouse.tres")
	var sim := _sim()
	sim.incidents.start(sim, mouse)
	_wait(sim, 90.0)
	check_eq(sim.incidents.active.size(), 1, "affamé, il boude")
	sim.cat.fed = true
	_wait(sim, sim.rules.cat_hunt_minutes - 5.0)
	check_eq(sim.incidents.active.size(), 1, "il laisse le temps de l'attraper soi-même")
	_wait(sim, 60.0)
	check_eq(sim.incidents.active.size(), 0, "attrapée")
	check_eq(sim.record("mice"), 0, "ce n'est pas le succès du joueur")
