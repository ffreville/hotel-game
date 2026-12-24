extends UiDriver
## Un habitué, de son arrivée annoncée à son avis, avec de vrais clics.

const SALESMAN: GuestTypeData = preload("res://data/guests/salesman.tres")
const FAMILY: GuestTypeData = preload("res://data/guests/family.tres")

var main: Control
var sim: HotelSim


func _ready() -> void:
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	sim = GameState.sim
	await _press(main.overlay)
	GameState.paused = true
	main.selected_staff = sim.receptionist()
	sim.incidents.planned.clear()
	sim.guests = sim.guests.filter(func(g: Guest) -> bool: return g.state != Guest.State.EXPECTED)

	print("Le carnet")
	await _open_book()
	_check(_overflow(main.shop).is_empty(), "carnet vide : tout tient %s" % [_overflow(main.shop)])
	await _press_named(main.shop, "Done")
	var alix := _add("Alix", SALESMAN, Regular.Wish.ROOM, 3)
	_add("Les Garnier", FAMILY, Regular.Wish.MEALS, 12)
	_add("Dominique", SALESMAN, Regular.Wish.QUIET, 0)
	for i in 3:
		_add("Les Nguyen", FAMILY, Regular.Wish.ROOM, 10)
	sim.works.jobs.clear()
	await _open_book()
	await _shot("r1_carnet")
	_check(_overflow(main.shop).is_empty(), "carnet plein : tout tient %s" % [_overflow(main.shop)])
	await _press_named(main.shop, "Done")

	print("Annoncé, puis reçu")
	var g := Guest.new(SALESMAN)
	g.regular = alix
	g.satisfaction = sim.rules.base_satisfaction
	g.arrival_minute = sim.minute + 5.0
	sim.guests.append(g)
	main.selected_guest = null
	await _frames(3)
	_check("Habitué" in main.hud._info_title.text, "annoncé : %s" % main.hud._info_title.text)
	_check("la 104" in main.hud._info_text.text, "avec son habitude : %s" % main.hud._info_text.text)
	await _shot("r2_annonce")
	while g.state == Guest.State.EXPECTED or g.moving():
		sim.tick(0.5)
	main.selected_guest = g
	await _frames(3)
	_check("Veut sa chambre : la 104." in main.hud._info_text.text, "son souhait : %s" % main.hud._info_text.text)
	await _shot("r3_hall")
	_check(HotelView.fit_color(g, sim.rooms[3]) == Pal.GREEN, "sa chambre en vert")
	_check(HotelView.fit_color(g, sim.rooms[4]) == Pal.ORANGE, "les autres en orange")

	await _hover_all(g)
	sim.assign(g, sim.rooms[3])
	sim.rooms[3].state = Room.State.READY
	await _act_guest(main, g, "serve")
	while g.state != Guest.State.IN_ROOM:
		sim.tick(0.5)
	_check(not g.wish_broken, "installé dans sa chambre")

	print("Journée chargée")
	for i in 4:
		var next := Guest.new(FAMILY)
		next.regular = sim.regulars.book[[1, 3, 4, 5][i]]
		next.arrival_minute = 13.0 * 60.0 + i
		sim.guests.append(next)
	main.selected_guest = null
	await _frames(3)
	_fits("liste des arrivées")
	await _shot("r4_liste")

	print("ui_regulars : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


## Survole chaque chambre avec ce client choisi : le texte doit tenir.
func _hover_all(g: Guest) -> void:
	for room in sim.rooms:
		room.state = Room.State.DIRTY if room.guest == null else room.state
		main.hud._room_info(room, sim.receptionist(), g)
		await get_tree().process_frame
		main.hud._room_info(room, sim.receptionist(), g)
		_fits("chambre %d" % room.number)


func _fits(what: String) -> void:
	var l: Label = main.hud._info_text
	_check(l.get_line_count() <= 3, "%s : %d ligne(s), « %s »" % [what, l.get_line_count(), l.text])


func _open_book() -> void:
	await _key(KEY_B)
	await _press_named(main.shop, "PageRegulars")


func _add(who: String, type: GuestTypeData, wish: Regular.Wish, visits: int) -> Regular:
	var r := Regular.new()
	r.name = who
	r.type = type
	r.wish = wish
	r.room_number = 104
	r.visits = visits
	r.next_day = 21
	sim.regulars.book.append(r)
	return r
