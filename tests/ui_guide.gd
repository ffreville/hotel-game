extends UiDriver
## Suit les deux jours guidés en cliquant seulement là où on le montre, seul
## puis avec de l'aide.

## Action du menu à choisir à chaque étape.
const ACTIONS: Dictionary = {
	&"cook": "stove", &"plates": "pass", &"feed": "feed", &"checkout": "serve", &"take": "shelf",
	&"clean": "clean", &"drop": "bin", &"wash": "washer", &"dry": "washer", &"fold": "dryer",
	&"room": "choose", &"key": "serve", &"tools": "tools", &"repair": "repair", &"putback": "tools",
}

var main: Control
var sim: HotelSim
var seen: Array[StringName] = []


func _ready() -> void:
	GameState.maker = Catalog.new_sim
	for alone: bool in [true, false]:
		await _play(3 if alone else 8, alone)
	print("Passer le tutoriel")
	GameState.new_game(5)
	main._attach()
	sim = GameState.sim
	sim.guided = true
	main._enter()
	await _frames(2)
	_check(main.guide.visible and GameState.paused, "le tutoriel attend")
	await _press_named(main.guide, "Skip")
	_check(not main.guide.visible and not sim.guided and not GameState.paused, "un clic suffit, le jeu démarre")
	print("Client encore en marche")
	GameState.new_game(3)
	main._attach()
	sim = GameState.sim
	sim.incidents.planned.clear()
	sim.guided = true
	for s in Guide.STEPS:
		if s["id"] != &"room" and s["id"] != &"key":
			sim.guide_done.append(s["id"])
	main._enter()
	for i in 9000:
		if not sim.unassigned_guests().is_empty():
			break
		sim.tick(0.1)
	await _frames(2)
	var g := sim.unassigned_guests()[0]
	_check(g.moving() and main.guide.step["id"] == &"room" and GameState.paused, "il marche encore, le temps attend")
	for room in sim.rooms:
		if room.guest == null and sim.assign(g, room) == "":
			break
	await _frames(2)
	_check(not GameState.paused, "sa chambre choisie, le temps repart")
	_check(sim.guide_done.has(&"room"), "l'étape est faite")
	print("ui_guide : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _play(seed_value: int, alone: bool) -> void:
	print("Seul" if alone else "Avec Lou et Noé")
	seen.clear()
	if main != null:
		main.queue_free()
		await _frames(2)
	main = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	GameState.new_game(seed_value)
	main._attach()
	sim = GameState.sim
	sim.incidents.planned.clear()
	sim.incidents.planned.append({"minute": 960.0, "data": load("res://data/incidents/leak.tres"), "room": sim.rooms[3]})
	sim.guided = true
	_check(sim.guests.all(func(g: Guest) -> bool: return g.state == Guest.State.EXPECTED) and sim.staff.size() == 1, "hôtel vide, une seule personne")
	if not alone:
		for data: StaffData in sim.team.offers.slice(0, 2):
			_check(sim.team.hire(sim, data) == "", "%s embauché dès l'ouverture" % data.name)
	main._enter()
	if alone:
		await _key(KEY_B)
		await _press_named(main.shop, "PageStaff")
		await _shot("g0_embauche")
		_check(_overflow(main.shop).is_empty(), "la page Personnel tient")
		await _press_named(main.shop, "Done")
	var tries := 0
	while sim.guided and tries < 1500:
		tries += 1
		await _frames(1)
		if main.overlay.visible:
			await _press(main.overlay)
			continue
		var step: Dictionary = main.guide.step
		if step.is_empty():
			sim.tick(3.0)
			continue
		await _follow(step)
	_check(not sim.guided and sim.day == Guide.LAST_DAY + 1, "le guide va jusqu'au bout (jour %d, %d essais)" % [sim.day, tries])
	# Le renfort fait seul une partie du travail : ces gestes ne sont plus à montrer.
	var missing := Guide.STEPS.map(func(s: Dictionary) -> StringName: return s["id"]).filter(func(id: StringName) -> bool: return not seen.has(id) and ((id != &"team") if alone else (id in [&"welcome", &"costs", &"hire", &"team", &"room", &"shop", &"night", &"end"])))
	_check(sim.staff.size() == (1 if alone else 3), "équipe de %d" % sim.staff.size())
	_check(missing.is_empty(), "toutes les étapes ont été montrées, sauf : %s" % [missing])
	_check(sim.today["reviews"].size() >= 0 and sim.totals["reviews"] >= 1, "des clients sont partis contents")


func _follow(step: Dictionary) -> void:
	var id: StringName = step["id"]
	if not seen.has(id):
		seen.append(id)
		if id == &"cook" and main.guide.doer(sim, step, main.selected_staff) == main.selected_staff:
			main.move_camera(Vector2(999, 0))
			await _frames(2)
			_check(Rect2(0, Hud.TOP, 480, Hud.BOTTOM_Y - Hud.TOP).encloses(main.guide._target), "le guide ramène la carte au fourneau")
		_check(GameState.paused, "%s : le temps attend" % id)
		var box: Control = main.guide._panel
		_check(box.size.y <= Guide.AREA.size.y and _overflow(main.guide).is_empty(), "le texte tient (%s)" % box.size)
		await _shot("g_%s_%s" % [id, sim.staff.size()])
	if step.has("info"):
		await _press_named(main.guide, "Next")
		return
	var target: Rect2 = main.guide._target
	if not target.has_area():
		_check(false, "%s : rien n'est montré" % id)
		sim.tick(3.0)
		return
	var card := main.hud._cards.any(func(c: Control) -> bool: return c.get_global_rect() == target) as bool
	if card:
		await _click(target.position + Vector2(40, 6))
		return
	var reason := await _act(main, target.get_center(), ACTIONS[id])
	if reason != "":
		# Client en mouvement ou commande déjà passée : on laisse avancer.
		print("        %s : %s" % [id, reason])
		sim.tick(2.0)
	if id == &"room" and main.selected_guest != null:
		for room in sim.rooms:
			if room.state == Room.State.READY and room.guest == null and HotelView.fit_color(main.selected_guest, room) != Pal.RED:
				await _click(_room_point(room))
				break
