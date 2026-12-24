extends UiDriver
## Étoiles, objectifs, sauvegarde et reprise avec de vrais clics.

var main: Control
var sim: HotelSim
var _path: String = "user://test_ui_%d.save" % OS.get_process_id()


func _ready() -> void:
	GameState.save_path = _path
	await _open_game()
	_check(_title() == "Complet ce soir" and not main.overlay.find_child("Restart", true, false), "première fois : les règles")
	_check(not FileAccess.file_exists(_path), "rien d'enregistré avant d'ouvrir l'hôtel")
	await _shot("t0_accueil")
	_check(_overflow(main.overlay).is_empty(), "l'accueil tient : %s" % [_overflow(main.overlay)])
	await _press(main.overlay)
	_check(FileAccess.file_exists(_path), "enregistrée dès l'ouverture")
	sim.incidents.planned.clear()

	print("Objectifs")
	_check(not GameState.paused, "le temps passe")
	await _press_named(main.hud, "Goals")
	_check(main.overlay.visible and GameState.paused, "clic sur l'étoile : objectifs")
	await _shot("t1_objectifs")
	await _press_named(main.overlay, "Confirm")
	_check(not main.overlay.visible and not GameState.paused, "retour, le temps repart")
	GameState.paused = true
	await _key(KEY_O)
	await _press_named(main.overlay, "Confirm")
	_check(GameState.paused, "une pause voulue reste une pause")

	print("Quitter en pleine journée")
	sim.tick(200.0)
	sim.order(sim.housekeeper(), Staff.Task.TAKE)
	sim.order(sim.cook(), Staff.Task.COOK)
	sim.tick(3.0)
	GameState.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	var before := var_to_bytes(SaveGame.encode(sim))
	await _open_game()
	_check(main.overlay.visible and GameState.paused, "au retour, on propose de continuer")
	await _shot("t2_reprise")
	_check(var_to_bytes(SaveGame.encode(sim)) == before, "exactement au même moment")
	await _press_named(main.overlay, "Confirm")
	_check(not GameState.paused and sim.cook().has_order(Staff.Task.COOK), "Noé cuisine toujours")
	GameState.paused = true
	await _shot("t3_reprise_jeu")

	print("Une étoile")
	var level := sim.rating.next()
	sim.rating.happy = level.happy
	sim.rating.meals = level.meals
	while not sim.day_over:
		sim.reputation = 5.0
		sim.tick(30.0)
	await _press(main.overlay)
	_check(sim.rating.stars == 2 and _title() == "2 étoiles !", "annoncée après le bilan")
	await _shot("t4_etoile")
	await _press(main.overlay)
	GameState.paused = true
	sim.incidents.planned.clear()
	sim.money = 2000
	await _press_named(main.hud, "Shop")
	await _press_named(main.shop, "PageStars")
	await _shot("t5_page")
	_check(_overflow(main.shop).is_empty(), "la page tient : %s" % [_overflow(main.shop)])
	await _press_named(main.shop, "PageHotel")
	await _press_named(main.shop, "Room201")
	await _press_named(main.shop, "Build_suite")
	_check(sim.works.jobs.is_empty(), "suite encore fermée")
	await _shot("t6_ferme")
	await _press_named(main.shop, "Build_family")
	_check(sim.works.on_lot(6) != null, "chantier de la familiale")
	_check(_overflow(main.shop).is_empty(), "la boutique tient : %s" % [_overflow(main.shop)])

	print("Quitter à la boutique")
	await _open_game()
	_check(sim.works.on_lot(6) != null and not sim.day_over, "le chantier est gardé")
	await _press_named(main.overlay, "Confirm")
	_check(not main.overlay.visible, "on revient au jeu")
	_check(sim.day == 2, "et la partie continue")
	GameState.paused = true

	print("Cinq étoiles")
	for id: String in ["executive", "celebrity", "ambassadors"]:
		var g := Guest.new(load("res://data/guests/%s.tres" % id))
		sim.guests.append(g)
		g.teleport(HotelMap.ENTRANCE)
		sim._join_lobby(g)
	for g in sim.guests:
		if g.moving():
			g.teleport(g.path[-1])
	sim.day = 128
	await _frames(2)
	await _shot("t7_clients")
	_check(_overflow(main.hud).is_empty(), "la barre tient au jour 128 : %s" % [_overflow(main.hud)])
	for stars in [3, 4, 5]:
		sim.rating.stars = stars
		await _key(KEY_O)
		await _shot("t8_objectifs_%d" % stars)
		_check(_overflow(main.overlay).is_empty(), "objectifs à %d étoiles : %s" % [stars, _overflow(main.overlay)])
		main.overlay.show_star(sim)
		await _shot("t9_etoile_%d" % stars)
		_check(_overflow(main.overlay).is_empty(), "annonce à %d étoiles" % stars)
		await _press_named(main.overlay, "Confirm")

	print("Nouvelle partie")
	await _key(KEY_O)
	await _press_named(main.overlay, "Restart")
	await _press_named(main.overlay, "Restart")
	_check(GameState.sim.day == 1, "nouvelle partie")
	GameState.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_check(SaveGame.read(_path)["day"] == 128, "l'ancienne est gardée tant que l'hôtel n'est pas ouvert")
	await _press(main.overlay)
	_check(SaveGame.read(_path)["day"] == 1, "puis remplacée")

	print("Sauvegarde illisible")
	var file := FileAccess.open(_path, FileAccess.WRITE)
	file.store_string("abîmé")
	file.close()
	GameState.playing = false
	await _open_game()
	_check(_title() == "Complet ce soir" and sim.day == 1 and not main.overlay.find_child("Restart", true, false), "on repart d'une partie neuve")
	print("ui_stars : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Ferme le jeu et le relance, comme le ferait le joueur.
func _open_game() -> void:
	if main != null:
		main.queue_free()
		await _frames(2)
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	sim = GameState.sim


func _title() -> String:
	return (main.overlay._box.get_child(0) as Label).text


func _exit_tree() -> void:
	DirAccess.remove_absolute(_path)
