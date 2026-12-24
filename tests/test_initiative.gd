extends TestCase
## Employés autonomes : ils enchaînent, sans se gêner, et le joueur passe devant.


## Trois personnes, hôtel vide de clients, trois chambres à faire.
func _sim(auto: Array[int]) -> HotelSim:
	var sim := StartedHotel.make(4)
	sim.guests.clear()
	sim.incidents.planned.clear()
	sim.requests.planned.clear()
	for room in sim.rooms:
		room.guest = null
		room.state = Room.State.DIRTY if room.index < 3 else Room.State.READY
	sim.shelf = 6
	for i in auto:
		sim.staff[i].auto = true
	return sim


func _cleaning(who: Staff) -> Room:
	for o in who.queue:
		if o["task"] == Staff.Task.CLEAN:
			return o["target"]
	return null


func test_nobody_moves_unless_auto() -> void:
	var sim := _sim([])
	sim.tick(60.0)
	check(sim.staff.all(func(s: Staff) -> bool: return s.queue.is_empty()), "chacun attend un clic")


func test_they_chain_tasks_alone() -> void:
	var sim := _sim([1])
	sim.tick(sim.rules.initiative_minutes - 1.0)
	check(sim.housekeeper().queue.is_empty(), "un instant pour laisser faire le joueur")
	sim.tick(300.0)
	check(sim.rooms.all(func(r: Room) -> bool: return r.state == Room.State.READY), "les trois chambres sont faites")
	check(sim.receptionist().queue.is_empty() and sim.cook().queue.is_empty(), "les autres attendent")
	sim.tick(200.0)
	check_eq(sim.housekeeper().dirty_linen, 0, "linge déposé")
	check_eq(sim.dirty_bin + sim.washer.load_count + sim.dryer.load_count <= 1, true, "et lavé")


func test_never_the_same_task_twice() -> void:
	for seed_value in 6:
		var sim := StartedHotel.make(seed_value)
		for s in sim.staff:
			s.auto = true
		while sim.day < 3:
			for g in sim.unassigned_guests():
				for room in sim.rooms:
					if sim.assign(g, room) == "":
						break
			sim.tick(1.0)
			var seen := []
			for s in sim.staff:
				for o in s.queue:
					if o["target"] != null or o["task"] in Initiative.ALONE:
						var key := [o["task"], o["target"]]
						if o["task"] != Staff.Task.TOOLS:
							check(not seen.has(key), "graine %d : %s en double" % [seed_value, key])
						seen.append(key)
			if sim.day_over:
				sim.start_next_day()
		check(sim.record("served") > 0, "des clients servis")
		sim.dispose()


func test_player_order_in_someones_queue_is_respected() -> void:
	var sim := _sim([1, 2])
	var cam := sim.receptionist()
	sim.order(cam, Staff.Task.DESK)
	sim.order(cam, Staff.Task.TAKE)
	for i in 3:
		sim.order(cam, Staff.Task.CLEAN, sim.rooms[i])
	sim.tick(30.0)
	check(_cleaning(sim.housekeeper()) == null and _cleaning(sim.cook()) == null, "tout est réservé à Camille")


func test_player_takes_a_task_not_started() -> void:
	var sim := _sim([1])
	var lou := sim.housekeeper()
	sim.tick(sim.rules.initiative_minutes + 0.5)
	var room := _cleaning(lou)
	check(room != null, "Lou a choisi une chambre")
	var cam := sim.receptionist()
	cam.clean_linen = 1
	check(sim.replaced(cam, Staff.Task.CLEAN, room) == lou, "le menu dira au lieu de qui")
	check_eq(sim.ask(cam, Staff.Task.CLEAN, room), "", "Camille prend la chambre")
	check(not lou.has_order(Staff.Task.CLEAN, room), "Lou la laisse")
	sim.tick(1.0)
	check(_cleaning(lou) != null and _cleaning(lou) != room, "et en choisit aussitôt une autre")
	check(cam.has_order(Staff.Task.CLEAN, room), "Camille la garde")


func test_player_cannot_take_a_started_task() -> void:
	var sim := _sim([1])
	var lou := sim.housekeeper()
	for i in 200:
		if lou.work_left > 0.0:
			break
		sim.tick(0.5)
	var room := _cleaning(lou)
	check(room != null and lou.work_left > 0.0, "Lou fait la chambre")
	sim.receptionist().clean_linen = 1
	check(sim.order(sim.receptionist(), Staff.Task.CLEAN, room) != "", "trop tard")
	check(lou.has_order(Staff.Task.CLEAN, room), "Lou continue")


func test_player_takes_back_his_own_order_too() -> void:
	var sim := _sim([])
	var lou := sim.housekeeper()
	sim.order(lou, Staff.Task.TAKE)
	sim.order(lou, Staff.Task.CLEAN, sim.rooms[0])
	sim.order(lou, Staff.Task.CLEAN, sim.rooms[1])
	check_eq(sim.order(sim.cook(), Staff.Task.CLEAN, sim.rooms[0]), "", "Noé la reprend")
	check_eq(lou.queue.size(), 2, "Lou garde le reste")
	check(lou.has_order(Staff.Task.CLEAN, sim.rooms[1]), "dont la 102")


func test_tools_are_handed_over() -> void:
	var sim := _sim([1])
	for room in sim.rooms:
		room.state = Room.State.READY
	var leak: IncidentData = load("res://data/incidents/leak.tres")
	sim.incidents.start(sim, leak, sim.rooms[0])
	var lou := sim.housekeeper()
	sim.tick(sim.rules.initiative_minutes + 0.5)
	check(lou.has_order(Staff.Task.TOOLS) and lou.has_order(Staff.Task.REPAIR, sim.rooms[0].incident), "Lou va aux outils")
	var cam := sim.receptionist()
	check_eq(sim.ask(cam, Staff.Task.TOOLS), "", "Camille les prend")
	sim.ask(cam, Staff.Task.REPAIR, sim.rooms[0].incident)
	sim.tick(90.0)
	check(sim.rooms[0].incident == null and cam.has_tools and not lou.has_tools, "et répare")


func test_orders_go_before_own_ideas() -> void:
	var sim := _sim([1])
	var lou := sim.housekeeper()
	sim.tick(sim.rules.initiative_minutes + 0.5)
	check_eq(sim.ask(lou, Staff.Task.CLEAN, sim.rooms[2]), "", "un ordre, sans draps en main")
	check_eq(lou.queue.map(func(o: Dictionary) -> int: return o["task"]), [Staff.Task.TAKE, Staff.Task.CLEAN], "les draps d'abord")
	check(lou.queue.all(func(o: Dictionary) -> bool: return not o.get("own", false)), "ce sont des ordres")
	sim.tick(120.0)
	check_eq(sim.rooms[2].state, Room.State.READY, "la 103 est faite")
	sim.order(sim.receptionist(), Staff.Task.DESK)
	sim.set_auto(lou, false)
	check(sim.kept_orders(lou).size() == lou.queue.size(), "sans Auto, les idées pas commencées s'oublient")


func test_hired_people_are_auto_and_saved() -> void:
	var sim := Catalog.new_sim(3)
	check(not sim.receptionist().auto, "la première personne attend les clics")
	sim.team.welcome(sim, Catalog.candidates()[0])
	check(sim.staff[1].auto, "le renfort se débrouille")
	sim.set_auto(sim.staff[1], false)
	var data := SaveGame.encode(sim)
	check(not SaveGame.decode(data).staff[1].auto, "le choix est gardé")
	data["version"] = 4
	check(SaveGame.decode(data).staff[1].auto, "une partie d'avant en profite")
