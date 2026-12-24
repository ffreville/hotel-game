extends TestCase
## Postes, places limitées, poubelle et actions grisées du menu.


func _sim() -> HotelSim:
	var sim := StartedHotel.make(1)
	sim.incidents.planned.clear()
	return sim


func _reason(sim: HotelSim, who: Staff, target: Variant, id: StringName) -> String:
	for entry in ActionList.for_target(sim, who, target):
		if entry["id"] == id:
			return entry["reason"]
	return "absente"


func test_everyone_starts_at_a_post() -> void:
	var sim := _sim()
	check_eq(sim.staff.map(func(s: Staff) -> int: return s.post), [Staff.Post.DESK, Staff.Post.CLEAN, Staff.Post.KITCHEN], "postes du premier matin")


func test_places_are_limited() -> void:
	var sim := _sim()
	check(sim.set_post(sim.cook(), Staff.Post.DESK) != "", "une seule personne à l'accueil")
	check_eq(sim.cook().post, Staff.Post.KITCHEN, "Noé reste en cuisine")
	check_eq(sim.set_post(sim.cook(), Staff.Post.CLEAN), "", "deux au ménage")
	check(sim.set_post(sim.receptionist(), Staff.Post.CLEAN) != "", "pas trois")
	for s in sim.staff:
		check_eq(sim.set_post(s, Staff.Post.NONE), "", "tout le monde peut être sans poste")
	check_eq(sim.set_post(sim.cook(), Staff.Post.DESK), "", "la place est libre")


func test_post_limits_orders_and_speeds_work() -> void:
	var sim := _sim()
	var noe := sim.cook()
	check(sim.order(noe, Staff.Task.TAKE) != "", "la cuisine ne prend pas de draps")
	check_eq(sim.order(noe, Staff.Task.COOK), "", "mais cuisine")
	var quick := noe.duration(10.0, Staff.Task.COOK, sim.rules)
	sim.set_post(noe, Staff.Post.NONE)
	check(noe.duration(10.0, Staff.Task.COOK, sim.rules) > quick, "sans poste : moins vite")
	check(noe.has_order(Staff.Task.COOK), "l'ordre en cours reste permis")
	check_eq(sim.order(noe, Staff.Task.TAKE), "", "et tout est possible")
	sim.set_post(noe, Staff.Post.REPAIR)
	check(noe.queue.is_empty(), "un nouveau poste annule les ordres interdits")


func test_anyone_can_put_things_back() -> void:
	var sim := _sim()
	var noe := sim.cook()
	noe.dirty_linen = 2
	noe.has_tools = true
	check_eq(sim.order(noe, Staff.Task.DROP), "", "déposer le linge")
	check_eq(sim.order(noe, Staff.Task.TOOLS), "", "reposer les outils")
	check_eq(sim.order(noe, Staff.Task.BREAK) != "" and noe.allowed(Staff.Task.BREAK), true, "la pause ne dépend pas du poste")
	sim.tick(40.0)
	check_eq([noe.dirty_linen, noe.has_tools, sim.dirty_bin], [0, false, 2], "mains vides, linge au bac")


func test_trash_makes_plates_disappear() -> void:
	var sim := _sim()
	var noe := sim.cook()
	noe.plates = 2
	check_eq(sim.order(noe, Staff.Task.TRASH), "", "ordre")
	sim.tick(30.0)
	check_eq([noe.plates, sim.restaurant.plates], [0, 0], "les assiettes ont disparu")
	check(noe.queue.is_empty(), "ordre fini")


func test_bin_is_next_to_the_sheets() -> void:
	check(HotelMap.BIN_SPOT.distance_to(HotelMap.SHELF_SPOT) <= 2.0, "bac près de l'étagère")
	check(HotelMap.TRASH_SPOT.distance_to(HotelMap.STOVE_SPOT) <= 3.0, "poubelle près du fourneau")
	var map := _sim().map
	for spot: Vector2i in [HotelMap.BIN_SPOT, HotelMap.FUSE_SPOT, HotelMap.TRASH_SPOT, HotelMap.SHELF_SPOT, HotelMap.WASHER_SPOT]:
		check(map.reachable(HotelMap.REST_SPOT, spot), "accessible %s" % spot)


