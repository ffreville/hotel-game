extends TestCase
## Chantiers, délais et nuit jouée.


func _sim(seed_value: int = 1) -> HotelSim:
	var sim := StartedHotel.make(seed_value)
	sim.incidents.planned.clear()
	sim.money = 3000
	return sim


func _type(id: StringName) -> UpgradeData:
	return Catalog.upgrade_types().filter(func(u: UpgradeData) -> bool: return u.id == id)[0]


func _incident(id: StringName) -> IncidentData:
	return Catalog.incident_types().filter(func(t: IncidentData) -> bool: return t.id == id)[0]


func _to_night(sim: HotelSim) -> void:
	while not sim.night:
		sim.tick(30.0)
	sim.incidents.planned.clear()


func _sleeper(sim: HotelSim, room: Room, noisy: bool) -> Guest:
	var t := GuestTypeData.new()
	t.title = "Test"
	t.noisy = noisy
	t.light_sleeper = not noisy
	var g := Guest.new(t)
	sim._settle(g, room)
	g.nights_left = 5
	return g


func test_room_is_closed_during_the_works() -> void:
	var sim := _sim()
	var bed := _type(&"bed")
	check(sim.shop.buy(sim, bed, sim.rooms[0]) == "Occupée", "pas avec un client dedans")
	var room := sim.rooms[3]
	check_eq(sim.shop.buy(sim, bed, room), "", "commande")
	check_eq(sim.money, 3000 - bed.price, "payée tout de suite")
	check(room.closed and room.standing() == 1, "fermée, rien de changé encore")
	var g := Guest.new(GuestTypeData.new())
	g.state = Guest.State.LOBBY
	check(sim.assign(g, room) != "", "on n'y loge personne")
	check_eq(sim.shop.buy(sim, _type(&"walls"), room), "En travaux", "un chantier par chambre")
	check_eq(sim.shop.refusal(sim, bed, room), "En cours", "pas deux fois")
	sim.tick(bed.hours * 60.0 - 5.0)
	check(room.closed, "presque")
	sim.tick(10.0)
	check(not room.closed and room.standing() == 2, "rouverte, avec son lit")


func test_two_sites_at_a_time_but_deliveries_are_free() -> void:
	var sim := _sim()
	check_eq(sim.shop.build(sim, 6, Catalog.SINGLE), "", "un")
	check_eq(sim.shop.buy(sim, _type(&"stove")), "", "deux")
	check(sim.shop.buy(sim, _type(&"machines")) != "", "pas trois")
	check(sim.shop.build(sim, 7, Catalog.SINGLE) != "", "ni une chambre")
	check_eq(sim.shop.buy(sim, _type(&"linen")), "", "les draps arrivent quand même")
	check_eq(sim.team.train(sim, sim.cook(), Staff.Skill.KITCHEN), "", "une formation aussi")


func test_appliances_stop_during_the_works() -> void:
	var sim := _sim()
	sim.washer.start(2, 50.0)
	sim.shop.buy(sim, _type(&"machines"))
	sim.tick(60.0)
	check(sim.washer.running() and sim.washer.minutes_left == 50.0, "la lessive attend")
	check(sim.out_of_order(IncidentData.Target.DRYER) != "", "sèche-linge arrêté")
	check_eq(sim.out_of_order(IncidentData.Target.STOVE), "", "le fourneau marche")
	sim.tick(301.0)
	check_eq(sim.out_of_order(IncidentData.Target.WASHER), "", "ça repart")
	check(sim.washer.minutes_left < 50.0, "la lessive reprend")


func test_durations_are_readable() -> void:
	check_eq([40.0, 60.0, 350.0, 1440.0, 2160.0, 4320.0].map(Job.duration_text), ["40 min", "1 h", "6 h", "1 j", "1 j 12 h", "3 j"], "durées")


func test_night_is_played_then_the_report_comes() -> void:
	var sim := _sim()
	_to_night(sim)
	check(not sim.day_over and sim.guests.all(func(g: Guest) -> bool: return g.state == Guest.State.IN_ROOM), "au lit, sans bilan")
	var lou := sim.housekeeper()
	lou.energy = 20.0
	sim.cook().energy = 20.0
	sim.dirty_bin = 4
	check_eq(sim.order(lou, Staff.Task.WASHER), "", "on peut finir le linge")
	sim.tick(120.0)
	check(sim.washer.load_count == 4 and lou.energy < sim.cook().energy, "fait, mais Lou récupère moins")
	check_eq(HotelSim.clock(25.5 * 60.0), "1h30", "après minuit")
	while not sim.day_over:
		sim.tick(30.0)
	check_eq(HotelSim.clock(sim.minute), "7h00", "bilan à 7 h")
	check(sim.cook().energy > 80.0 and sim.cook().energy < 90.0, "une nuit de repos (%s)" % sim.cook().energy)
	var today := sim.day
	sim.start_next_day()
	check(sim.day == today + 1 and not sim.night, "nouveau jour")


