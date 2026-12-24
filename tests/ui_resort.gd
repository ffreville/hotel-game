extends UiDriver
## Resort : quatre hôtels au choix, un enfant arrêté et la piscine traitée aux clics.

var main: Control
var sim: HotelSim
var _file: String = "user://test_resort_%d.save" % OS.get_process_id()


func _ready() -> void:
	GameState.slots.assign([_file])
	GameState.achievements.stars = {"classic": 4, "inn": 3, "city": 4}
	GameState.achievements.finished.assign([&"inn", &"city"])
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	await _press_named(main.title, "New")
	await _shot("r1_choix")
	_check(_overflow(main.title).is_empty(), "quatre hôtels tiennent : %s" % [_overflow(main.title)])
	await _press_named(main.title, "Hotel_resort")
	await _shot("r2_histoire")
	_check(_overflow(main.overlay).is_empty(), "l'histoire tient")
	await _press(main.overlay)
	sim = GameState.sim
	GameState.paused = true
	sim.incidents.planned.clear()
	sim.guests.clear()
	sim.rules.kid_chance = 0.0
	sim.minute = 11.0 * 60.0

	print("Enfants")
	var family: GuestTypeData = sim.guest_types.filter(func(t: GuestTypeData) -> bool: return t.kids)[0]
	for i: int in [1, 2, 4]:
		var g := Guest.new(family)
		g.nights = 2
		sim._settle(g, sim.rooms[i])
		g.nights_left = 2
	var kid := sim.kids.escape(sim, sim.guests[0], Kid.Prank.MESS)
	kid.teleport(Vector2i(14, 6))
	sim.tick(8.0)
	await _frames(2)
	_check(main.hud._alerts[&"kid"]["row"].visible, "une notification prévient")
	await _shot("r3_enfant")
	await _click(_map_point(kid.pos * 16 + Vector2(8, 4)))
	await _shot("r4_menu")
	await _press_named(main.menu, "Act_kid")
	for i in 30:
		sim.tick(1.0)
	_check(sim.record("kids") == 1 and sim.record("pranks") == 0, "arrêté à temps")

	print("Dégâts")
	sim.incidents.place(sim, Kids.BROKEN, Vector2i(1, 2))
	sim.incidents.place(sim, Kids.DRAWING, Vector2i(11, 5))
	await _shot("r5_degats")
	await _click(_map_point(Vector2(11 * 16 + 8, 5 * 16 - 6)))
	_check(main.menu.visible, "clic sur le dessin : le menu")
	await _press_named(main.menu, "Act_repair")
	for i in 40:
		sim.tick(1.0)
	_check(sim.incidents.active.size() == 1, "mur effacé")

	print("Piscine")
	for i in 3:
		var g := sim.guests[i]
		g.pool_minute = sim.minute
		g.state = Guest.State.IN_ROOM
	for i in 40:
		sim.tick(1.0)
	sim.leisure.pool_dirt = 30.0
	main.look_at_cell(Vector2(14, 14))
	await _shot("r6_piscine")
	_check(sim.guests.any(func(g: Guest) -> bool: return g.fun_place == &"pool" and g.state == Guest.State.AT_FUN), "on se baigne")
	sim.leisure.pool_dirt = 100.0
	await _frames(3)
	await _shot("r7_mousse")
	await _click(_map_point(Vector2(13 * 16 + 8, 17 * 16 + 8)))
	_check(main.menu.visible, "clic sur la piscine : le menu")
	await _press_named(main.menu, "Act_pool")
	for i in 60:
		sim.tick(1.0)
	_check(sim.leisure.pool_dirt < 60.0, "eau traitée")
	await _key(KEY_Z)
	await _shot("r8_plan")
	await _key(KEY_Z)

	print("Boutique, bilan et fin")
	sim.money = 1000
	await _key(KEY_B)
	await _shot("r9_boutique")
	_check(main.shop.page == ShopPanel.Page.RESTORE and _overflow(main.shop).is_empty(), "onglet Resort, il tient")
	await _key(KEY_ESCAPE)
	await _key(KEY_O)
	_check(_overflow(main.overlay).is_empty(), "les objectifs tiennent")
	await _key(KEY_ESCAPE)
	sim.today["mopped"] = 14
	sim.today["kids"] = 10
	sim.today["pranks"] = 12
	sim.today["meals"] = 12
	sim.today["meals_missed"] = 10
	main.overlay.show_report(sim.report())
	await _shot("r10_bilan")
	_check(_overflow(main.overlay).is_empty(), "le bilan tient : %s" % [_overflow(main.overlay)])
	await _press(main.overlay)
	sim.records["restored"] = 1
	sim.celebrate = true
	await _frames(3)
	_check(main.overlay.visible and _overflow(main.overlay).is_empty(), "l'écran de fin tient")
	await _shot("r11_fin")
	print("ui_resort : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _exit_tree() -> void:
	DirAccess.remove_absolute(_file)
