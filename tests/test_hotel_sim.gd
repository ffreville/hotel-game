extends TestCase
## Tests de la simulation. Les règles sont celles par défaut du script, pour
## que les réglages de data/rules.tres ne cassent pas les tests.


func _sim(seed_value: int = 1) -> HotelSim:
	return HotelSim.new(HotelRules.new(), Catalog.room_types(), Catalog.guest_types(), seed_value)


func _type(size: int = 1, standing: int = 1, noisy: bool = false, light: bool = false) -> GuestTypeData:
	var t := GuestTypeData.new()
	t.title = "Test"
	t.party_size = size
	t.standing = standing
	t.noisy = noisy
	t.light_sleeper = light
	t.budget = 100
	return t


func _arrive(sim: HotelSim, type: GuestTypeData) -> Guest:
	var g := Guest.new(type)
	g.satisfaction = sim.rules.base_satisfaction
	g.arrival_minute = sim.minute
	sim.guests.append(g)
	sim.tick(1.0)
	return g


func test_every_spot_is_reachable() -> void:
	var sim := _sim()
	for row in HotelMap.PLAN:
		check_eq(row.length(), HotelMap.SIZE.x, "largeur du plan")
	var spots: Array[Vector2i] = [
		HotelMap.DESK_STAFF, HotelMap.DESK_GUEST, HotelMap.SHELF_SPOT, HotelMap.WASHER_SPOT,
		HotelMap.DRYER_SPOT, HotelMap.BIN_SPOT, HotelMap.REST_SPOT]
	spots.append_array(HotelMap.LOBBY_SPOTS)
	for room in sim.rooms:
		spots.append(room.work_spot())
		spots.append(room.stay_spot())
	for spot in spots:
		check(sim.map.reachable(HotelMap.ENTRANCE, spot), "case %s accessible" % spot)


func test_arrival_gets_room_once_assigned() -> void:
	var sim := _sim()
	var g := _arrive(sim, _type())
	sim.tick(20.0)
	check_eq(g.state, Guest.State.LOBBY, "sans chambre, le client attend")
	check_eq(sim.assign(g, sim.rooms[0]), "", "attribution acceptée")
	sim.tick(40.0)
	check_eq(g.state, Guest.State.IN_ROOM, "le client est dans sa chambre")
	check_eq(sim.rooms[0].state, Room.State.OCCUPIED, "la chambre est occupée")


func test_assignment_rules() -> void:
	var sim := _sim()
	var family := _arrive(sim, _type(4))
	check(sim.assign(family, sim.rooms[0]) != "", "une famille ne tient pas dans une simple")
	check_eq(sim.assign(family, sim.rooms[2]), "", "la familiale convient")
	var other := _arrive(sim, _type())
	check(sim.assign(other, sim.rooms[2]) != "", "chambre déjà attribuée")


func test_nobody_at_desk_means_waiting() -> void:
	var sim := _sim()
	sim.rooms[1].state = Room.State.DIRTY
	sim.order(sim.receptionist(), Staff.Task.CLEAN, sim.rooms[1])
	sim.tick(5.0)
	var type := _type()
	type.patience = 300.0
	var g := _arrive(sim, type)
	sim.assign(g, sim.rooms[0])
	sim.tick(25.0)
	check_eq(g.state, Guest.State.LOBBY, "personne à l'accueil : le client attend")
	sim.tick(90.0)
	check_eq(g.state, Guest.State.IN_ROOM, "la réception revient à son poste toute seule")


func test_guest_waits_for_dirty_room() -> void:
	var sim := _sim()
	sim.rooms[0].state = Room.State.DIRTY
	var g := _arrive(sim, _type())
	sim.assign(g, sim.rooms[0])
	sim.order(sim.housekeeper(), Staff.Task.CLEAN, sim.rooms[0])
	sim.tick(20.0)
	check_eq(g.state, Guest.State.LOBBY, "chambre pas prête")
	sim.tick(60.0)
	check_eq(g.state, Guest.State.IN_ROOM, "chambre faite, client installé")


func test_impatient_guest_leaves_and_frees_room() -> void:
	var sim := _sim()
	sim.rooms[0].state = Room.State.DIRTY
	var g := _arrive(sim, _type())
	sim.assign(g, sim.rooms[0])
	sim.tick(130.0)
	check_eq(sim.totals["lost"], 1, "client perdu")
	check_eq(sim.rooms[0].guest, null, "chambre libérée")
	check(sim.reputation < 3.0, "la réputation baisse")


