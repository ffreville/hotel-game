extends TestCase
## Tests de la fatigue, des caractères, des formations et des embauches.


func _sim(real: bool = false) -> HotelSim:
	var crew: Array[StaffData] = StartedHotel.crew() if real else ([] as Array[StaffData])
	return HotelSim.new(HotelRules.new(), Catalog.room_types(), Catalog.guest_types(), 1, [], [], crew, Catalog.candidates())


func _evening(money: int = 1000) -> HotelSim:
	var sim := _sim(true)
	sim._end_day()
	sim.money = money
	return sim


func test_work_and_walking_tire_but_waiting_does_not() -> void:
	var sim := _sim()
	sim.tick(120.0)
	check_eq(sim.cook().energy, 100.0, "attendre ne fatigue pas, et ne repose pas")
	sim.order(sim.cook(), Staff.Task.COOK)
	sim.tick(20.0)
	check(sim.cook().energy < 100.0, "cuisiner fatigue")


func test_tired_staff_work_slower() -> void:
	var sim := _sim()
	var noe := sim.cook()
	var fresh := noe.duration(10.0, Staff.Task.COOK, sim.rules)
	noe.energy = sim.rules.tired_below
	check_eq(noe.duration(10.0, Staff.Task.COOK, sim.rules), fresh, "pas de perte au-dessus du seuil")
	noe.energy = 0.0
	check(is_equal_approx(noe.duration(10.0, Staff.Task.COOK, sim.rules), fresh / sim.rules.exhausted_speed), "bien plus lent à bout de forces")
	sim.order(noe, Staff.Task.COOK)
	sim.tick(60.0)
	check_eq(sim.restaurant.plates, sim.rules.plates_per_batch, "mais le travail se fait quand même")


func test_break_needs_an_order_and_restores_energy() -> void:
	var sim := _sim()
	var lou := sim.housekeeper()
	check(sim.order(lou, Staff.Task.BREAK) != "", "refusée en pleine forme")
	lou.energy = 20.0
	sim.tick(60.0)
	check_eq(lou.energy, 20.0, "aucune pause sans ordre")
	check_eq(sim.order(lou, Staff.Task.BREAK), "", "pause demandée")
	sim.tick(40.0)
	check(lou.queue.is_empty(), "pause finie")
	check(absf(lou.energy - 20.0 - sim.rules.break_energy) < 2.0, "énergie rendue (%s)" % lou.energy)


func test_one_break_at_a_time() -> void:
	var sim := _sim()
	for s in sim.staff:
		s.energy = 20.0
		sim.order(s, Staff.Task.BREAK)
	var most := 0
	for i in 240:
		sim.tick(0.5)
		most = maxi(most, sim.staff.filter(func(s: Staff) -> bool: return s.on_break()).size())
	check_eq(most, 1, "jamais deux en pause ensemble")
	check(sim.staff.all(func(s: Staff) -> bool: return s.queue.is_empty() and s.energy > 50.0), "mais chacun a eu la sienne")


func test_night_restores_part_of_the_energy() -> void:
	var sim := _sim()
	sim.cook().energy = 10.0
	sim._end_day()
	check_eq(sim.cook().energy, 10.0 + sim.rules.night_energy, "une nuit ne suffit pas toujours")
	check_eq(sim.housekeeper().energy, 100.0, "jamais plus de 100")


func test_characters_change_the_work() -> void:
	var sim := _sim(true)
	check(sim.cook().duration(10.0, Staff.Task.COOK, sim.rules) < 10.0, "Noé cuisine vite")
	sim.set_post(sim.housekeeper(), Staff.Post.NONE)
	check(sim.housekeeper().duration(10.0, Staff.Task.CLEAN, sim.rules) > 10.0, "Lou prend son temps")
	var room := sim.rooms[0]
	room.state = Room.State.DIRTY
	sim.order(sim.housekeeper(), Staff.Task.TAKE)
	sim.order(sim.housekeeper(), Staff.Task.CLEAN, room)
	sim.tick(120.0)
	check(room.care > 0.0, "et laisse une chambre impeccable")
	var g := Guest.new(Catalog.guest_types()[0])
	g.room = room
	room.guest = g
	sim._check_in(g)
	check(g.notes.has("chambre impeccable") and room.care == 0.0, "le client suivant en profite, une fois")


func test_training_takes_time() -> void:
	var sim := _evening()
	sim.start_next_day()
	sim.guests.clear()
	var lou := sim.housekeeper()
	var before := lou.duration(10.0, Staff.Task.CLEAN, sim.rules)
	sim.shelf -= 1
	lou.clean_linen = 1
	sim.order(lou, Staff.Task.TAKE)
	var linen := sim.linen_total()
	check_eq(sim.team.train(sim, lou, Staff.Skill.CLEAN), "", "formation en pleine journée")
	check_eq(sim.money, 1000 - sim.rules.training_price, "payée")
	check(lou.absent and lou.queue.is_empty() and lou.clean_linen == 0, "partie, les mains vides")
	check_eq(sim.linen_total(), linen, "ses draps sont rangés")
	check(sim.order(lou, Staff.Task.TAKE) != "", "aucun ordre pendant ce temps")
	check(sim.team.train(sim, lou, Staff.Skill.DESK) != "", "une formation à la fois")
	sim.tick(sim.rules.training_hours * 60.0 - 5.0)
	check(lou.absent, "pas encore revenue")
	sim.tick(10.0)
	check(not lou.absent and lou.skills[1] == 1, "revenue, un niveau de plus")
	check(lou.duration(10.0, Staff.Task.CLEAN, sim.rules) < before, "plus rapide")
	check(lou.energy < 100.0, "mais fatiguée")
	check_eq(sim.team.train(sim, lou, Staff.Skill.CLEAN), "", "second niveau")
	sim.works.step(sim, 9999.0)
	check(sim.team.train(sim, lou, Staff.Skill.CLEAN) != "", "deux niveaux au plus")
	check_eq(StartedHotel.crew()[1].skills[1], 0, "la partie suivante repart de zéro")


func test_hire_and_dismiss() -> void:
	var sim := _evening()
	var costs := sim.rules.daily_costs
	check_eq(sim.team.offers.size(), 3, "trois candidatures")
	var data := sim.team.offers[0]
	check_eq(sim.team.hire(sim, data), "", "embauche")
	check_eq([sim.staff.size(), sim.rules.daily_costs], [3, costs], "ni là ni payée avant son arrivée")
	check(sim.team.hire(sim, sim.team.offers[0]) != "", "la place est réservée")
	sim.works.step(sim, sim.team.notice_hours(sim, data) * 60.0)
	check_eq(sim.staff.size(), 4, "à quatre")
	check_eq(sim.rules.daily_costs, costs + data.wage, "salaire dans les charges")
	check(sim.team.hire(sim, sim.team.offers[0]) != "", "pas de cinquième")
	sim.start_next_day()
	sim.guests.clear()
	var new_one := sim.staff[3]
	sim.order(new_one, Staff.Task.COOK)
	sim.tick(40.0)
	check(sim.restaurant.plates > 0, "travaille comme les autres")
	sim._end_day()
	check(not sim.team.offers.has(data), "ne postule plus")
	check(sim.team.dismiss(sim, sim.cook()) != "", "l'équipe de départ reste")
	check_eq(sim.team.dismiss(sim, new_one), "", "départ")
	check_eq(sim.staff.size(), 3, "à trois")
	check_eq(sim.rules.daily_costs, costs, "salaire en moins")
