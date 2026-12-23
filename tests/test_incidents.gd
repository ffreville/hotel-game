extends TestCase
## Tests des pannes et imprévus.

const LEAK: IncidentData = preload("res://data/incidents/leak.tres")
const BULB: IncidentData = preload("res://data/incidents/bulb.tres")
const WASHER: IncidentData = preload("res://data/incidents/washer.tres")
const STOVE: IncidentData = preload("res://data/incidents/stove.tres")
const BLACKOUT: IncidentData = preload("res://data/incidents/blackout.tres")
const MOUSE: IncidentData = preload("res://data/incidents/mouse.tres")


func _sim() -> HotelSim:
	return HotelSim.new(HotelRules.new(), Catalog.room_types(), Catalog.guest_types(), 1)


func _guest(sim: HotelSim, room: int) -> Guest:
	var t := GuestTypeData.new()
	t.title = "Test"
	var g := Guest.new(t)
	sim._settle(g, sim.rooms[room])
	return g


func test_leak_needs_tools_then_cleaning() -> void:
	var sim := _sim()
	var room := sim.rooms[1]
	var leak := sim.incidents.start(sim, LEAK, room)
	var lou := sim.housekeeper()
	sim.order(lou, Staff.Task.REPAIR, leak)
	sim.tick(60.0)
	check(room.blocked(), "sans outils, pas de réparation")
	sim.order(lou, Staff.Task.TOOLS)
	sim.order(lou, Staff.Task.REPAIR, leak)
	var money := sim.money
	sim.tick(80.0)
	check(room.incident == null, "fuite réparée")
	check_eq(room.state, Room.State.DIRTY, "la chambre est à refaire")
	check_eq(sim.money, money - LEAK.cost, "pièces payées")


func test_leak_blocks_key_and_cleaning() -> void:
	var sim := _sim()
	var room := sim.rooms[0]
	var g := Guest.new(GuestTypeData.new())
	g.arrival_minute = sim.minute
	sim.guests.append(g)
	sim.tick(1.0)
	sim.assign(g, room)
	check(sim.can_be_served(g), "chambre prête")
	sim.incidents.start(sim, LEAK, room)
	check(not sim.can_be_served(g), "pas de clé pour une chambre inondée")
	room.state = Room.State.DIRTY
	check(sim.order(sim.housekeeper(), Staff.Task.CLEAN, room) != "", "pas de ménage avant réparation")


func test_relocation() -> void:
	var sim := _sim()
	var g := _guest(sim, 0)
	check(sim.relocate(g, sim.rooms[3]) != "", "sans panne, on ne reloge pas")
	sim.incidents.start(sim, LEAK, sim.rooms[0])
	sim.tick(20.0)
	check(g.satisfaction < sim.rules.base_satisfaction, "la fuite agace le client")
	sim.rooms[3].state = Room.State.DIRTY
	check(sim.relocate(g, sim.rooms[3]) != "", "pas dans une chambre sale")
	sim.rooms[3].state = Room.State.READY
	check_eq(sim.relocate(g, sim.rooms[3]), "", "relogé")
	sim.tick(30.0)
	check_eq(g.state, Guest.State.IN_ROOM, "installé")
	check_eq(g.room, sim.rooms[3], "dans la 104")
	check_eq(sim.rooms[0].guest, null, "la 101 est vide")
	check_eq(sim.rooms[0].state, Room.State.DIRTY, "et à refaire")


func test_broken_washer_pauses_and_refuses() -> void:
	var sim := _sim()
	sim.washer.start(2, 50.0)
	var washer := sim.incidents.start(sim, WASHER)
	sim.tick(60.0)
	check_eq(sim.washer.minutes_left, 50.0, "le cycle est arrêté")
	var lou := sim.housekeeper()
	sim.order(lou, Staff.Task.WASHER)
	sim.tick(1.0)
	check(lou.queue.is_empty(), "Lou refuse de s'en servir")
	lou.has_tools = true
	sim.order(lou, Staff.Task.REPAIR, washer)
	sim.tick(100.0)
	check(sim.washer.done(), "réparé, le cycle reprend et finit")


func test_blackout_stops_everything() -> void:
	var sim := _sim()
	sim.dryer.start(1, 30.0)
	var fuse := sim.incidents.start(sim, BLACKOUT)
	sim.order(sim.cook(), Staff.Task.COOK)
	sim.tick(40.0)
	check_eq(sim.dryer.minutes_left, 30.0, "sèche-linge arrêté")
	check_eq(sim.restaurant.plates, 0, "pas de cuisine")
	sim.order(sim.cook(), Staff.Task.REPAIR, fuse)
	sim.tick(30.0)
	check(not sim.incidents.power_out(), "courant rétabli sans outils")


func test_mouse_can_be_caught() -> void:
	var sim := _sim()
	var mouse := sim.incidents.start(sim, MOUSE)
	sim.tick(60.0)
	sim.order(sim.receptionist(), Staff.Task.REPAIR, mouse)
	sim.tick(40.0)
	check(sim.incidents.active.is_empty(), "souris attrapée")


func test_only_one_toolbox() -> void:
	var sim := _sim()
	sim.order(sim.housekeeper(), Staff.Task.TOOLS)
	sim.tick(20.0)
	sim.order(sim.cook(), Staff.Task.TOOLS)
	sim.tick(20.0)
	check(sim.housekeeper().has_tools and not sim.cook().has_tools, "une seule caisse")
	sim.order(sim.housekeeper(), Staff.Task.TOOLS)
	sim.tick(20.0)
	check(sim.tools_available(), "second clic : outils reposés")


func test_same_breakdown_never_doubles() -> void:
	var sim := _sim()
	check(sim.incidents.start(sim, STOVE) != null, "première panne")
	check(sim.incidents.start(sim, STOVE) == null, "pas deux fois le même appareil")
	for i in 6:
		sim.incidents.start(sim, BULB)
	check(sim.incidents.start(sim, LEAK) == null, "six chambres touchées, pas de septième")


func test_night_with_a_leak_hurts() -> void:
	var sim := _sim()
	var g := _guest(sim, 0)
	sim.incidents.start(sim, LEAK, sim.rooms[0])
	var before := g.satisfaction
	sim._end_day()
	check_eq(g.satisfaction, before - LEAK.night_penalty, "mauvaise nuit")
	check(sim.rooms[0].blocked(), "la panne est toujours là le lendemain")


func test_critic_weighs_more() -> void:
	var drops: Array[float] = []
	for critic: bool in [false, true]:
		var sim := _sim()
		var g := _guest(sim, 0)
		g.critic = critic
		g.satisfaction = 20.0
		sim._leave_review(g)
		drops.append(sim.rules.start_reputation - sim.reputation)
	check(drops[1] > drops[0] * 2.0, "un mauvais avis de critique fait bien plus mal")
