class_name TestRequests
extends TestCase
## Demandes spéciales : qui demande, à quelle heure, réussite et oubli.


func _sim() -> HotelSim:
	var sim := StartedHotel.make(1)
	sim.incidents.planned.clear()
	return sim


func _until(sim: HotelSim, done: Callable) -> void:
	for i in 2000:
		if done.call():
			return
		sim.tick(0.5)
	check(false, "trop long")


func test_none_on_the_first_day() -> void:
	var sim := _sim()
	check(sim.requests.planned.is_empty(), "rien le premier jour")
	sim.day = 2
	sim.requests.plan_day(sim)
	check_eq(sim.requests.planned.size(), 1, "une au début")
	sim.rating.stars = 4
	sim.requests.plan_day(sim)
	check_eq(sim.requests.planned.size(), 3, "trois à quatre étoiles")


func test_pillow_goes_by_the_shelf() -> void:
	var sim := _sim()
	var r := sim.requests.ask(sim, Request.Kind.PILLOW)
	var before := r.guest.satisfaction
	var money := sim.money
	check_eq(sim.order(sim.housekeeper(), Staff.Task.PILLOW, r), "", "ordre donné")
	check(sim.order(sim.receptionist(), Staff.Task.PILLOW, r) != "", "pas à l'accueil, ni à deux")
	_until(sim, func() -> bool: return r.fetched)
	check(sim.housekeeper().at(HotelMap.SHELF_SPOT), "pris sur l'étagère")
	_until(sim, func() -> bool: return sim.requests.active.is_empty())
	check(r.guest.satisfaction > before, "client content")
	check_eq(sim.money - money, sim.rules.request_tip, "pourboire")
	check_eq(sim.record("requests"), 1, "compté")


func test_taxi_is_called_from_the_desk_before_leaving() -> void:
	var sim := _sim()
	var r := sim.requests.ask(sim, Request.Kind.TAXI)
	check(r.guest.checkout_minute >= sim.minute + 30.0, "le temps d'appeler")
	check_eq(sim.order(sim.receptionist(), Staff.Task.TAXI, r), "", "ordre donné")
	_until(sim, func() -> bool: return sim.requests.active.is_empty())
	check_eq(sim.record("requests"), 1, "appelé")


func test_forgotten_request_costs_before_the_review() -> void:
	var sim := _sim()
	var r := sim.requests.ask(sim, Request.Kind.TAXI)
	sim._leave_review(r.guest)
	check(sim.requests.active.is_empty(), "partie avec le client")
	check("taxi oublié" in sim.today["reviews"][-1]["notes"], "dans son avis")


func test_too_late() -> void:
	var sim := _sim()
	var r := sim.requests.ask(sim, Request.Kind.PILLOW)
	sim.minute = r.until + 1.0
	sim.requests.step(sim)
	check("oreiller jamais venu" in r.guest.notes, "trop tard")


func test_wake_up_only_at_dawn() -> void:
	var sim := _sim()
	var r := sim.requests.ask(sim, Request.Kind.WAKE)
	var calls := [0]
	sim.night_call.connect(func() -> void: calls[0] += 1)
	check(sim.order(sim.receptionist(), Staff.Task.WAKE, r) != "", "pas en journée")
	sim.requests.evening(sim)
	check(sim.requests.active.has(r), "attend toute la nuit")
	sim.night = true
	sim.minute = Requests.WAKE_FROM
	sim.requests.step(sim)
	sim.requests.step(sim)
	check_eq(calls[0], 1, "l'accéléré s'arrête une fois")
	check_eq(sim.order(sim.receptionist(), Staff.Task.WAKE, r), "", "c'est l'heure")
	_until(sim, func() -> bool: return sim.requests.active.is_empty())
	check("réveil oublié" not in r.guest.notes, "réveillé")


func test_wake_up_forgotten_until_morning() -> void:
	var sim := _sim()
	var r := sim.requests.ask(sim, Request.Kind.WAKE)
	r.guest.nights_left = 2
	sim._end_day()
	check(sim.requests.active.is_empty(), "plus rien au matin")
	check("réveil oublié" in r.guest.notes, "raté")


func test_saved_with_the_game() -> void:
	var sim := _sim()
	var r := sim.requests.ask(sim, Request.Kind.WAKE)
	sim.adopt_cat()
	sim.cat.fed = true
	sim.order(sim.housekeeper(), Staff.Task.CAT, sim.cat)
	var copy := SaveGame.decode(SaveGame.encode(sim))
	check_eq(copy.requests.active[0].kind, Request.Kind.WAKE, "la demande")
	check(copy.guests.has(copy.requests.active[0].guest), "de ce client")
	check_eq(copy.requests.active[0].room_number, r.room_number, "sa chambre")
	check(copy.cat != null and copy.cat.fed, "et le chat")
	# Une partie d'avant : ni chat ni demandes.
	var data := SaveGame.encode(_sim())
	for entry: Dictionary in data["objects"]:
		entry["fields"].erase(&"cat")
		entry["fields"].erase(&"requests")
	check(SaveGame.decode(data).cat == null, "ancienne partie lisible")
