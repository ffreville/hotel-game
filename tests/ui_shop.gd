extends UiDriver
## Achète chaque amélioration avec de vrais clics.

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
	GameState.paused = true

	print("Premier soir, sans argent")
	await _evening(60)
	_check(main.shop.visible and not main.overlay.visible, "la boutique remplace le bilan")
	await _press_named(main.shop, "Buy_stove")
	_check(sim.money == 60 and not sim.shop.has(&"stove"), "trop cher : le bouton ne fait rien")
	await _press_named(main.shop, "Buy_linen")
	_check(sim.shop.spent > 0 and sim.money == 60 - sim.shop.spent and sim.shop.has(&"linen"), "une parure achetée")
	await _shot("b1_pauvre")
	await _press_named(main.shop, "Done")
	_check(sim.day == 2 and not main.shop.visible, "le jour 2 commence")
	GameState.paused = true

	print("Deuxième soir, riche")
	await _evening(2000)
	var money := sim.money
	var spent := sim.shop.spent
	for id: String in ["linen", "linen", "stove", "machines"]:
		await _press_named(main.shop, "Buy_" + id)
	_check(sim.shop.owned == {&"linen": 3, &"stove": 1, &"machines": 1}, "tout l'hôtel est équipé")
	await _press_named(main.shop, "Buy_linen")
	_check(sim.shop.owned[&"linen"] == 3, "pas de quatrième parure")
	for number: int in [101, 102, 106]:
		await _press_named(main.shop, "Room%d" % number)
		_check(main.shop.room.number == number, "onglet %d" % number)
		for id: String in ["bed", "bath", "walls"]:
			await _press_named(main.shop, "Buy_" + id)
	_check(sim.rooms[0].upgrades.size() == 3 and sim.rooms[1].upgrades.size() == 3, "101 et 102 complètes")
	_check(sim.rooms[5].upgrades.size() == 2, "la suite n'a pas besoin de lit")
	_check(sim.rooms[2].upgrades.is_empty(), "la 103 n'a pas bougé")
	_check(money - sim.money == sim.shop.spent - spent and sim.shop.spent == _worth(), "le compte est bon : -%d €" % (money - sim.money))
	await _shot("b2_riche")
	await _press_named(main.shop, "Room103")
	sim.rooms[2].bad_night = true
	await _press_named(main.shop, "Room103")
	await _shot("b3_bruit")
	_check(_overflow(main.shop).is_empty(), "tout tient à l'écran : %s" % [_overflow(main.shop)])
	await _press_named(main.shop, "Done")
	GameState.paused = true
	await _shot("b4_hotel")

	print("Fin de la semaine")
	while sim.day < 7:
		sim.tick(60.0)
		if sim.day_over:
			sim.start_next_day()
	await _evening(500)
	_check(not main.shop.visible and main.overlay.visible, "le bilan de la semaine")
	await _shot("b5_semaine")
	await _press(main.overlay)
	_check(main.shop.visible, "puis la boutique")
	await _press_named(main.shop, "Done")
	_check(sim.day == 8, "et la partie continue")
	print("ui_shop : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Termine la journée et passe le bilan, avec cette somme en caisse.
func _evening(money: int) -> void:
	while not sim.day_over:
		sim.tick(30.0)
	sim.money = money
	await _press(main.overlay)


## Prix catalogue de tout ce qui a été acheté.
func _worth() -> int:
	var total := 0
	for upgrade in sim.shop.types:
		if upgrade.per_room:
			for room in sim.rooms:
				total += upgrade.price * sim.shop.count(upgrade, room)
		else:
			total += upgrade.price * sim.shop.count(upgrade)
	return total