func test_linen_goes_full_circle() -> void:
	var sim := _sim()
	var total := sim.linen_total()
	var maid := sim.housekeeper()
	sim.rooms[0].state = Room.State.DIRTY
	sim.order(maid, Staff.Task.CLEAN, sim.rooms[0])
	sim.tick(90.0)
	check_eq(sim.rooms[0].state, Room.State.READY, "chambre prête")
	check_eq(sim.dirty_bin, 1, "draps sales au bac")
	check_eq(sim.shelf, 2, "une parure utilisée")
	sim.order(maid, Staff.Task.WASHER)
	sim.tick(75.0)
	check(sim.washer.done(), "lavage terminé")
	sim.order(maid, Staff.Task.WASHER)
	sim.tick(85.0)
	sim.order(maid, Staff.Task.DRYER)
	sim.tick(30.0)
	check_eq(sim.shelf, 3, "la parure revient sur l'étagère")
	check_eq(sim.linen_total(), total, "aucune parure perdue")


func test_no_clean_linen_no_room() -> void:
	var sim := _sim()
	sim.shelf = 0
	sim.rooms[0].state = Room.State.DIRTY
	sim.order(sim.housekeeper(), Staff.Task.CLEAN, sim.rooms[0])
	sim.tick(60.0)
	check_eq(sim.rooms[0].state, Room.State.DIRTY, "sans draps, la chambre reste à faire")
	check(sim.housekeeper().queue.is_empty(), "l'ordre est abandonné")


func test_cancel_releases_room() -> void:
	var sim := _sim()
	var room := sim.rooms[0]
	room.state = Room.State.DIRTY
	sim.order(sim.housekeeper(), Staff.Task.CLEAN, room)
	sim.tick(30.0)
	check_eq(room.worker, sim.housekeeper(), "chambre en cours")
	sim.cancel_order(sim.housekeeper(), 0)
	check_eq(room.worker, null, "chambre relâchée")
	check_eq(room.state, Room.State.DIRTY, "toujours à faire")


func test_noise_only_through_shared_wall() -> void:
	for pair: Array in [[1, true], [3, false], [2, false]]:
		var sim := _sim()
		var sleeper := Guest.new(_type(1, 1, false, true))
		var snorer := Guest.new(_type(1, 1, true))
		sim._settle(sleeper, sim.rooms[0])
		sim._settle(snorer, sim.rooms[pair[0]])
		sim._end_day()
		check_eq(sim.today["noise"], 1 if pair[1] else 0, "bruit depuis la chambre %d" % sim.rooms[pair[0]].number)


func test_stay_refresh() -> void:
	for done: bool in [true, false]:
		var sim := _sim()
		var g := Guest.new(_type())
		sim._settle(g, sim.rooms[0])
		g.out_minute = sim.minute + 1.0
		g.back_minute = sim.minute + 120.0
		var before := g.satisfaction
		sim.tick(30.0)
		check(sim.rooms[0].needs_refresh, "chambre à rafraîchir")
		if done:
			sim.order(sim.housekeeper(), Staff.Task.CLEAN, sim.rooms[0])
		sim.tick(150.0)
		check_eq(g.state, Guest.State.IN_ROOM, "client rentré")
		check_eq(g.satisfaction > before, done, "satisfaction selon le ménage")
		check(not sim.rooms[0].needs_refresh, "remis à zéro")


## Partie complète avec des ordres au hasard : rien ne doit se perdre.
func test_random_games_keep_invariants() -> void:
	for seed_value in 25:
		var sim := Catalog.new_sim(seed_value)
		var total := sim.linen_total()
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		while not sim.finished:
			var who := sim.staff[rng.randi_range(0, 1)]
			if rng.randf() < 0.3:
				sim.order(who, rng.randi_range(0, 3) as Staff.Task, sim.rooms[rng.randi_range(0, 5)])
			if rng.randf() < 0.1:
				sim.cancel_order(who, rng.randi_range(0, 3))
			for g in sim.unassigned_guests():
				sim.assign(g, sim.rooms[rng.randi_range(0, 5)])
			sim.tick(5.0)
			if sim.linen_total() != total:
				check(false, "parure perdue (graine %d, jour %d)" % [seed_value, sim.day])
				return
			for room in sim.rooms:
				if room.guest != null and room.guest.room != room:
					check(false, "chambre et client désaccordés (graine %d)" % seed_value)
					return
			if sim.day_over:
				sim.start_next_day()
		check_eq(sim.day, sim.rules.days, "partie terminée")
		sim.dispose()
