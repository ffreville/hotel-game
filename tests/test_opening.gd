class_name TestOpening
extends TestCase
## Début d'une vraie partie : seul, un peu d'argent, personne dans l'hôtel.


func test_alone_in_an_empty_hotel() -> void:
	var sim := Catalog.new_sim(1)
	check_eq(sim.staff.size(), 1, "une seule personne")
	check_eq(sim.staff[0].post, Staff.Post.NONE, "qui peut tout faire")
	check_eq(sim.minute, HotelSim.OPENING, "ouverture")
	check(sim.rooms.all(func(r: Room) -> bool: return r.guest == null and r.state == Room.State.READY), "chambres vides et prêtes")
	check_eq(sim.guests.size(), sim.rules.opening_guests, "quelques arrivées")
	check(sim.guests.all(func(g: Guest) -> bool: return g.state == Guest.State.EXPECTED and g.nights == 1), "pour une nuit")
	check(sim.money > sim.daily_costs(), "de quoi passer le premier matin")
	for who: Staff in [sim.receptionist(), sim.housekeeper(), sim.cook()]:
		check_eq(who, sim.staff[0], "tout retombe sur elle")


func test_hiring_from_the_first_minute() -> void:
	var sim := Catalog.new_sim(1)
	var costs := sim.daily_costs()
	check_eq(sim.team.offers.map(func(d: StaffData) -> String: return d.name), ["Lou", "Noé", "Sacha"], "ils postulent")
	var wages := 0
	for data: StaffData in sim.team.offers.slice(0, 2):
		check_eq(sim.team.hire(sim, data), "", "embauche")
		wages += data.wage
	check(sim.team.hire(sim, sim.team.offers[0]) != "", "pas de quatrième à une étoile")
	sim.tick(sim.rules.hire_hours * 60.0 + 5.0)
	check_eq(sim.staff.map(func(s: Staff) -> Staff.Post: return s.post), [Staff.Post.NONE, Staff.Post.CLEAN, Staff.Post.KITCHEN], "chacun à son poste")
	check_eq(sim.daily_costs(), costs + wages, "salaires dans les charges")
	check(sim.money > sim.daily_costs(), "on peut se le permettre dès le premier jour")
	var homes := {}
	for s in sim.staff:
		homes[s.home] = true
	check_eq(homes.size(), 3, "chacun son coin")
	sim.rating.stars = 2
	check_eq(sim.team.hire(sim, sim.team.offers[0]), "", "une place de plus à deux étoiles")


func test_taken_post_is_not_doubled() -> void:
	var sim := Catalog.new_sim(1)
	sim.set_post(sim.staff[0], Staff.Post.KITCHEN)
	sim.team.welcome(sim, sim.team.offers[1])
	check_eq(sim.staff[1].post, Staff.Post.NONE, "la cuisine est prise")


func test_dismissing_before_dawn_does_not_save_the_wage() -> void:
	var sim := Catalog.new_sim(1)
	sim.team.welcome(sim, sim.team.offers[0])
	var costs := sim.daily_costs()
	check_eq(sim.team.dismiss(sim, sim.staff[1]), "", "renvoi")
	check(sim.team.dismiss(sim, sim.staff[0]) != "", "on ne se renvoie pas soi-même")
	check_eq(sim.daily_costs(), costs, "la journée est due")
	sim._end_day()
	sim.start_next_day()
	check(sim.daily_costs() < costs, "plus le lendemain")


func test_old_save_keeps_its_team_and_costs() -> void:
	var sim := StartedHotel.make(1)
	var data := SaveGame.encode(sim)
	data["version"] = 1
	# L'ancienne version n'écrivait pas ses propres valeurs par défaut.
	data["rules"].erase(&"daily_costs")
	var copy := SaveGame.decode(data)
	check_eq(copy.staff.size(), 3, "équipe gardée")
	check_eq(copy.daily_costs(), 240, "mêmes charges")
	check(SaveGame.READABLE.has(1), "encore lisible")
