extends TestCase
## Une partie relue doit continuer exactement comme si on ne l'avait pas quittée.

const PATH: String = "user://test_save.save"


## Joue avec un hasard fixé, pour que deux parties identiques le restent.
func _play(sim: HotelSim, seed_value: int, steps: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for step in steps:
		var who := sim.staff[rng.randi_range(0, sim.staff.size() - 1)]
		var task := rng.randi_range(0, Staff.Task.size() - 1) as Staff.Task
		var room := sim.rooms[rng.randi_range(0, sim.rooms.size() - 1)]
		match task:
			Staff.Task.CLEAN: sim.order(who, task, room)
			Staff.Task.SERVE, Staff.Task.FEED:
				for g in sim.guests:
					sim.order(who, task, g)
			Staff.Task.CLEAR:
				for table in sim.restaurant.tables:
					sim.order(who, task, table)
			Staff.Task.REPAIR:
				for incident in sim.incidents.active:
					sim.order(who, task, incident)
			_: sim.order(who, task)
		for g in sim.unassigned_guests():
			sim.assign(g, room)
		sim.tick(5.0)
		if rng.randf() < 0.02:
			sim.money += 300
			sim.shop.buy(sim, sim.shop.types[rng.randi_range(0, sim.shop.types.size() - 1)], room)
			sim.shop.build(sim, rng.randi_range(6, 11), sim.shop.buildable[0])
			sim.team.train(sim, who, Staff.Skill.CLEAN)
			if not sim.team.offers.is_empty():
				sim.team.hire(sim, sim.team.offers[0])
		if sim.day_over and rng.randf() < 0.7:
			sim.start_next_day()


func test_loaded_game_goes_on_exactly_the_same() -> void:
	for seed_value in 30:
		var sim := StartedHotel.make(seed_value)
		if seed_value % 2 == 0:
			sim.rating.stars = 4
		# Des moments variés : matin, repas, soir, plusieurs jours plus tard.
		_play(sim, seed_value, 40 + seed_value * 37)
		var bytes := var_to_bytes(SaveGame.encode(sim))
		var copy := SaveGame.decode(bytes_to_var(bytes))
		check(var_to_bytes(SaveGame.encode(copy)) == bytes, "copie fidèle (graine %d)" % seed_value)
		_play(sim, 99, 400)
		_play(copy, 99, 400)
		check(var_to_bytes(SaveGame.encode(copy)) == var_to_bytes(SaveGame.encode(sim)), "même suite (graine %d)" % seed_value)
		check_eq(copy.linen_total(), sim.linen_total(), "même linge")
		sim.dispose()
		copy.dispose()


func test_loaded_game_is_separate_from_the_catalog() -> void:
	var sim := StartedHotel.make(3)
	sim.rules.daily_costs += 50
	var copy := SaveGame.decode(SaveGame.encode(sim))
	check_eq(copy.rules.daily_costs, sim.rules.daily_costs, "charges de la partie gardées")
	copy.housekeeper().skills[1] = 2
	check_eq(StartedHotel.crew()[1].skills[1], 0, "le catalogue ne bouge pas")
	check_eq(sim.housekeeper().skills[1], 0, "l'autre partie non plus")


func test_file_and_bad_files() -> void:
	var sim := StartedHotel.make(5)
	sim.tick(300.0)
	check(SaveGame.write(PATH, sim), "écrite")
	var data := SaveGame.read(PATH)
	check_eq(data.get("day"), 1, "relue")
	check_eq(SaveGame.decode(data).minute, sim.minute, "à la même heure")
	var bytes := FileAccess.get_file_as_bytes(PATH)
	for broken: PackedByteArray in [PackedByteArray(), bytes.slice(0, 5), bytes.slice(0, bytes.size() >> 1), "n'importe quoi".to_utf8_buffer()]:
		var file := FileAccess.open(PATH, FileAccess.WRITE)
		file.store_buffer(broken)
		file.close()
		check(SaveGame.read(PATH).is_empty(), "fichier abîmé ignoré (%d octets)" % broken.size())
	data["version"] = SaveGame.VERSION + 1
	var other := FileAccess.open(PATH, FileAccess.WRITE)
	other.store_var(data)
	other.close()
	check(SaveGame.read(PATH).is_empty(), "autre version ignorée")
	DirAccess.remove_absolute(PATH)
	check(SaveGame.read(PATH).is_empty(), "pas de fichier")


func test_saving_is_quick() -> void:
	var sim := StartedHotel.make(8)
	_play(sim, 8, 900)
	var start := Time.get_ticks_usec()
	for i in 10:
		SaveGame.write(PATH, sim)
	var ms := (Time.get_ticks_usec() - start) / 10000.0
	DirAccess.remove_absolute(PATH)
	print("        sauvegarde : %.1f ms" % ms)
	check(ms < 30.0, "sans à-coup (%.1f ms)" % ms)


## Parties écrites par la version en ligne, quand l'hôtel avait un étage : des
## clients et des employés y étaient, ou étaient dans l'escalier.
func test_saves_with_an_upper_floor_still_open() -> void:
	const FOLDER := "res://tests/saves"
	for file in DirAccess.get_files_at(FOLDER):
		var sim := SaveGame.decode(SaveGame.read(FOLDER.path_join(file)))
		check_eq(sim.rooms.size(), Room.LOTS, "%s : douze chambres" % file)
		for g in sim.guests:
			if not g.state in [Guest.State.EXPECTED, Guest.State.OUT, Guest.State.GONE]:
				check(not sim.map.blocked(Vector2i(g.pos.round())), "%s : client en %s" % [file, g.pos])
		for who in sim.staff:
			check(not sim.map.blocked(Vector2i(who.pos.round())), "%s : %s en %s" % [file, who.name, who.pos])
		_play(sim, 5, 300)
		check(sim.record("served") > 0, "%s : la partie continue" % file)
		sim.dispose()
