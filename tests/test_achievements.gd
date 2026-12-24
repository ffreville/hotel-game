class_name TestAchievements
extends TestCase
## Succès : conditions, enregistrement, et rien qui change la partie.


func _sim() -> HotelSim:
	var sim := StartedHotel.make(1)
	sim.incidents.planned.clear()
	return sim


func test_a_new_hotel_has_earned_nothing() -> void:
	var sim := _sim()
	for entry in Achievements.LIST:
		check(not Achievements.reached(sim, entry["id"]), "déjà gagné au départ : %s" % entry["title"])


func test_ids_are_unique_and_texts_short() -> void:
	var ids := Achievements.LIST.map(func(e: Dictionary) -> StringName: return e["id"])
	for id: StringName in ids:
		check_eq(ids.count(id), 1, "identifiant en double : %s" % id)
	for entry in Achievements.LIST:
		check(entry["text"].length() <= 36, "texte trop long : %s" % entry["text"])


func test_each_condition() -> void:
	var cases := {
		&"first": func(s: HotelSim) -> void: s.records["served"] = 1,
		&"five": func(s: HotelSim) -> void: s.today["reviews"].append({"stars": 5}),
		&"calm": func(s: HotelSim) -> void: s.records["streak"] = 1,
		&"full": func(s: HotelSim) -> void: s.records["full"] = 1,
		&"rush": func(s: HotelSim) -> void: s.today["meals"] = 8,
		&"profit": func(s: HotelSim) -> void:
			s.today["income"] = 200
			s.day_over = true,
		&"hush": func(s: HotelSim) -> void: s.records["hushed"] = 1,
		&"snack": func(s: HotelSim) -> void: s.records["night_meals"] = 1,
		&"mouse": func(s: HotelSim) -> void: s.records["mice"] = 1,
		&"critic": func(s: HotelSim) -> void: s.records["critic"] = 4,
		&"handy": func(s: HotelSim) -> void: s.records["fixed"] = 40,
		&"wing": func(s: HotelSim) -> void: s.shop.open_room(s, 6, Catalog.DOUBLE),
		&"comfort": func(s: HotelSim) -> void: s.rooms[0].upgrades.assign([s.shop.types[0], s.shop.types[1], s.shop.types[2]]),
		&"expert": func(s: HotelSim) -> void: s.cook().skills[0] = s.rules.training_max,
		&"back": func(s: HotelSim) -> void:
			s.records["in_red"] = 1
			s.money = 500,
		&"rich": func(s: HotelSim) -> void: s.money = 3000,
		&"week": func(s: HotelSim) -> void: s.records["streak"] = 7,
		&"trio": func(s: HotelSim) -> void: s.rating.stars = 3,
		&"twelve": func(s: HotelSim) -> void:
			for lot in range(6, 12):
				s.shop.open_room(s, lot, Catalog.DOUBLE),
		&"home": func(s: HotelSim) -> void: s.records["welcomed"] = 1,
		&"friend": func(s: HotelSim) -> void: s.records["old_friend"] = 4,
		&"care": func(s: HotelSim) -> void: s.records["requests"] = 10,
		&"cat": func(s: HotelSim) -> void: s.records["cat_days"] = 7,
		&"debt": func(s: HotelSim) -> void: s.hotel = Catalog.INN,
		&"mop": func(s: HotelSim) -> void: s.records["mopped"] = 50,
		&"inn": func(s: HotelSim) -> void:
			s.hotel = Catalog.INN
			s.records["restored"] = 1,
		&"nanny": func(s: HotelSim) -> void: s.records["kids"] = 30,
		&"resort": func(s: HotelSim) -> void:
			s.hotel = Catalog.RESORT
			s.records["restored"] = 1,
		&"city": func(s: HotelSim) -> void:
			s.hotel = Catalog.CITY
			s.records["restored"] = 1,
		&"palace": func(s: HotelSim) -> void: s.rating.stars = 5,
	}
	check_eq(cases.size(), Achievements.LIST.size(), "chaque succès a son cas")
	for id: StringName in cases:
		var sim := _sim()
		(cases[id] as Callable).call(sim)
		check(Achievements.reached(sim, id), "pas gagné : %s" % id)
	var hired := _sim()
	hired.rating.stars = 3
	hired.records["crew"] = 4
	check(not Achievements.reached(hired, &"trio"), "à trois, mais après avoir été quatre")


