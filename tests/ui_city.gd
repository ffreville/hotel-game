extends UiDriver
## Crassebourg : trois hôtels au choix, puis des saletés nettoyées aux clics.

var main: Control
var sim: HotelSim
var _file: String = "user://test_city_%d.save" % OS.get_process_id()


func _ready() -> void:
	GameState.slots.assign([_file])
	GameState.achievements.stars = {"classic": 4, "inn": 3}
	GameState.achievements.finished.assign([&"inn"])
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	await _press_named(main.title, "New")
	await _shot("c1_choix")
	_check(_overflow(main.title).is_empty(), "trois hôtels tiennent : %s" % [_overflow(main.title)])
	await _press_named(main.title, "Hotel_city")
	await _shot("c2_histoire")
	_check(_overflow(main.overlay).is_empty(), "l'histoire tient")
	await _press(main.overlay)
	sim = GameState.sim
	GameState.paused = true
	sim.incidents.planned.clear()
	sim.guests.clear()
	_check(sim.hotel == Catalog.CITY, "on y est")

	print("Nettoyer")
	for i in 5:
		sim.filth.drop(sim, i as Mess.Kind, Vector2i(9 + 2 * i, 6))
	sim.filth.drop(sim, Mess.Kind.MUD, Vector2i(2, 5))
	await _shot("c3_saletes")
	await _click(_map_point(Vector2(9 * 16 + 8, 6 * 16 + 8)))
	_check(main.menu.visible, "clic sur la boue : le menu")
	await _shot("c4_menu")
	await _press_named(main.menu, "Act_mop")
	_check(sim.staff[0].has_order(Staff.Task.MOP, sim.filth.active[0]), "Camille s'en charge")
	for i in 40:
		sim.tick(1.0)
	_check(sim.filth.active.size() == 5 and sim.record("mopped") == 1, "une de moins")

	print("Boutique et objectifs")
	sim.money = 1000
	await _key(KEY_B)
	_check(main.shop.page == ShopPanel.Page.RESTORE, "onglet Propreté d'abord")
	await _press_named(main.shop, "Buy_mat")
	await _shot("c5_boutique")
	_check(sim.works.jobs.size() == 1 and _overflow(main.shop).is_empty(), "paillasson commandé, la page tient")
	await _key(KEY_ESCAPE)
	await _key(KEY_O)
	_check(_overflow(main.overlay).is_empty(), "les objectifs tiennent")
	await _shot("c6_objectifs")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	await _press_named(main.title, "Achievements")
	_check(_overflow(main.title).is_empty(), "les succès tiennent : %s" % [_overflow(main.title)])
	await _shot("c7_succes")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	sim.records["restored"] = 1
	sim.celebrate = true
	await _frames(3)
	_check(main.overlay.visible and _overflow(main.overlay).is_empty(), "l'écran de fin tient")
	await _shot("c8_fin")
	print("ui_city : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _exit_tree() -> void:
	DirAccess.remove_absolute(_file)
