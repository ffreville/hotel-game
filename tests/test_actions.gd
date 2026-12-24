extends TestCase
## Spécialités, poubelle et actions grisées du menu.


func _sim() -> HotelSim:
	var sim := StartedHotel.make(1)
	sim.incidents.planned.clear()
	return sim


func _reason(sim: HotelSim, who: Staff, target: Variant, id: StringName) -> String:
	for entry in ActionList.for_target(sim, who, target):
		if entry["id"] == id:
			return entry["reason"]
	return "absente"


func test_everyone_can_do_everything() -> void:
	var sim := _sim()
	for who in sim.staff:
		var room := sim.rooms[3 + sim.staff.find(who)]
		room.state = Room.State.DIRTY
		check_eq(sim.order(who, Staff.Task.CLEAN, room), "", "%s, ménage" % who.name)
		for task: Staff.Task in [Staff.Task.DESK, Staff.Task.TAKE, Staff.Task.COOK, Staff.Task.TOOLS]:
			check_eq(sim.order(who, task), "", "%s, ordre %d" % [who.name, task])


func test_specialty_is_only_faster() -> void:
	var sim := _sim()
	var tasks: Array[Staff.Task] = [Staff.Task.SERVE, Staff.Task.CLEAN, Staff.Task.COOK]
	for i in tasks.size():
		var times := sim.staff.map(func(s: Staff) -> float: return s.duration(10.0, tasks[i], sim.rules))
		check_eq(times.min(), times[i], "la bonne personne est la plus rapide (%s)" % [times])
		check(times[i] < 10.0 and times.max() <= 10.0, "les autres vont à vitesse normale")
	check(Catalog.candidates().filter(func(d: StaffData) -> bool: return d.specialty < 0).size() == 1, "une seule personne sans spécialité")


func test_anyone_can_put_things_back() -> void:
	var sim := _sim()
	var noe := sim.cook()
	noe.dirty_linen = 2
	noe.has_tools = true
	check_eq(sim.order(noe, Staff.Task.DROP), "", "déposer le linge")
	check_eq(sim.order(noe, Staff.Task.TOOLS), "", "reposer les outils")
	check_eq(sim.order(noe, Staff.Task.BREAK) != "" and noe.queue.size() == 2, true, "pas de pause en pleine forme")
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
	check_eq(_reason(sim, sim.cook(), room, &"clean"), "prends d'abord des draps", "Noé aussi peut faire le ménage")
	check_eq(_reason(sim, lou, room, &"clean"), "prends d'abord des draps", "sans draps")
	sim.order(lou, Staff.Task.TAKE)
	check_eq(_reason(sim, lou, room, &"clean"), "", "avec des draps en route")
	check_eq(_reason(sim, lou, &"bin", &"bin"), "rien à déposer", "bac")
	check_eq(_reason(sim, sim.cook(), &"pass", &"pass"), "rien de prêt, cuisine d'abord", "passe")
	check_eq(_reason(sim, sim.cook(), &"stove", &"stove"), "", "fourneau")
	check_eq(_reason(sim, sim.cook(), &"trash", &"trash"), "rien à jeter", "poubelle")
	check(ActionList.for_target(sim, lou, sim.rooms[4]).is_empty(), "chambre prête : pas de menu")


## Une action proposée doit être acceptée par la simulation.
func test_offered_actions_are_accepted() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var sim := StartedHotel.make(4)
	var tried := 0
	while sim.day < 4:
		var targets: Array = HotelMap.CLICK_ZONES.keys() + sim.rooms + sim.restaurant.tables + sim.guests + sim.incidents.active
		var who := sim.staff[rng.randi_range(0, 2)]
		var entries := ActionList.for_target(sim, who, targets[rng.randi_range(0, targets.size() - 1)])
		for entry in entries:
			if entry["reason"] != "" or entry["id"] == &"refuse" or rng.randf() < 0.5:
				continue
			var error := ""
			if entry["task"] >= 0:
				error = sim.order(who, entry["task"], entry["target"])
			tried += 1
			check_eq(error, "", "action %s" % entry["id"])
			break
		for g in sim.unassigned_guests():
			for room in sim.rooms:
				if sim.assign(g, room) == "":
					break
		sim.tick(3.0)
		if sim.day_over:
			sim.start_next_day()
	check(tried > 100, "assez d'actions essayées (%d)" % tried)