func test_progress() -> void:
	var sim := _sim()
	var text := func(id: StringName) -> String:
		return Achievements.progress_text(sim, Achievements.LIST.filter(func(e: Dictionary) -> bool: return e["id"] == id)[0])
	sim.records["fixed"] = 23
	sim.money = -20
	check_eq([text.call(&"handy"), text.call(&"twelve"), text.call(&"palace")], ["23/40", "6/12", "1/5"], "compteurs")
	check_eq([text.call(&"rich"), text.call(&"back"), text.call(&"mouse")], ["0/3000", "", ""], "caisse vide, et rien à compter")
	sim.records["in_red"] = 1
	sim.money = 900
	check_eq([text.call(&"back"), text.call(&"rich")], ["500/500", "900/3000"], "plafonné au but")
	check_eq(text.call(&"trio"), "1/3", "à trois")
	sim.records["crew"] = 4
	check_eq(text.call(&"trio"), "", "hors de portée à quatre")
	for entry in Achievements.LIST:
		check(entry.has("goal") or Achievements.progress(sim, entry["id"]) == -1, "compteur sans but : %s" % entry["id"])


func test_the_game_feeds_the_records() -> void:
	var sim := _sim()
	for id: String in ["mouse", "noise", "leak"]:
		var incident_data: IncidentData = load("res://data/incidents/%s.tres" % id)
		sim.incidents.start(sim, incident_data, sim.rooms[0] if id != "mouse" else null)
		sim.incidents.fix(sim, sim.incidents.active[0])
	check_eq([sim.record("fixed"), sim.record("mice"), sim.record("hushed")], [3, 1, 1], "problèmes réglés")
	sim.restaurant.feed(sim, sim.guests[0])
	check_eq(sim.record("night_meals"), 0, "un repas de jour")
	sim.night = true
	sim.restaurant.feed(sim, sim.guests[0])
	check_eq(sim.record("night_meals"), 1, "un repas de nuit")


func test_streak_stops_with_a_lost_guest() -> void:
	var sim := _sim()
	sim.records["streak"] = 3
	sim.money = -5000
	while not sim.day_over:
		sim.tick(30.0)
	check(sim.totals["reviews"] > 0 and not Achievements.reached(sim, &"first"), "un client parti seul n'est pas encaissé")
	check(sim.today["lost"] > 0, "sans rien faire, on perd des clients")
	check_eq([sim.record("streak"), sim.record("in_red")], [0, 1], "série finie, caisse vide retenue")


func test_records_are_saved_and_old_games_still_open() -> void:
	var sim := _sim()
	sim.records["fixed"] = 12
	var data := SaveGame.encode(sim)
	check_eq(SaveGame.decode(data).record("fixed"), 12, "gardés avec la partie")
	# Une partie enregistrée avant les succès n'a pas ce champ.
	for entry: Dictionary in data["objects"]:
		entry["fields"].erase(&"records")
	check_eq(SaveGame.decode(data).record("fixed"), 0, "ancienne partie : à zéro")


func test_unlocked_once_and_kept() -> void:
	var path := "user://test_succes_%d.cfg" % OS.get_process_id()
	var sim := _sim()
	sim.money = 3000
	var achievements := Achievements.new(path)
	check_eq(achievements.check(sim).map(func(e: Dictionary) -> StringName: return e["id"]), [&"rich"], "annoncé une fois")
	check(achievements.check(sim).is_empty(), "pas deux")
	check_eq(Achievements.new(path).unlocked, [&"rich"] as Array[StringName], "gardé pour toutes les parties")
	DirAccess.remove_absolute(path)
