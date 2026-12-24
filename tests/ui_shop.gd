extends UiDriver
## Achats à toute heure, travaux visibles, et nuit accélérée, avec de vrais clics.

var main: Control
var sim: HotelSim


func _ready() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	sim = GameState.sim
	sim.incidents.planned.clear()
	sim.rating.stars = 4
	await _press(main.overlay)
	sim.money = 60

	print("En pleine journée, sans argent")
	await _press_named(main.hud, "Shop")
	_check(main.shop.visible and GameState.paused, "le bouton ouvre la boutique, le temps s'arrête")
	await _press_named(main.shop, "Buy_stove")
	_check(sim.money == 60 and sim.works.jobs.is_empty(), "trop cher : le bouton ne fait rien")
	await _press_named(main.shop, "Buy_linen")
	_check(sim.money == 30 and sim.works.jobs.size() == 1 and not sim.shop.has(&"linen"), "une parure commandée, pas encore là")
	await _shot("b1_pauvre")
	await _press_named(main.shop, "Done")
	_check(not main.shop.visible and not GameState.paused, "le temps repart")
	await _frames(1)
	_check(main.hud._shop.text.contains("1 en cours"), "le bouton le rappelle : « %s »" % main.hud._shop.text)
	GameState.paused = true
	sim.tick(200.0)
	_check(sim.shop.has(&"linen"), "livrée dans la journée")

	print("Deux chantiers")
	sim.guests.clear()
	for room in sim.rooms:
		room.guest = null
		room.state = Room.State.READY
	sim.money = 2000
	await _key(KEY_B)
	await _press_named(main.shop, "Buy_machines")
	await _press_named(main.shop, "Room103")
	await _press_named(main.shop, "Buy_bath")
	await _press_named(main.shop, "Room101")
	await _press_named(main.shop, "Buy_bed")
	_check(sim.works.sites() == 2 and not sim.rooms[0].closed, "pas de troisième")
	await _shot("b2_chantiers")
	await _press_named(main.shop, "PageWorks")
	await _shot("b3_en_cours")
	_check(_overflow(main.shop).is_empty(), "tout tient à l'écran : %s" % [_overflow(main.shop)])
	await _key(KEY_B)
	_check(not main.shop.visible, "touche B : fermée")
	sim.tick(150.0)
	await _shot("b4_travaux")
	_check(await _act(main, _room_point(sim.rooms[2])) == "aucun menu", "rien à faire dans une chambre en travaux")

	print("La nuit")
	while not sim.night:
		sim.tick(5.0)
	sim.incidents.planned.clear()
	await _frames(2)
	_check(GameState.speed == 1.0 and main.hud._speed_buttons[3].text == "×20", "elle commence doucement, ×20 est proposé")
	await _click(main.hud._speed_buttons[3].get_global_rect().get_center())
	_check(GameState.speed == Hud.NIGHT_SPEED and not GameState.paused, "×20")
	sim.incidents.planned.append({"minute": sim.minute + 5.0, "data": load("res://data/incidents/leak.tres"), "room": sim.rooms[4]})
	for i in 600:
		await _frames(1)
		if not sim.incidents.active.is_empty():
			break
	_check(GameState.speed == 1.0 and sim.night, "une fuite : retour à ×1")
	await _shot("b5_nuit")
	_check(_overflow(main.hud).is_empty(), "la barre tient : %s" % [_overflow(main.hud)])
	await _key(KEY_3)
	_check(GameState.speed == Hud.NIGHT_SPEED, "touche 3 : on relance")
	while not sim.day_over:
		sim.tick(10.0)
	await _frames(2)
	_check(main.overlay.visible, "bilan au matin")
	while main.overlay.visible:
		await _press(main.overlay)
	_check(sim.day == 2 and GameState.speed == 1.0 and not main.shop.visible, "le jour 2 commence à ×1")
	GameState.paused = true

	print("Équiper une chambre")
	sim.works.step(sim, 9999.0)
	_check(sim.rooms[2].has(&"bath") and sim.shop.has(&"machines"), "travaux finis")
	sim.guests.clear()
	for room in sim.rooms:
		room.guest = null
	sim.rules.sites_max = 9
	sim.rooms[0].bad_night = true
	await _key(KEY_B)
	_check(main.shop.room == sim.rooms[0], "on montre d'abord la nuit gâchée")
	for id: String in ["bed", "bath", "walls"]:
		await _press_named(main.shop, "Buy_" + id)
		await _finish_works()
		main.shop._rebuild()
	_check(sim.rooms[0].upgrades.size() == 3, "101 complète")
	await _shot("b6_complete")
	await _press_named(main.shop, "Done")
	print("ui_shop : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)
