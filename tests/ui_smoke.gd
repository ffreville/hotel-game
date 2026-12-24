extends UiDriver
## Test de fumée de l'écran de jeu : vrais clics sur la vraie scène, et on
## vérifie que les ordres arrivent jusqu'à la simulation. Avec
## `-- --shots=<dossier>` (sans --headless), enregistre aussi des captures.


func _ready() -> void:
	var main: Control = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	var hud: Hud = main.hud
	var overlay: Overlay = main.overlay
	var sim := GameState.sim
	sim.rng.seed = 7
	sim.incidents.planned.clear()
	_check(overlay.visible and GameState.paused, "l'intro s'affiche, le temps est arrêté")
	await _shot("1_intro")
	await _press(overlay)
	_check(not overlay.visible and not GameState.paused, "la partie démarre")
	GameState.paused = true

	var room := sim.rooms[0]
	var leaving := room.guest
	while leaving.state != Guest.State.LOBBY or leaving.moving():
		sim.tick(1.0)
	await _frames(2)
	await _key(KEY_TAB)
	_check(main.selected_staff == sim.cook(), "Tab passe de Lou à Noé")
	await _key(KEY_TAB)
	await _act_guest(main, leaving)
	_check(sim.receptionist().has_order(Staff.Task.SERVE, leaving), "clic sur un départ : ordre d'encaisser")
	await _shot("2_depart")
	await _key(KEY_TAB)
	while sim.rooms[1].state != Room.State.DIRTY:
		sim.tick(1.0)
	await _frames(2)
	_check(room.state == Room.State.DIRTY, "la 101 est à faire après le départ")
	await _act(main, Vector2(23.5 * 16, Hud.TOP + 12))
	_check(sim.housekeeper().has_order(Staff.Task.TAKE), "clic sur l'étagère : prendre des draps")
	await _act(main, _room_point(room))
	_check(sim.housekeeper().has_order(Staff.Task.CLEAN, room), "clic sur la chambre : ordre de ménage")
	await _act(main, Vector2(25.5 * 16, Hud.TOP + 1.7 * 16))
	_check(sim.housekeeper().has_order(Staff.Task.DROP), "clic sur le bac : déposer le linge")
	await _act(main, Vector2(26.5 * 16, Hud.TOP + 20))
	_check(sim.housekeeper().has_order(Staff.Task.WASHER), "clic sur le lave-linge : ordre de lessive")
	await _key(KEY_TAB)
	await _key(KEY_TAB)
	_check(main.selected_staff == sim.receptionist(), "Tab fait le tour des trois employés")
	_check(await _act(main, _room_point(sim.rooms[1])) == "poste Ménage", "à l'accueil, Camille ne fait pas le ménage")
	sim.receptionist().clean_linen = 1
	sim.set_post(sim.receptionist(), Staff.Post.NONE)
	await _act(main, _room_point(sim.rooms[1]))
	_check(sim.receptionist().has_order(Staff.Task.CLEAN, sim.rooms[1]), "sans poste, elle peut aider")
	sim.tick(32.0)
	await _shot("2_menage")

	while sim.unassigned_guests().is_empty() and not sim.day_over:
		sim.tick(1.0)
	sim.tick(8.0)
	var g := sim.unassigned_guests()[0]
	await _act_guest(main, g, "choose")
	_check(main.selected_guest == g, "clic sur un client : sélection")
	await _shot("3_attribution")
	var target: Room = null
	for r in sim.rooms:
		if r.guest == null and r.type.capacity >= g.type.party_size:
			target = r
	await _click(_room_point(target))
	_check(g.room == target and main.selected_guest == null, "clic sur une chambre : attribution")

	if target.state == Room.State.DIRTY:
		# Souvent une famille : seule la 103 lui va, et elle n'est pas encore faite.
		await _act_guest(main, g, "serve")
		_check(not sim.receptionist().has_order(Staff.Task.SERVE, g), "%s : pas de clé pour la %d, encore sale" % [g.type.title, target.number])
		_check(not main.title.visible, "le menu grisé s'est refermé")
		target.state = Room.State.READY
	await _shot("4_reserve")
	await _act_guest(main, g, "serve")
	_check(sim.receptionist().has_order(Staff.Task.SERVE, g), "menu du client : remettre la clé")
	# Camille finit d'abord le ménage : le client ne doit pas partir entre-temps.
	g.waited = 0.0
	for i in 180:
		if g.state == Guest.State.IN_ROOM:
			break
		sim.tick(1.0)
	_check(sim.record("served") > 0, "le départ encaissé est retenu")
	_check(g.state == Guest.State.IN_ROOM, "le client est dans sa chambre (état %d, file %s)" % [g.state, sim.receptionist().queue.map(func(o: Dictionary) -> int: return o["task"])])
	await _shot("4_apres_midi")
	while not sim.day_over:
		sim.tick(5.0)
		if sim.minute > 20.8 * 60.0 and sim.minute < 20.9 * 60.0:
			await _shot("5_soir")
		if sim.minute > 25.0 * 60.0 and sim.minute < 25.1 * 60.0:
			await _shot("5_nuit")
	await _frames(2)
	_check(overlay.visible, "le bilan s'affiche le matin")
	await _shot("6_bilan")
	await _press(overlay)
	_check(not main.shop.visible, "la boutique n'interrompt plus la partie")
	_check(sim.day == 2 and not overlay.visible, "jour suivant")
	while sim.day < 8:
		sim.tick(60.0)
		if sim.day_over:
			while overlay.visible:
				await _press(overlay)
	_check(not overlay.visible and sim.week_number() == 2, "la partie continue après la semaine")
	await _key(KEY_O)
	_check(overlay.visible and GameState.paused, "touche O : objectifs, le temps s'arrête")
	await _press_named(overlay, "Confirm")
	await _key(KEY_ESCAPE)
	_check(main.title.visible and GameState.paused, "Échap : menu de pause")
	await _press_named(main.title, "Leave")
	_check(GameState.sim != sim and GameState.sim.day == 1, "sans sauvegarde, on repart d'un hôtel neuf")

	_check(_overflow(hud).is_empty(), "rien ne dépasse de l'écran : %s" % [_overflow(hud)])
	print("ui_smoke : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)
