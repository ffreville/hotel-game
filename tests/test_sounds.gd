extends TestCase
## Chaque événement annoncé par la simulation a un son, et réciproquement.


func test_every_cue_has_a_usable_sound() -> void:
	var regex := RegEx.create_from_string("(?:cue\\.emit|sounds\\.play)\\((.*)\\)")
	var names := RegEx.create_from_string("&\"(\\w+)\"")
	var used := {}
	for path: String in ["res://src/sim/hotel_sim.gd", "res://src/sim/restaurant.gd", "res://src/sim/incidents.gd",
			"res://src/sim/shop.gd", "res://scenes/main/main.gd"]:
		for call_found in regex.search_all(FileAccess.get_file_as_string(path)):
			for found in names.search_all(call_found.get_string(1)):
				used[StringName(found.get_string(1))] = true
	for sound: StringName in used:
		check(SoundBox.SOUNDS.has(sound), "son manquant : %s" % sound)
	for sound: StringName in SoundBox.SOUNDS:
		check(used.has(sound), "son jamais joué : %s" % sound)
		var length := (SoundBox.SOUNDS[sound] as AudioStreamWAV).get_length()
		check(length > 0.03 and length < 2.0, "%s dure %.2f s" % [sound, length])


func test_events_are_announced() -> void:
	var sim := StartedHotel.make(3)
	var heard := {}
	sim.cue.connect(func(sound: StringName) -> void: heard[sound] = true)
	sim.order(sim.cook(), Staff.Task.COOK)
	sim.order(sim.housekeeper(), Staff.Task.DROP)
	sim.incidents.start(sim, load("res://data/incidents/mouse.tres"))
	while not sim.day_over:
		sim.tick(5.0)
	for sound: StringName in [&"plate", &"error", &"alert", &"arrival", &"lost", &"coin", &"evening"]:
		check(heard.has(sound), "%s jamais entendu en une journée" % sound)
	sim.dispose()
