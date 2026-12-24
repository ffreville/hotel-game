extends UiDriver
## Joue toutes les actions de repas, avec de vrais clics.

const STOVE: Vector2 = Vector2(24.5 * 16, Hud.TOP + 11.5 * 16)
const PASS: Vector2 = Vector2(25.5 * 16, Hud.TOP + 11.5 * 16)

var main: Control
var sim: HotelSim
var noe: Staff
var said: String = ""


func _ready() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	sim = GameState.sim
	noe = sim.cook()
	sim.incidents.planned.clear()
	sim.message.connect(func(text: String, _important: bool) -> void: said = text)
	await _press(main.overlay)
	GameState.paused = true
	main.selected_staff = noe
	# Les trois clients du premier matin : deux à table, un en chambre.
	sim.guests = sim.guests.filter(func(g: Guest) -> bool: return g.state == Guest.State.IN_ROOM)
	for i in sim.guests.size():
		var g := sim.guests[i]
		g.meal = Guest.Meal.PLANNED
		g.meal_is_dinner = false
		g.meal_in_room = i == 1
		g.meal_minute = sim.minute + 5.0
		g.checkout_minute = sim.minute + 10.0

	await _cook_and_take()
	await _serve_table()
	await _room_service()
	await _clear()
	await _missed()
	await _dinner()
	print("ui_meals : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Clique, puis choisit l'action du menu. Une action grisée dit pourquoi.
func _do(pos: Vector2, id: String = "") -> void:
	var reason := await _act(main, pos, id)
	if reason != "":
		said = reason


func _finish(limit: float = 120.0) -> void:
	while not noe.queue.is_empty() and limit > 0.0:
		sim.tick(1.0)
		limit -= 1.0
	await _frames(2)


func _cook_and_take() -> void:
	print("Cuisiner et prendre les assiettes")
	await _do(PASS)
	await _finish()
	_check(noe.plates == 0, "rien de prêt : « %s »" % said)
	await _do(STOVE)
	sim.tick(8.0)
	await _shot("r1_cuisine")
	await _finish()
	_check(sim.restaurant.plates == 2, "deux assiettes sur le passe")
	await _do(STOVE)
	await _finish()
	_check(sim.restaurant.plates == 4, "puis quatre")
	await _shot("r2_passe")
	await _do(PASS)
	await _finish()
	_check(noe.plates == 2 and sim.restaurant.plates == 2, "Noé en prend deux")


func _serve_table() -> void:
	print("Servir à table")
	var g := sim.guests[0]
	_check(g.state == Guest.State.AT_TABLE, "le client est à table")
	var bill := g.bill
	await _shot("r3_a_table")
	await _do(_guest_point(g))
	_check(noe.has_order(Staff.Task.FEED, g), "clic sur le client : ordre de servir")
	await _finish()
	_check(g.meal == Guest.Meal.EATING and g.bill > bill, "il mange, +%d € sur sa note" % (g.bill - bill))
	await _do(_guest_point(g))
	_check(noe.queue.is_empty(), "on ne sert pas deux fois")


func _room_service() -> void:
	print("Room service")
	var g := sim.guests[1]
	_check(g.state == Guest.State.IN_ROOM and g.meal == Guest.Meal.WAITING, "le client a sonné depuis la %d" % g.room.number)
	# Les deux fournées ont pris presque toute sa patience : on la lui rend.
	g.meal_waited = 0.0
	await _do(_room_point(g.room))
	_check(noe.has_order(Staff.Task.FEED, g), "clic sur la chambre : room service")
	await _finish()
	_check(g.meal == Guest.Meal.EATING and noe.plates == 0, "servi en chambre")
	await _shot("r4_room_service")


func _clear() -> void:
	print("Débarrasser")
	var table := sim.restaurant.tables[0]
	while not table.dirty:
		sim.tick(1.0)
	await _frames(2)
	await _shot("r5_debarrasser")
	await _do(Vector2(table.cell * 16) + Vector2(8, 10 + Hud.TOP))
	_check(noe.has_order(Staff.Task.CLEAR, table), "clic sur la table : débarrasser")
	await _finish()
	_check(table.available(), "la table est libre")


func _missed() -> void:
	print("Repas jamais servi")
	var missed: int = sim.today["meals_missed"]
	var g := Guest.new(sim.guest_types[0])
	sim._settle(g, sim.rooms[5])
	g.meal = Guest.Meal.PLANNED
	g.meal_minute = sim.minute
	sim.tick(sim.rules.meal_patience + 20.0)
	_check(sim.today["meals_missed"] > missed, "il renonce et se plaint")


func _dinner() -> void:
	print("Dîner de tout l'hôtel")
	while sim.minute < 18.6 * 60.0:
		sim.tick(5.0)
	sim.guests.clear()
	for table in sim.restaurant.tables:
		table.guest = null
		table.dirty = false
	for i in 6:
		var room := sim.rooms[i]
		var type: GuestTypeData = [sim.guest_types[0], sim.guest_types[1], sim.guest_types[2], sim.guest_types[3], sim.guest_types[1], sim.guest_types[4]][i]
		var g := Guest.new(type)
		sim._settle(g, room)
		g.meal = Guest.Meal.PLANNED
		g.meal_is_dinner = true
		g.meal_in_room = i == 5
		g.meal_minute = sim.minute
	sim.tick(18.0)
	_check(sim.restaurant.tables.all(func(t: DiningTable) -> bool: return t.guest != null), "les quatre tables sont prises")
	_check(sim.guests[4].state == Guest.State.IN_ROOM, "le cinquième groupe attend une table")
	await _shot("r6_diner")