func test_quiet_word_saves_the_neighbours_night() -> void:
	for calm: bool in [true, false]:
		var sim := _sim()
		sim.guests.clear()
		for room in sim.rooms:
			room.guest = null
			room.state = Room.State.READY
		_sleeper(sim, sim.rooms[0], true)
		var light := _sleeper(sim, sim.rooms[1], false)
		while not sim.night:
			sim.tick(30.0)
		sim.incidents.planned = sim.incidents.planned.filter(func(e: Dictionary) -> bool: return e["data"] != null and e["data"].noise)
		check_eq(sim.incidents.planned.size(), 1, "le bruit est prévu")
		var calls: Array[int] = [0]
		sim.night_call.connect(func() -> void: calls[0] += 1)
		sim.tick(160.0)
		check_eq([sim.incidents.active.size(), calls[0]], [1, 1], "ça commence et ça réveille")
		if calm:
			check_eq(sim.order(sim.cook(), Staff.Task.REPAIR, sim.incidents.active[0]), "", "n'importe qui peut y aller, sans outils")
			sim.tick(60.0)
		while not sim.day_over:
			sim.tick(30.0)
		check_eq(light.notes.has("voisins bruyants"), not calm, "plainte")
		check(sim.incidents.active.is_empty() and sim.rooms[0].incident == null, "plus de bruit au matin")


func test_late_guest_needs_a_ready_room() -> void:
	var sim := _sim()
	_to_night(sim)
	for room in sim.rooms:
		if room.guest == null:
			room.state = Room.State.DIRTY
	var before := sim.guests.size()
	sim.late_arrival()
	check_eq(sim.guests.size(), before, "personne si rien n'est prêt")
	var free: Room = null
	for room in sim.rooms:
		if room.guest == null or free == null:
			free = room
	if free.guest != null:
		sim.guests.erase(free.guest)
		free.guest = null
	free.state = Room.State.READY
	sim.late_arrival()
	var g := sim.guests[-1]
	check(g.state == Guest.State.LOBBY, "un voyageur sonne")
	check_eq(sim.assign(g, free), "", "chambre")
	check_eq(sim.order(sim.receptionist(), Staff.Task.SERVE, g), "", "clé")
	sim.tick(40.0)
	check(g.state == Guest.State.IN_ROOM, "installé")
	while not sim.day_over:
		sim.tick(30.0)
	check(g.bill > 0 and g.nights_left == 0, "sa nuit compte, il part au matin")


func test_night_hunger_can_be_served() -> void:
	var sim := _sim()
	_to_night(sim)
	if sim.guests.is_empty():
		_sleeper(sim, sim.rooms[0], false)
	sim.night_hunger()
	var g: Guest = sim.guests.filter(Restaurant.can_be_fed)[0]
	for task: Staff.Task in [Staff.Task.COOK, Staff.Task.PLATES]:
		sim.order(sim.cook(), task)
	sim.order(sim.cook(), Staff.Task.FEED, g)
	var bill := g.bill
	sim.tick(45.0)
	check(g.bill > bill, "servi et facturé")


func test_leak_all_night_costs_once() -> void:
	var sim := _sim()
	_to_night(sim)
	var g := sim.guests[0] if not sim.guests.is_empty() else _sleeper(sim, sim.rooms[0], false)
	var before := g.satisfaction
	sim.incidents.start(sim, _incident(&"leak"), g.room)
	while not sim.day_over:
		sim.tick(30.0)
	var lost := before - g.satisfaction - (sim.rules.noise_penalty if g.notes.has("voisins bruyants") else 0.0)
	check(is_equal_approx(lost, _incident(&"leak").night_penalty), "pas de perte minute par minute (%s)" % lost)


## Les parties en ligne d'avant : ni chantiers, ni nuit, bilan du soir affiché.
func test_old_save_still_opens() -> void:
	var sim := _sim()
	sim._end_day()
	var data := SaveGame.encode(sim)
	data["objects"] = data["objects"].filter(func(o: Dictionary) -> bool: return o["class"] != &"Works") if data["objects"][-1]["class"] == &"Works" else data["objects"]
	for entry: Dictionary in data["objects"]:
		for field: StringName in [&"works", &"night", &"closed", &"absent", &"calmed", &"specialty"]:
			entry["fields"].erase(field)
		if entry["class"] == &"Staff":
			entry["fields"][&"trained_tonight"] = true
	data["objects"][0]["fields"][&"minute"] = HotelSim.DAY_END
	var old := SaveGame.decode(data)
	check(old.day_over and old.works.jobs.is_empty(), "relue")
	old.start_next_day()
	old.tick(600.0)
	check(old.day == 2 and not old.day_over, "et elle continue")
