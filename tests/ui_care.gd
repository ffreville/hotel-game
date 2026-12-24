extends UiDriver
## Demandes spéciales et chat, avec de vrais clics.

var main: Control
var sim: HotelSim


func _ready() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	sim = GameState.sim
	await _press(main.overlay)
	GameState.paused = true
	sim.incidents.planned.clear()
	# Personne ne part tant que le test ne le demande pas.
	for g in sim.guests:
		g.out_minute = -1.0
		g.checkout_minute = -1.0

	print("Le chat")
	sim.money = 500
	await _key(KEY_B)
	_check(_overflow(main.shop).is_empty(), "la boutique tient avec une ligne de plus : %s" % [_overflow(main.shop)])
	await _shot("k1_boutique")
	await _press_named(main.shop, "Buy_cat")
	await _press_named(main.shop, "Done")
	await _finish_works()
	_check(sim.cat != null and "Le chat est là" in main.hud._toast.text, "adopté : %s" % main.hud._toast.text)
	sim.tick(20.0)
	main.selected_staff = sim.housekeeper()
	_check(await _act(main, _cat_point(), "cat") == "", "à nourrir")
	await _shot("k2_affame")
	_run(func() -> bool: return sim.cat.fed)
	_check(sim.cat.fed, "nourri")
	_check(await _act(main, _cat_point(), "movecat") == "" and not sim.cat.in_hall, "envoyé au service")
	_run(func() -> bool: return HotelCat.SERVICE.has_point(Vector2i(sim.cat.pos.round())))
	_check(await _act(main, _cat_point(), "movecat") == "" and sim.cat.in_hall, "rappelé")

	print("Les demandes")
	# Tout le monde remonte dans sa chambre, l'estomac plein.
	for g in sim.guests:
		if g.room != null:
			g.meal = Guest.Meal.NONE
			g.table = null
			g.state = Guest.State.IN_ROOM
			g.teleport(g.room.stay_spot())
	for kind: Request.Kind in [Request.Kind.PILLOW, Request.Kind.WAKE]:
		sim.requests.ask(sim, kind)
	var pillow: Request = sim.requests.active[0]
	var wake: Request = sim.requests.active[1]
	await _shot("k3_demandes")
	_check(await _act(main, _room_point(wake.guest.room), "request") != "", "réveil grisé en journée")
	_check(await _act(main, _room_point(pillow.guest.room), "request") == "", "oreiller")
	_run(func() -> bool: return not sim.requests.active.has(pillow))
	_check(sim.record("requests") == 1, "apporté")
	sim.requests.active.erase(wake)
	sim.rooms[0].guest.checkout_minute = sim.minute
	var taxi := sim.requests.ask(sim, Request.Kind.TAXI)
	while taxi.guest.state != Guest.State.LOBBY or taxi.guest.moving():
		sim.tick(0.5)
	await _frames(2)
	await _shot("k4_taxi")
	main.selected_staff = sim.receptionist()
	_check(await _act_guest(main, taxi.guest, "request") == "", "taxi demandé depuis le hall")
	_run(func() -> bool: return not sim.requests.active.has(taxi))
	_check(sim.record("requests") == 2, "appelé")

	print("La nuit")
	sim.night = true
	sim.minute = 24.0 * 60.0
	for g in sim.guests:
		g.meal = Guest.Meal.NONE
	var dawn := sim.requests.ask(sim, Request.Kind.WAKE)
	_check(dawn != null, "réveil demandé")
	GameState.speed = 5.0
	sim.minute = Requests.WAKE_FROM - 1.0
	sim.tick(2.0)
	_check(GameState.speed == 1.0, "le temps ralentit à l'heure du réveil")
	await _shot("k5_reveil")
	_check(await _act(main, _room_point(dawn.guest.room), "request") == "", "réveillé")

	print("ui_care : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _run(done: Callable) -> void:
	for i in 400:
		if done.call():
			return
		sim.tick(0.5)


func _cat_point() -> Vector2:
	return sim.cat.pos * 16.0 + Vector2(8, Hud.TOP + 9)


func _room_point(room: Room) -> Vector2:
	return Vector2((room.door() + Vector2i(1, 0)) * 16) + Vector2(12, Hud.TOP + 8)
