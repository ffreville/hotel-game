extends UiDriver
## Menu de départ, trois places de sauvegarde et menu de pause.

var main: Control
var _files: Array[String] = []


func _ready() -> void:
	for i in 3:
		_files.append("user://test_title_%d_%d.save" % [OS.get_process_id(), i])
	GameState.slots.assign(_files)
	await _open_game()

	print("Première fois")
	_check(main.title.visible and not _has("Continue") and not _has("Slots"), "ni Continuer, ni Mes parties")
	await _shot("m1_premiere")
	_check(not GameState.slot_used(0), "rien n'est créé en regardant le menu")
	await _press_named(main.title, "New")
	await _press_named(main.title, "Hotel_classic")
	await _shot("m2_nouvelle")
	await _press_named(main.title, "Unguided")
	_check(main.overlay.visible and not GameState.slot_used(0), "les règles d'abord")
	await _press(main.overlay)
	_check(GameState.slot_used(0) and not GameState.sim.guided, "première place")
	GameState.sim.money = 777

	print("Pause")
	await _press_named(main.hud, "Menu")
	_check(main.title.page == TitleMenu.Page.PAUSE and GameState.paused, "bouton Menu : pause")
	_check(GameState.slot_info(0)["money"] == 777, "enregistrée aussitôt")
	await _shot("m3_pause")
	await _press_named(main.title, "Rules")
	_check(main.overlay.visible and _overflow(main.overlay).is_empty(), "les règles tiennent")
	await _press(main.overlay)
	_check(not main.overlay.visible and not GameState.paused, "retour, le temps repart")
	await _key(KEY_ESCAPE)
	await _press_named(main.title, "Options")
	await _key(KEY_ESCAPE)
	_check(main.title.page == TitleMenu.Page.PAUSE, "Échap : retour en arrière")
	await _key(KEY_ESCAPE)
	_check(not main.title.visible, "puis au jeu")
	await _key(KEY_ESCAPE)
	await _press_named(main.title, "Leave")
	_check(main.title.page == TitleMenu.Page.MAIN and GameState.slot_info(0)["money"] == 777, "menu principal, partie enregistrée")

	print("Succès")
	_check(GameState.achievements.unlocked.is_empty() and not main.toast.visible, "rien de gagné")
	await _press_named(main.title, "Continue")
	GameState.sim.money = 3000
	await get_tree().create_timer(0.7).timeout
	_check(main.toast.visible and "Coffre plein" in main.toast._label.text, "annoncé en jeu : %s" % main.toast._label.text)
	_check(_overflow(main.toast).is_empty(), "l'annonce tient")
	await _shot("m6_annonce")
	GameState.sim.money = 777
	GameState.sim.records = {"fixed": 23, "in_red": 1, "streak": 4}
	await _key(KEY_ESCAPE)
	await _press_named(main.title, "Achievements")
	_check(not main.toast.visible, "l'annonce attend")
	var counts: Array = main.title.find_children("Count", "Label", true, false).map(func(l: Label) -> String: return l.text)
	_check("23/40" in counts and "4/7" in counts and not "777/3000" in counts, "compteurs affichés : %s" % [counts])
	await _shot("m7_succes")
	_check(_overflow(main.title).is_empty(), "la page tient : %s" % [_overflow(main.title)])
	await _key(KEY_ESCAPE)
	_check(main.title.page == TitleMenu.Page.PAUSE, "retour à la pause")
	await _press_named(main.title, "Leave")
	GameState.sim.money = 9999
	GameState.sim.rating.stars = 5
	await get_tree().create_timer(0.7).timeout
	_check(GameState.achievements.unlocked.size() == 1, "le décor du menu ne débloque rien")

	print("Trois parties")
	for i: int in [1, 2]:
		await _press_named(main.title, "New")
		await _press_named(main.title, "Hotel_classic")
		await _press_named(main.title, "Guided")
		_check(GameState.save_path == _files[i] and GameState.sim.guided, "place %d, guidée" % (i + 1))
		GameState.sim.guided = false
		GameState.sim.money = 1000 * i
		await _key(KEY_ESCAPE)
		await _press_named(main.title, "Leave")
	_check(not _has("New"), "plus de place : pas de Nouvelle partie")
	await _shot("m4_plein")
	await _press_named(main.title, "Slots")
	await _shot("m5_places")
	_check(_overflow(main.title).is_empty(), "la page tient")
	await _press_named(main.title, "Play0")
	_check(GameState.sim.money == 777 and not main.title.visible and GameState.playing, "on reprend la première")
	GameState.sim.money = 778
	await _key(KEY_ESCAPE)
	await _press_named(main.title, "Leave")
	_check([0, 1, 2].map(func(i: int) -> int: return GameState.slot_info(i)["money"]) == [778, 1000, 2000], "les autres n'ont pas bougé")

	print("Effacer")
	await _press_named(main.title, "Slots")
	await _press_named(main.title, "Erase1")
	_check(GameState.slot_used(1), "un clic ne suffit pas")
	await _press_named(main.title, "Erase1")
	_check(not GameState.slot_used(1) and GameState.slot_used(0) and GameState.slot_used(2), "seule la deuxième est effacée")
	await _press_named(main.title, "Erase0")
	await _press_named(main.title, "Erase0")
	GameState.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	_check(not GameState.slot_used(0), "une partie effacée ne revient pas")

	print("Sauvegarde illisible")
	var file := FileAccess.open(_files[2], FileAccess.WRITE)
	file.store_string("abîmé")
	file.close()
	await _open_game()
	_check(not _has("Continue") and GameState.free_slot() == 0, "pas de Continuer")
	await _press_named(main.title, "New")
	await _press_named(main.title, "Hotel_classic")
	await _press_named(main.title, "Unguided")
	await _press(main.overlay)
	_check(FileAccess.get_file_as_string(_files[2]) == "abîmé", "le fichier abîmé n'est pas écrasé")
	print("ui_title : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _has(id: String) -> bool:
	return main.title.find_child(id, true, false) != null


func _open_game() -> void:
	if main != null:
		main.queue_free()
		await _frames(2)
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)


func _exit_tree() -> void:
	for path in _files:
		DirAccess.remove_absolute(path)
