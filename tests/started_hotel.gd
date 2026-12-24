class_name StartedHotel
## Hôtel déjà lancé, pour les tests : trois personnes, trois
## chambres prises, sept heures du matin. Une vraie partie commence seul et
## dans un hôtel vide (Catalog.new_sim).


static func crew() -> Array[StaffData]:
	var out: Array[StaffData] = []
	for data: StaffData in [Catalog.crew()[0], Catalog.candidates()[0], Catalog.candidates()[1]]:
		var copy: StaffData = data.duplicate()
		copy.wage = 0
		copy.specialty = out.size()
		out.append(copy)
	return out


static func make(seed_value: int) -> HotelSim:
	var rules: HotelRules = Catalog.RULES.duplicate()
	rules.start_money = 100
	rules.daily_costs = 240
	# Pas de saleté surprise au milieu d'un test (voir test_filth.gd).
	rules.mess_chance = 0.0
	var sim := HotelSim.new(rules, Catalog.room_types(), Catalog.guest_types(), seed_value, Catalog.incident_types(), Catalog.upgrade_types(), crew(), Catalog.candidates(), Catalog.star_levels())
	for room in sim.rooms.slice(0, 3):
		for type in sim.guest_types:
			if type.party_size == room.type.capacity:
				sim._settle(Guest.new(type), room)
				break
	sim._plan_day()
	return sim
