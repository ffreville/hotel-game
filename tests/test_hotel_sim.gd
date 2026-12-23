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
		HotelMap.DESK_STAFF[0], HotelMap.DESK_STAFF[1], HotelMap.DESK_GUEST, HotelMap.SHELF_SPOT, HotelMap.WASHER_SPOT,
		HotelMap.DRYER_SPOT, HotelMap.BIN_SPOT, HotelMap.REST_SPOT,
		HotelMap.TOOLS_SPOT, HotelMap.FUSE_SPOT, HotelMap.STOVE_SPOT, HotelMap.PASS_SPOT, HotelMap.COOK_REST]
	spots.append_array(HotelMap.LOBBY_SPOTS)
	for table in sim.restaurant.tables:
		spots.append(table.seat())
		spots.append(table.serve_spot())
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
	sim.tick(20.0)
	check_eq(g.state, Guest.State.LOBBY, "sans ordre, personne ne lui remet la clé")
	check_eq(sim.order(sim.receptionist(), Staff.Task.SERVE, g), "", "ordre de service accepté")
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


func test_staff_never_act_without_orders() -> void:
	var sim := _sim()
	var maid := sim.housekeeper()
	var room := sim.rooms[0]
	room.state = Room.State.DIRTY
	maid.dirty_linen = 1
	sim.dirty_bin = 2
	sim.washer.load_count = 1
	sim.receptionist().teleport(room.work_spot())
	sim.tick(120.0)
	check_eq(maid.pos, Vector2(maid.home), "Lou ne bouge pas")
	check_eq(maid.dirty_linen, 1, "le linge porté reste en main")
	check_eq(sim.dirty_bin, 2, "aucune lessive lancée")
	check_eq(sim.washer.load_count, 1, "le lave-linge reste plein")
	check_eq(room.state, Room.State.DIRTY, "la chambre reste à faire")
	check_eq(sim.receptionist().pos, Vector2(room.work_spot()), "Camille ne retourne pas à l'accueil")


func test_cleaning_needs_linen_in_hand() -> void:
	var sim := _sim()
	sim.rooms[0].state = Room.State.DIRTY
	sim.order(sim.housekeeper(), Staff.Task.CLEAN, sim.rooms[0])
	sim.tick(90.0)
	check_eq(sim.rooms[0].state, Room.State.DIRTY, "sans draps en main, rien n'est fait")
	check(sim.housekeeper().queue.is_empty(), "l'ordre est abandonné")


func test_checkout_needs_a_click() -> void:
	var sim := _sim()
	var g := Guest.new(_type())
	sim._settle(g, sim.rooms[0])
	g.checkout_minute = sim.minute + 1.0
	sim.tick(30.0)
	check_eq(g.state, Guest.State.LOBBY, "le client attend de régler")
	sim.order(sim.receptionist(), Staff.Task.SERVE, g)
	sim.tick(30.0)
	check_eq(g.state, Guest.State.GONE, "client encaissé et parti")
	check_eq(sim.totals["reviews"], 1, "avis laissé")


func test_bill_is_paid_at_checkout() -> void:
	var sim := _sim()
	var g := _arrive(sim, _type())
	g.nights_left = 2
	sim.assign(g, sim.rooms[0])
	sim.order(sim.receptionist(), Staff.Task.SERVE, g)
	sim.tick(40.0)
	var before := sim.money
	sim._end_day()
	check_eq(sim.money, before - sim.rules.daily_costs, "rien n'est encaissé le soir")
	check_eq(g.bill, 60, "une nuit sur la note")
	sim.start_next_day()
	sim._end_day()
	check_eq(g.bill, 120, "deux nuits sur la note")
	sim.start_next_day()
	while g.state != Guest.State.LOBBY:
		sim.tick(1.0)
	before = sim.money
	sim.order(sim.receptionist(), Staff.Task.SERVE, g)
	sim.tick(30.0)
	check_eq(sim.money, before + 120, "tout est payé au départ")
	check_eq(sim.today["income"], 120, "et compté dans le bilan du jour")


func test_last_evening_settles_open_bills() -> void:
	var sim := _sim()
	sim.day = sim.rules.days
	sim._settle(Guest.new(_type()), sim.rooms[0])
	var before := sim.money
	sim._end_day()
	check_eq(sim.open_bills(), 0, "plus aucune note en cours")
	check_eq(sim.money, before + 120 - sim.rules.daily_costs, "séjours réglés le dernier soir")


func test_cancelled_service_sends_guest_back() -> void:
	var sim := _sim()
	var g := _arrive(sim, _type())
	sim.assign(g, sim.rooms[0])
	sim.tick(20.0)
	var waited := g.waited
	sim.order(sim.receptionist(), Staff.Task.SERVE, g)
	sim.tick(2.0)
	check_eq(g.state, Guest.State.AT_DESK, "client appelé")
	sim.cancel_order(sim.receptionist(), 0)
	check_eq(g.state, Guest.State.LOBBY, "retour dans le hall")
	check_eq(sim.serving, null, "comptoir libéré")
	check(g.waited >= waited and g.waited > 0.0, "son attente n'est pas effacée")