## Une partie d'avant le déménagement peut avoir laissé quelqu'un là où est le bac.
func test_old_save_frees_who_stands_in_the_bin() -> void:
	var sim := _sim()
	var lou := sim.housekeeper()
	lou.teleport(Vector2i(25, 1))
	var other := sim.cook()
	other.path = [Vector2i(25, 2), Vector2i(25, 1)]
	var copy := SaveGame.decode(SaveGame.encode(sim))
	check(not copy.map.blocked(Vector2i(copy.housekeeper().pos)), "Lou est dégagée")
	check(copy.cook().path.is_empty(), "le chemin de Noé est refait")
	copy.order(copy.housekeeper(), Staff.Task.TAKE)
	copy.tick(30.0)
	check_eq(copy.housekeeper().clean_linen, 2, "et elle travaille")


func test_menu_greys_out_with_a_reason() -> void:
	var sim := _sim()
	var lou := sim.housekeeper()
	var room := sim.rooms[3]
	room.state = Room.State.DIRTY
	check_eq(_reason(sim, sim.cook(), room, &"clean"), "poste Ménage", "mauvais poste")
	check_eq(_reason(sim, lou, room, &"clean"), "prends d'abord des draps", "sans draps")
	sim.order(lou, Staff.Task.TAKE)
	check_eq(_reason(sim, lou, room, &"clean"), "", "avec des draps en route")
	check_eq(_reason(sim, lou, &"bin", &"bin"), "rien à déposer", "bac")
	check_eq(_reason(sim, sim.cook(), &"pass", &"pass"), "rien de prêt, cuisine d'abord", "passe")
	check_eq(_reason(sim, sim.cook(), &"stove", &"stove"), "", "fourneau")
	check_eq(_reason(sim, sim.cook(), &"trash", &"trash"), "rien à jeter", "poubelle")
	check(ActionList.for_target(sim, lou, sim.rooms[4]).is_empty(), "chambre prête : pas de menu")
	check_eq(_reason(sim, lou, sim.cook(), &"post1"), "complet", "accueil complet")


## Une action proposée doit être acceptée par la simulation.
func test_offered_actions_are_accepted() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var sim := StartedHotel.make(4)
	var tried := 0
	while sim.day < 4:
		var targets: Array = HotelMap.CLICK_ZONES.keys() + sim.rooms + sim.restaurant.tables + sim.guests + sim.incidents.active + sim.staff
		var who := sim.staff[rng.randi_range(0, 2)]
		var entries := ActionList.for_target(sim, who, targets[rng.randi_range(0, targets.size() - 1)])
		for entry in entries:
			if entry["reason"] != "" or entry["id"] == &"refuse" or rng.randf() < 0.5:
				continue
			var error := ""
			if entry["task"] >= 0:
				error = sim.order(who, entry["task"], entry["target"])
			elif entry["target"] is Staff:
				error = sim.set_post(entry["target"], String(entry["id"]).trim_prefix("post").to_int() as Staff.Post)
			tried += 1
			check_eq(error, "", "action %s" % entry["id"])
			break
		for g in sim.unassigned_guests():
			for room in sim.rooms:
				if sim.assign(g, room) == "":
					break
		for post in range(1, 5):
			check(sim.at_post(post as Staff.Post).size() <= sim.rules.post_places[post], "places respectées")
		sim.tick(3.0)
		if sim.day_over:
			sim.start_next_day()
	check(tried > 100, "assez d'actions essayées (%d)" % tried)


func test_menu_offers_the_missing_post() -> void:
	var sim := _sim()
	var lou := sim.housekeeper()
	check_eq(_reason(sim, lou, &"tools", &"post4"), "", "l'entretien est proposé à Lou")
	check_eq(ActionList.wanted_post(sim, lou, &"tools"), Staff.Post.REPAIR, "et annoncé en bas")
	check_eq(_reason(sim, lou, &"desk", &"post1"), "complet", "l'accueil est déjà pris")
	sim.set_post(lou, Staff.Post.NONE)
	check_eq(_reason(sim, lou, &"tools", &"post4"), "absente", "rien à changer sans poste")
	check_eq(ActionList.wanted_post(sim, lou, &"tools"), Staff.Post.NONE, "aucun poste ne manque")
