extends UiDriver
## Écran de sélection, puis l'auberge à restaurer avec de vrais clics.

var main: Control
var sim: HotelSim
var _file: String = "user://test_inn_%d.save" % OS.get_process_id()


func _ready() -> void:
	GameState.slots.assign([_file])
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)

	print("Choisir son hôtel")
	await _press_named(main.title, "New")
	var inn: Button = main.title.find_child("Hotel_inn", true, false)
	_check(main.title.page == TitleMenu.Page.HOTELS and inn.disabled, "l'auberge est bloquée")
	_check(_overflow(main.title).is_empty(), "l'écran tient : %s" % [_overflow(main.title)])
	await _shot("h1_bloquee")
	await _press_named(main.title, "Hotel_classic")
	_check(main.title.page == TitleMenu.Page.NEW, "classique : avec ou sans tutoriel")
	await _key(KEY_ESCAPE)
	_check(main.title.page == TitleMenu.Page.HOTELS, "Échap revient au choix")
	GameState.achievements.stars = {"classic": 3}
	await _key(KEY_ESCAPE)
	await _press_named(main.title, "New")
	await _shot("h2_ouverte")
	await _press_named(main.title, "Hotel_inn")
	_check(main.overlay.visible and _overflow(main.overlay).is_empty(), "l'histoire de l'auberge tient")
	await _shot("h3_histoire")
	await _press(main.overlay)
	sim = GameState.sim
	sim.incidents.planned.clear()
	GameState.paused = true
	_check(sim.hotel == Catalog.INN and GameState.playing and not sim.guided, "on y est")
	_check("Auberge" in GameState.slot_text(0), "et la place le dit : %s" % GameState.slot_text(0))

	print("Restaurer")
	await _shot("h4_auberge")
	await _click(_map_point(Vector2(3 * 16 + 8, 9 * 16 + 8)))
	_check(main.shop.visible and main.shop.page == ShopPanel.Page.RESTORE, "clic sur la salle fermée : les grands travaux")
	await _key(KEY_ESCAPE)
	sim.money = 3000
	await _click(_map_point(Vector2(Room.origin_for(3) * 16) + Vector2(32, 20)))
	_check(main.shop.visible and main.shop.lot == 3, "clic sur une ruine")
	await _shot("h5_ruine")
	await _press_named(main.shop, "Build_single")
	_check(sim.works.on_lot(3) != null, "la 104 est en travaux")
	await _press_named(main.shop, "PageRestore")
	await _press_named(main.shop, "Buy_kitchen")
	await _press_named(main.shop, "Repay500")
	_check(sim.debt == 2000 and sim.works.sites() == 2, "cuisine commandée, 500 € remboursés")
	await _shot("h6_travaux")
	_check(_overflow(main.shop).is_empty(), "la page tient : %s" % [_overflow(main.shop)])
	await _key(KEY_ESCAPE)
	await _shot("h7_chantiers")
	await _key(KEY_O)
	_check(main.overlay.visible and _overflow(main.overlay).is_empty(), "les objectifs tiennent : %s" % [_overflow(main.overlay)])
	await _shot("h8_objectifs")
	await _key(KEY_ESCAPE)

	print("Terminer")
	for job in sim.works.jobs:
		job.left = 0.0
	sim.works.step(sim, 1.0)
	for upgrade in sim.hotel.restorations:
		if not sim.shop.has(upgrade.id):
			sim.shop.install(sim, upgrade)
	for lot in Room.LOTS:
		if sim.room_at(lot) == null:
			sim.shop.open_room(sim, lot, sim.hotel.rooms[lot])
	sim.money = 5000
	await _key(KEY_B)
	await _press_named(main.shop, "RepayAll")
	_check(sim.debt == 0 and not main.overlay.visible, "la fête attend la fermeture de la boutique")
	await _shot("h9_fini_boutique")
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check(main.overlay.visible and not sim.celebrate, "auberge restaurée !")
	await _shot("h10_fete")
	await _press(main.overlay)
	await get_tree().create_timer(0.7).timeout
	_check(GameState.achievements.finished.has(&"inn"), "retenue comme terminée")
	await _shot("h11_restauree")
	await _key(KEY_ESCAPE)
	await _press_named(main.title, "Achievements")
	await _shot("h12_succes")
	_check(_overflow(main.title).is_empty(), "26 succès tiennent : %s" % [_overflow(main.title)])
	print("ui_inn : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _exit_tree() -> void:
	DirAccess.remove_absolute(_file)
