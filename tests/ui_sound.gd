extends UiDriver
## Vérifie que les clics et les événements déclenchent les bons sons.


func _ready() -> void:
	var main: Control = load("res://scenes/main/main.tscn").instantiate()
	get_parent().add_child.call_deferred(main)
	await _frames(3)
	var sim := GameState.sim
	var sounds: SoundBox = main.sounds
	var saved := sounds.enabled
	sounds.enabled = true
	sim.incidents.planned.clear()
	await _press(main.overlay)
	GameState.paused = true
	await _act(main, Vector2(23.5 * 16, Hud.TOP + 12))
	_check(sounds.last == &"click", "ordre accepté")
	await _click(Vector2(25.5 * 16, Hud.TOP + 10))
	_check(sounds.last == &"error", "ordre refusé")
	sim.incidents.start(sim, load("res://data/incidents/leak.tres"), sim.rooms[0])
	_check(sounds.last == &"alert", "panne")
	await _press_named(main.hud, "Menu")
	await _press_named(main.title, "Options")
	await _press_named(main.title, "Sound")
	_check(not sounds.enabled, "les options coupent le son")
	var volume := Settings.volume()
	Settings.set_volume(5)
	await _press_named(main.title, "VolumeUp")
	_check(Settings.volume() == 6 and is_equal_approx(AudioServer.get_bus_volume_linear(0), 0.6), "volume réglé")
	await _shot("s0_options")
	_check(_overflow(main.title).is_empty(), "les options tiennent")
	Settings.set_volume(volume)
	await _press_named(main.title, "Back")
	await _press_named(main.title, "Resume")
	_check(not main.title.visible, "retour au jeu")
	sim.cue.emit(&"coin")
	_check(sounds.last == &"alert", "plus rien ne joue")
	await _shot("s1_coupe")
	await _key(KEY_M)
	await _frames(1)
	_check(sounds.enabled, "touche M : il revient")
	sim.cue.emit(&"coin")
	_check(sounds.last == &"coin", "on entend la caisse")
	var again := SoundBox.new()
	add_child(again)
	_check(again.enabled, "le choix est gardé pour la prochaine fois")
	sim.washer.start(4, 39.0)
	sim.dryer.start(4, 39.0)
	sim.shelf = 9
	sim.dirty_bin = 12
	sim.money = 2400
	await _frames(2)
	await _shot("s2_barre_pleine")
	_check(_overflow(main.hud).is_empty(), "rien ne dépasse : %s" % [_overflow(main.hud)])
	# Le réglage du joueur est rendu tel quel.
	if sounds.enabled != saved:
		sounds.toggle()
	print("ui_sound : %s" % ("OK" if _failures == 0 else "%d échec(s)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)