func test_two_staff_share_the_desk() -> void:
	var sim := _sim()
	sim.order(sim.housekeeper(), Staff.Task.DESK)
	sim.tick(40.0)
	check(sim.housekeeper().at_desk() and sim.receptionist().at_desk(), "les deux sont au comptoir")
	check(sim.housekeeper().pos != sim.receptionist().pos, "pas l'un sur l'autre")


func test_guest_waits_for_dirty_room() -> void:
	var sim := _sim()
	sim.rooms[0].state = Room.State.DIRTY
	var g := _arrive(sim, _type())
	sim.assign(g, sim.rooms[0])
	check(sim.order(sim.receptionist(), Staff.Task.SERVE, g) != "", "pas de clé pour une chambre sale")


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
	sim.order(maid, Staff.Task.TAKE)
	sim.order(maid, Staff.Task.CLEAN, sim.rooms[0])
	sim.order(maid, Staff.Task.DROP)
	sim.tick(90.0)
	check_eq(sim.rooms[0].state, Room.State.READY, "chambre prête")
	check_eq(sim.dirty_bin, 1, "draps sales au bac")
	check_eq(sim.shelf + maid.clean_linen, 2, "une parure utilisée")
	sim.order(maid, Staff.Task.WASHER)
	sim.tick(75.0)
	check(sim.washer.done(), "lavage terminé")
	sim.order(maid, Staff.Task.WASHER)
	sim.tick(85.0)
	sim.order(maid, Staff.Task.DRYER)
	sim.tick(30.0)
	check_eq(sim.shelf + maid.clean_linen, 3, "la parure revient sur l'étagère")
	check_eq(sim.linen_total(), total, "aucune parure perdue")


func test_no_clean_linen_no_room() -> void:
	var sim := _sim()
	sim.shelf = 0
	sim.rooms[0].state = Room.State.DIRTY
	sim.order(sim.housekeeper(), Staff.Task.TAKE)
	sim.order(sim.housekeeper(), Staff.Task.CLEAN, sim.rooms[0])
	sim.tick(60.0)
	check_eq(sim.rooms[0].state, Room.State.DIRTY, "sans draps, la chambre reste à faire")
	check(sim.housekeeper().queue.is_empty(), "l'ordre est abandonné")


func test_cancel_releases_room() -> void:
	var sim := _sim()
	var room := sim.rooms[0]
	room.state = Room.State.DIRTY
	sim.order(sim.housekeeper(), Staff.Task.TAKE)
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
			sim.order(sim.housekeeper(), Staff.Task.TAKE)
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
			var who := sim.staff[rng.randi_range(0, 2)]
			if rng.randf() < 0.3:
				var task := rng.randi_range(0, 5) as Staff.Task
				sim.order(who, task, sim.rooms[rng.randi_range(0, sim.rooms.size() - 1)] if task == Staff.Task.CLEAN else null)
			for g in sim.guests:
				if rng.randf() < 0.5 and Restaurant.can_be_fed(g):
					sim.order(who, Staff.Task.FEED, g)
				if rng.randf() < 0.5 and sim.can_be_served(g):
					sim.order(who, Staff.Task.SERVE, g)
			if rng.randf() < 0.1:
				sim.cancel_order(who, rng.randi_range(0, 3))
			if rng.randf() < 0.3:
				sim.order(who, Staff.Task.TOOLS)
				for incident in sim.incidents.active:
					sim.order(who, Staff.Task.REPAIR, incident)
				for g in sim.guests:
					if sim.can_be_relocated(g):
						sim.relocate(g, sim.rooms[rng.randi_range(0, sim.rooms.size() - 1)])
				sim.order(who, [Staff.Task.COOK, Staff.Task.PLATES][rng.randi_range(0, 1)])
			for table in sim.restaurant.tables:
				if table.dirty and rng.randf() < 0.3:
					sim.order(who, Staff.Task.CLEAR, table)
				if table.guest != null and table.guest.table != table:
					check(false, "table et client désaccordés (graine %d)" % seed_value)
			for g in sim.unassigned_guests():
				sim.assign(g, sim.rooms[rng.randi_range(0, sim.rooms.size() - 1)])
			sim.tick(5.0)
			if sim.linen_total() != total:
				check(false, "parure perdue (graine %d, jour %d)" % [seed_value, sim.day])
				return
			for room in sim.rooms:
				if room.guest != null and room.guest.room != room:
					check(false, "chambre et client désaccordés (graine %d)" % seed_value)
					return
			if sim.day_over:
				for upgrade in sim.shop.types:
					if rng.randf() < 0.3:
						if sim.shop.buy(sim, upgrade, sim.rooms[rng.randi_range(0, sim.rooms.size() - 1)]) == "":
							total += upgrade.linen
				if sim.shop.build(sim, rng.randi_range(6, 11), sim.shop.buildable[rng.randi_range(0, 3)]) == "":
					total += 1
				sim.start_next_day()
		check_eq(sim.day, sim.rules.days, "partie terminée")
		sim.dispose()
