extends TestCase
## Clients à l'improviste : jamais annoncés, jamais plus de la moitié.


func test_some_guests_come_unannounced() -> void:
	var surprises := 0
	var announced := 0
	for seed_value in 12:
		var sim := StartedHotel.make(seed_value + 1)
		check(sim.guests.all(func(g: Guest) -> bool: return not g.surprise), "personne le premier jour")
		while not sim.day_over:
			sim.tick(10.0)
		sim.start_next_day()
		var waiting := sim.guests.filter(func(g: Guest) -> bool: return g.state == Guest.State.EXPECTED)
		var hidden := waiting.filter(func(g: Guest) -> bool: return g.surprise)
		check(hidden.size() * 2 <= waiting.size(), "au plus la moitié")
		check_eq(sim.expected_guests().size(), waiting.size() - hidden.size(), "seuls les autres sont annoncés")
		surprises += hidden.size()
		announced += sim.expected_guests().size()
		var messages: Array[String] = []
		sim.message.connect(func(text: String, _loud: bool) -> void: messages.append(text))
		while not sim.night and sim.minute < 20.5 * 60.0:
			sim.tick(10.0)
		check(hidden.all(func(g: Guest) -> bool: return g.state != Guest.State.EXPECTED), "ils arrivent avant la nuit")
		check_eq(messages.filter(func(t: String) -> bool: return "sans réservation" in t).size(), hidden.size(), "et on les voit arriver")
		sim.dispose()
	check(surprises > 0 and announced > 0, "des deux sortes : %d et %d" % [surprises, announced])
