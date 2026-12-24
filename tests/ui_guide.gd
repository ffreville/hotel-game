extends UiDriver
## Suit le premier jour guidé en cliquant seulement là où il le montre.

## Action du menu à choisir à chaque étape.
const ACTIONS: Dictionary = {
	&"cook": "stove", &"plates": "pass", &"feed": "feed", &"checkout": "serve", &"take": "shelf",
	&"clean": "clean", &"drop": "bin", &"wash": "washer", &"dry": "washer", &"fold": "dryer",
	&"room": "choose", &"key": "serve", &"post": "post4", &"tools": "tools", &"repair": "repair", &"putback": "tools", &"back": "post2",
}

var main: Control
var sim: HotelSim
var seen: Array[StringName] = []


func _ready() -> void:
	for seed_value: int in [3, 8]:
		await _play(seed_value)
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


func _play(seed_value: int) -> void:
	print("Partie %d" % seed_value)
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
	sim.incidents.planned.append({"minute": 900.0, "data": load("res://data/incidents/leak.tres"), "room": sim.rooms[3]})
	sim.guided = true
	main.selected_staff = sim.cook()
	main._enter()
	var tries := 0
	while sim.guided and tries < 900:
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
	_check(not sim.guided and sim.day == 2, "le guide va jusqu'au bout (jour %d, %d essais)" % [sim.day, tries])
	var missing := Guide.STEPS.map(func(s: Dictionary) -> StringName: return s["id"]).filter(func(id: StringName) -> bool: return not seen.has(id))
	_check(missing.is_empty(), "toutes les étapes ont été montrées, sauf : %s" % [missing])
	_check(sim.today["reviews"].size() >= 0 and sim.totals["reviews"] >= 1, "des clients sont partis contents")


func _follow(step: Dictionary) -> void:
	var id: StringName = step["id"]
	if not seen.has(id):
		seen.append(id)
		if id == &"cook" and main.selected_staff == sim.cook():
			var shown: Rect2 = main.guide._target
			await _key(KEY_E)
			await _frames(1)
			_check(main.guide._target == main.hud._level.get_global_rect(), "depuis l'étage, on montre le retour")
			await _key(KEY_E)
			await _frames(1)
			_check(main.guide._target == shown, "puis de nouveau le fourneau")
		_check(GameState.paused, "%s : le temps attend" % id)
		var box: Control = main.guide._panel
		_check(box.size.y <= Guide.AREA.size.y and _overflow(main.guide).is_empty(), "le texte tient (%s)" % box.size)
		await _shot("g_%s" % id)
	if step.has("info"):
		await _press_named(main.guide, "Next")
		return
	if step.has("who") and main.selected_staff != sim.staff[step["who"]]:
		_check(main.guide._target == main.hud._cards[step["who"]].get_global_rect(), "%s : on montre la bonne carte" % id)
		await _click(main.guide._target.position + Vector2(40, 6))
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
	if id == &"post" or id == &"back":
		await _click(target.get_center())
		await _press_named(main.menu, "Act_%s" % ACTIONS[id])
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
