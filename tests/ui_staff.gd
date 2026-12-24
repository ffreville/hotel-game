extends UiDriver
## Pause café, formation, embauche et départ avec de vrais clics.

var main: Control
var sim: HotelSim


func _ready() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	sim = GameState.sim
	sim.incidents.planned.clear()
	sim.rating.stars = 2
	await _shot("p0_intro")
	_check(_overflow(main.overlay).is_empty(), "l'accueil tient à l'écran : %s" % [_overflow(main.overlay)])
	await _press(main.overlay)
	GameState.paused = true

	print("Pause café")
	var lou := sim.housekeeper()
	main.selected_staff = lou
	var coffee := Vector2(HotelMap.COFFEE_SPOT + Vector2i.DOWN) * 16.0 + Vector2(8, 8 + Hud.TOP)
	await _act(main, coffee)
	_check(lou.queue.is_empty(), "refusée en pleine forme")
	lou.energy = 15.0
	sim.cook().energy = 35.0
	await _shot("p1_fatigue")
	await _act(main, coffee)
	_check(lou.has_order(Staff.Task.BREAK), "clic sur la machine : pause")
	sim.tick(12.0)
	_check(lou.on_break(), "Lou boit son café")
	await _shot("p2_pause")
	sim.tick(20.0)
	_check(lou.energy > 50.0, "Lou a repris des forces (%d)" % lou.energy)

	print("Personnel, en plein jour")
	await _morning_shop(main, 1000)
	sim.rating.stars = 2
	main.shop._rebuild()
	await _press_named(main.shop, "PageStaff")
	_check(main.shop.page == ShopPanel.Page.STAFF, "page Personnel")
	await _press_named(main.shop, "Train_housekeeper_1")
	await _press_named(main.shop, "Train_housekeeper_0")
	_check(lou.absent and sim.money == 1000 - sim.rules.training_price, "une seule formation payée")
	await _shot("p3_soir")
	_check(_overflow(main.shop).is_empty(), "tout tient à trois : %s" % [_overflow(main.shop)])
	var data := sim.team.offers[0]
	await _press_named(main.shop, "Hire_%s" % data.id)
	_check(sim.staff.size() == 3 and sim.works.hires().size() == 1, "%s a signé" % data.name)
	await _shot("p4_complet")
	_check(_overflow(main.shop).is_empty(), "tout tient à quatre : %s" % [_overflow(main.shop)])
	await _press_named(main.shop, "PageHotel")
	_check(main.shop.page == ShopPanel.Page.HOTEL, "retour à la page Hôtel")
	await _press_named(main.shop, "PageWorks")
	await _shot("p4b_en_cours")
	_check(_overflow(main.shop).is_empty(), "la page En cours tient")
	await _press_named(main.shop, "Done")
	await _shot("p4c_absente")
	await _finish_works()
	_check(lou.skills == [0, 1, 0, 0] and sim.staff.size() == 4 and main.hud._cards.size() == 4, "Lou est formée, %s est là" % data.name)
	sim.tick(30.0)

	print("À quatre")
	main.selected_staff = lou
	for i in 2:
		await _key(KEY_TAB)
	_check(main.selected_staff == sim.staff[3], "Tab va jusqu'à la quatrième personne")
	await _act(main, Vector2(HotelMap.STOVE_SPOT + Vector2i.DOWN) * 16.0 + Vector2(8, 8 + Hud.TOP))
	_check(sim.staff[3].has_order(Staff.Task.COOK), "elle reçoit ses ordres")
	for s in sim.staff:
		s.clean_linen = 1
		s.dirty_linen = 2
		s.plates = 1
	sim.tick(4.0)
	await _shot("p5_quatre")
	_check(_overflow(main.hud).is_empty(), "les cartes tiennent : %s" % [_overflow(main.hud)])
	var last: Control = main.hud._cards[3]
	_check(last.get_global_rect().end.x <= 280.0, "sans cacher la fiche (%s)" % last.get_global_rect())
	await _click(main.hud._cards[0].get_global_rect().position + Vector2(8, 6))
	_check(main.selected_staff == sim.receptionist(), "clic sur une carte")
	main.selected_staff = sim.staff[3]

	print("Départ")
	await _morning_shop(main, 500)
	await _press_named(main.shop, "PageStaff")
	await _press_named(main.shop, "Dismiss_%s" % data.id)
	await _press_named(main.shop, "Done")
	GameState.paused = true
	_check(sim.staff.size() == 3 and main.selected_staff == lou, "retour à trois, Lou est choisi")
	_check(main.hud._cards.size() == 3, "trois cartes")
	print("Employés autonomes")
	var cam := sim.receptionist()
	for who in sim.staff:
		sim.drop_everything(who)
		who.energy = 100.0
		sim.set_auto(who, false)
	sim.incidents.active.clear()
	for room in sim.rooms:
		room.incident = null
		if room.guest == null:
			room.state = Room.State.DIRTY
	sim.shelf = 4
	await _press_named(main.hud._cards[1], "Auto")
	_check(lou.auto and not main.menu.visible, "« Auto » sur la carte de Lou")
	sim.tick(1.0)
	await _frames(2)
	_check(not lou.queue.is_empty(), "Lou choisit une tâche : %s" % lou.status)
	await _shot("s8_auto")
	var room: Room = null
	for o in lou.queue:
		room = o["target"] as Room
	_check(room != null, "une chambre à faire")
	main.selected_staff = cam
	cam.clean_linen = 1
	await _click(_room_point(room))
	_check(main.menu.entries[0]["text"].ends_with("(au lieu de Lou)"), "le menu prévient : « %s »" % main.menu.entries[0]["text"])
	await _shot("s9_reprendre")
	await _press_named(main.menu, "Act_clean")
	sim.tick(1.0)
	_check(cam.has_order(Staff.Task.CLEAN, room) and not lou.has_order(Staff.Task.CLEAN, room), "Camille prend la chambre")
	_check(not lou.queue.is_empty(), "Lou fait autre chose : %s" % lou.status)
	main.selected_staff = lou
	await _key(KEY_A)
	_check(not lou.auto, "A : Lou attend de nouveau tes ordres")
	_check(_overflow(main.hud).is_empty(), "les cartes tiennent : %s" % [_overflow(main.hud)])
	print("ui_staff : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)
