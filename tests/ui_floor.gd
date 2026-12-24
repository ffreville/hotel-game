extends UiDriver
## Construit des chambres dans l'aile est et les fait vivre avec de vrais clics.

var main: Control
var sim: HotelSim


func _ready() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	sim = GameState.sim
	sim.incidents.planned.clear()
	sim.rating.stars = 3
	await _press(main.overlay)
	GameState.paused = true

	await _look_around()
	await _build()
	var room := sim.room_at(7)
	await _check_in(room)
	await _clean(room)
	await _repair(room)
	await _full_floor()
	print("ui_floor : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _finish(who: Staff, limit: float = 200.0) -> void:
	while not who.queue.is_empty() and limit > 0.0:
		sim.tick(1.0)
		limit -= 1.0
	await _frames(2)


func _look_around() -> void:
	print("Aile est")
	main.look_at_cell(Vector2(40, 6))
	await _shot("e1_chantier")
	await _click(_map_point(Vector2(31 * 16, 2 * 16)))
	_check(main.shop.visible and main.shop.lot == 6, "clic sur un emplacement vide : la boutique s'ouvre dessus")
	await _key(KEY_ESCAPE)
	_check(not main.shop.visible, "Échap la referme")
	_west()


func _build() -> void:
	print("Construire")
	await _morning_shop(main, 200)
	await _press_named(main.shop, "Room202")
	_check(main.shop.room == null, "202 : à construire")
	await _shot("e2_boutique")
	await _press_named(main.shop, "Build_suite")
	_check(sim.room_at(7) == null and sim.money == 200, "la suite est trop chère")
	await _press_named(main.shop, "Build_double")
	_check(sim.works.on_lot(7) != null and sim.room_at(7) == null and sim.money == 200 - Catalog.DOUBLE.build_price, "chantier lancé en 202")
	await _press_named(main.shop, "Done")
	sim.tick(600.0)
	main.look_at_cell(Vector2(40, 6))
	await _shot("e2b_travaux")
	_west()
	await _finish_works()
	_check(sim.room_at(7) != null, "double construite en 202")
	sim.money = 500
	await _key(KEY_B)
	await _press_named(main.shop, "Room202")
	await _press_named(main.shop, "Buy_bath")
	_check(sim.room_at(7).closed, "on l'améliore tout de suite")
	await _shot("e3_construite")
	_check(_overflow(main.shop).is_empty(), "tout tient à l'écran : %s" % [_overflow(main.shop)])
	await _press_named(main.shop, "Done")
	await _finish_works()
	_check(sim.room_at(7).has(&"bath"), "baignoire posée")
	sim.tick(1440.0 * 2.0 - sim.minute)
	while sim.minute > 660.0:
		if sim.day_over:
			while main.overlay.visible:
				await _press(main.overlay)
			GameState.paused = true
		sim.tick(5.0)
	sim.incidents.planned.clear()
	# Une demande de taxi retarderait le départ.
	sim.requests.planned.clear()


func _check_in(room: Room) -> void:
	print("Loger un client dans l'aile est")
	for g in sim.guests.duplicate():
		sim._release_room(g)
	sim.guests.clear()
	var g := Guest.new(sim.guest_types[1])
	g.arrival_minute = sim.minute
	sim.guests.append(g)
	sim.tick(12.0)
	await _frames(2)
	await _act_guest(main, g, "choose")
	main.look_at_cell(Vector2(40, 6))
	await _shot("e4_attribution")
	await _click(_room_point(room))
	_check(g.room == room, "sélection à l'ouest, chambre à l'est")
	_west()
	main.selected_staff = sim.receptionist()
	await _act_guest(main, g, "serve")
	await _finish(sim.receptionist())
	sim.tick(40.0)
	_check(g.state == Guest.State.IN_ROOM and g.pos.x > 29.0, "le client est dans l'aile est")


func _clean(room: Room) -> void:
	print("Ménage dans l'aile est")
	var lou := sim.housekeeper()
	main.selected_staff = lou
	room.guest.meal = Guest.Meal.NONE
	room.guest.checkout_minute = sim.minute
	sim.tick(15.0)
	await _frames(2)
	_check(room.state == Room.State.DIRTY, "le client est parti payer")
	for r in sim.rooms:
		if r != room:
			r.state = Room.State.READY
	await _frames(2)
	_check(main.hud._alerts[&"clean"]["row"].visible and main.hud._alerts[&"clean"]["label"].text.begins_with("202"), "une notification prévient")
	await _shot("e5_prevenu")
	await _act(main, Vector2(23.5 * 16, Hud.TOP + 12))
	await _press_named(main.hud, "Alert_clean")
	_check(main.camera.x > 0.0, "et y emmène")
	await _act(main, _room_point(room))
	sim.tick(30.0)
	await _shot("e6_menage")
	await _finish(lou)
	_check(room.state == Room.State.READY and lou.pos.x > 29.0, "Lou l'a faite")


func _repair(room: Room) -> void:
	print("Panne dans l'aile est")
	sim.incidents.start(sim, load("res://data/incidents/leak.tres"), room)
	var lou := sim.housekeeper()
	lou.has_tools = true
	await _frames(2)
	await _act(main, _room_point(room))
	await _finish(lou)
	_check(room.incident == null, "fuite réparée en 202")
	sim.incidents.start(sim, load("res://data/incidents/leak.tres"), sim.rooms[0])
	sim.incidents.start(sim, load("res://data/incidents/leak.tres"), room)
	await _frames(2)
	var line: Dictionary = main.hud._alerts[&"incident"]
	_check(line["label"].visible and line["label"].text.begins_with("202"), "la dernière fuite est annoncée")
	sim.incidents.active.erase(room.incident)
	room.incident = null
	await _frames(2)
	_check(line["row"].visible and not line["label"].visible, "réglée, elle ne l'est plus ; l'autre garde son icône")
	sim.incidents.active.erase(sim.rooms[0].incident)
	sim.rooms[0].incident = null


func _full_floor() -> void:
	print("Hôtel complet")
	_west()
	await _morning_shop(main, 3000)
	sim.rules.sites_max = 9
	for pair: Array in [[201, "single"], [203, "family"], [204, "suite"], [205, "double"], [206, "suite"]]:
		await _press_named(main.shop, "Room%d" % pair[0])
		await _press_named(main.shop, "Build_%s" % pair[1])
	await _shot("e6b_chantiers")
	await _press_named(main.shop, "Done")
	main.look_at_cell(Vector2(40, 6))
	await _shot("e6c_chantiers")
	await _finish_works()
	_check(sim.rooms.size() == Room.LOTS, "douze chambres")
	main.look_at_cell(Vector2(40, 6))
	await _shot("e7_complet")
	_check(sim.expected_guests().size() > 0, "%d arrivées prévues" % sim.expected_guests().size())
	_check(_overflow(main.hud).is_empty(), "rien ne dépasse : %s" % [_overflow(main.hud)])
	while sim.day < 9:
		sim.tick(60.0)
		if sim.day_over:
			sim.start_next_day()
	_check(true, "une semaine de plus")
