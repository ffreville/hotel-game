class_name Guide
extends Control
## Premier jour guidé : montre un geste au moment où il sert. Le temps s'arrête
## à chaque nouvelle étape et repart quand l'ordre est donné.
## L'avancement est dans la partie (HotelSim.guided, guide_done).

## Dans l'ordre où on les montre, dès qu'elles ont un sens. `who` : l'employé
## à choisir d'abord. `info` : rien à faire, un bouton Suivant.
const STEPS: Array[Dictionary] = [
	{"id": &"welcome", "info": true, "text": "Bienvenue ! Ici, rien ne se fait sans toi : choisis quelqu'un, clique un endroit, puis une action."},
	{"id": &"costs", "info": true, "text": "Tu as %d €. Les clients paient en partant. Chaque matin à 7 h, %d € de charges sont pris : gardes-en assez !"},
	{"id": &"cook", "who": 2, "text": "Les clients vont vouloir déjeuner. Choisis Noé, clique le fourneau, puis « Cuisiner »."},
	{"id": &"plates", "who": 2, "text": "C'est cuit. Avec Noé, clique le passe et prends des assiettes : ils auront bientôt faim."},
	{"id": &"feed", "who": 2, "text": "Un client a faim : une bulle le montre. Avec Noé, clique-le et sers-le."},
	{"id": &"checkout", "who": 0, "text": "La pièce d'or : ce client veut payer et partir. Avec Camille, clique-le et encaisse."},
	{"id": &"take", "who": 1, "text": "Le balai : chambre à refaire. Avec Lou, prends d'abord des draps propres à l'étagère."},
	{"id": &"clean", "who": 1, "text": "Avec Lou, clique maintenant la chambre au balai et fais-la."},
	{"id": &"drop", "who": 1, "text": "Lou porte des draps sales. Fais-les déposer dans le bac, près de l'étagère."},
	{"id": &"wash", "who": 1, "text": "Avec Lou, clique le lave-linge et lance une lessive. Les ordres s'ajoutent, pas besoin d'attendre."},
	{"id": &"dry", "who": 1, "text": "Lavage fini. Avec Lou, reclique le lave-linge pour tout passer au sèche-linge."},
	{"id": &"fold", "who": 1, "text": "C'est sec ! Avec Lou, clique le sèche-linge pour ranger les draps."},
	{"id": &"room", "text": "Un nouveau client ! Clique-le, « Choisir sa chambre », puis une chambre verte, sans balai. Orange : il se plaindra."},
	{"id": &"key", "who": 0, "text": "Numéro doré : sa chambre est prête. Avec Camille, clique le client et remets la clé."},
	{"id": &"shop", "info": true, "text": "La boutique (B) est toujours ouverte. Les travaux durent des heures : « arrêt » veut dire inutilisable."},
	{"id": &"post", "text": "Une panne ! Il faut l'entretien : clique l'icône sur la carte de Lou et change son poste."},
	{"id": &"tools", "text": "Fais prendre la caisse à outils, en bas à droite. Il n'y en a qu'une."},
	{"id": &"repair", "text": "Clique maintenant le problème pour le régler."},
	{"id": &"putback", "text": "Réglé ! Fais reposer les outils à leur place, en bas à droite."},
	{"id": &"back", "text": "Remets maintenant Lou au ménage : clique l'icône de sa carte."},
	{"id": &"night", "info": true, "text": "Tout le monde dort. ×20 accélère la nuit ; elle ralentit seule s'il se passe quelque chose."},
	{"id": &"end", "info": true, "text": "Tu connais l'essentiel. L'étoile en haut montre les objectifs. À toi de jouer !"},
]
const AREA: Rect2 = Rect2(128, 98, 224, 48)

var step: Dictionary = {}
var _target: Rect2 = Rect2()
var _panel: PanelContainer
var _text: Label
var _next: Button
var _time: float = 0.0
## Le guide a arrêté le temps, à lui de le relancer.
var _held: bool = false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _ready() -> void:
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", PixelTheme.box(Pal.PANEL, Pal.GOLD, 5, 3))
	_panel.position = AREA.position
	_panel.size = AREA.size
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	_panel.add_child(column)
	_text = PixelTheme.label()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 4)
	column.add_child(row)
	var skip := PixelTheme.button("Passer le tutoriel", stop)
	skip.name = "Skip"
	row.add_child(skip)
	_next = PixelTheme.button("Suivant", _on_next)
	_next.name = "Next"
	row.add_child(_next)


## Oublie l'étape affichée : une autre partie commence.
func reset() -> void:
	step = {}
	_held = false
	visible = false


func stop() -> void:
	GameState.sim.guided = false
	_release()
	step = {}
	visible = false


func _on_next() -> void:
	_mark(step["id"])


func _mark(id: StringName) -> void:
	GameState.sim.guide_done.append(id)
	if step.get("id") == id:
		_release()
		if id == &"end":
			stop()


func _release() -> void:
	if _held:
		GameState.paused = false
	_held = false


## À chaque image, quand aucun panneau n'est ouvert.
func refresh(main: Control, delta: float) -> void:
	var sim := GameState.sim
	if not sim.guided:
		visible = false
		return
	for s in STEPS:
		if not sim.guide_done.has(s["id"]) and not s.has("info") and is_done(sim, s["id"]):
			_mark(s["id"])
	var current := next_step(sim)
	if current != step:
		step = current
		if step.is_empty():
			# L'étape n'a plus lieu d'être (client parti, par exemple).
			_release()
		else:
			_held = _held or not GameState.paused
			GameState.paused = true
	visible = not step.is_empty()
	if not visible:
		return
	_time += delta
	_text.text = step["text"] % [sim.money, sim.daily_costs()] if step["id"] == &"costs" else step["text"]
	_next.visible = step.has("info")
	_target = _target_rect(main, sim)
	if main.level != 0 and _target.has_area() and _target.end.y <= Hud.BOTTOM_Y and step["id"] != &"shop":
		# Tout se passe au rez-de-chaussée : on montre comment y revenir.
		_target = main.hud._level.get_global_rect()
	queue_redraw()


static func next_step(sim: HotelSim) -> Dictionary:
	for s in STEPS:
		# Dès le deuxième jour, il ne reste que le mot de la fin.
		if (sim.day == 1 or s["id"] == &"end") and not sim.guide_done.has(s["id"]) and is_ready(sim, s["id"]):
			return s
	return {}


# --- Quand montrer, quand c'est fait -----------------------------------------------

static func is_ready(sim: HotelSim, id: StringName) -> bool:
	match id:
		&"welcome", &"costs": return true
		&"cook": return sim.minute < 9.0 * 60.0
		&"plates": return sim.restaurant.plates > 0
		&"feed": return sim.cook().plates > 0 and _hungry(sim) != null
		&"checkout": return _lobby(sim, true) != null
		&"take", &"clean":
			return _dirty(sim) != null and (id == &"take" or sim.housekeeper().clean_linen > 0)
		&"drop": return sim.housekeeper().dirty_linen > 0
		&"wash": return sim.dirty_bin > 0 and sim.washer.empty()
		&"dry": return sim.washer.done() and sim.dryer.empty()
		&"fold": return sim.dryer.done()
		&"room": return not sim.unassigned_guests().is_empty()
		&"key":
			var g := _lobby(sim, false)
			return g != null and sim.can_be_served(g)
		&"shop": return sim.minute > 12.0 * 60.0
		&"post", &"tools": return _broken(sim) != null and (id == &"post" or sim.guide_done.has(&"post"))
		&"repair":
			var i := _broken(sim)
			return i != null and sim.staff.any(func(s: Staff) -> bool: return s.has_tools)
		&"putback": return sim.guide_done.has(&"repair") and _holder(sim) != null and _broken(sim) == null
		&"back": return sim.guide_done.has(&"putback") and _holder(sim) == null
		&"night": return sim.night
		&"end": return sim.day > 1
	return false


## Un ordre donné suffit : on n'attend pas qu'il soit exécuté.
static func is_done(sim: HotelSim, id: StringName) -> bool:
	match id:
		&"cook": return _ordered(sim, Staff.Task.COOK) or sim.today["food"] > 0
		&"plates": return _ordered(sim, Staff.Task.PLATES) or sim.staff.any(func(s: Staff) -> bool: return s.plates > 0)
		&"feed": return _ordered(sim, Staff.Task.FEED) or sim.today["meals"] > 0
		&"checkout": return _serving(sim, true) or not sim.today["reviews"].is_empty()
		&"take": return _ordered(sim, Staff.Task.TAKE) or sim.staff.any(func(s: Staff) -> bool: return s.clean_linen > 0)
		&"clean": return _ordered(sim, Staff.Task.CLEAN) or sim.staff.any(func(s: Staff) -> bool: return s.dirty_linen > 0)
		&"drop": return _ordered(sim, Staff.Task.DROP) or sim.dirty_bin > 0
		&"wash": return _ordered(sim, Staff.Task.WASHER) or sim.washer.load_count > 0
		&"dry": return sim.dryer.load_count > 0 or (sim.washer.done() and _ordered(sim, Staff.Task.WASHER))
		&"fold": return _ordered(sim, Staff.Task.DRYER)
		&"room":
			# Le client marche peut-être encore vers sa place.
			return sim.guests.any(func(g: Guest) -> bool: return g.state == Guest.State.LOBBY and not g.checking_out and g.room != null)
		&"key": return _serving(sim, false)
		&"post": return _broken(sim) != null and _handy(sim) != null
		&"tools": return _ordered(sim, Staff.Task.TOOLS) or sim.staff.any(func(s: Staff) -> bool: return s.has_tools)
		&"repair": return _ordered(sim, Staff.Task.REPAIR) or sim.today["fixed"] > 0
		&"putback": return sim.guide_done.has(&"repair") and sim.today["fixed"] > 0 and (_holder(sim) == null or _ordered(sim, Staff.Task.TOOLS))
		&"back": return sim.guide_done.has(&"putback") and sim.at_post(Staff.Post.REPAIR).is_empty()
	return false


static func _ordered(sim: HotelSim, task: Staff.Task) -> bool:
	return sim.staff.any(func(s: Staff) -> bool: return s.queue.any(func(o: Dictionary) -> bool: return o["task"] == task))


static func _serving(sim: HotelSim, leaving: bool) -> bool:
	return sim.staff.any(func(s: Staff) -> bool: return s.queue.any(func(o: Dictionary) -> bool:
		return o["task"] == Staff.Task.SERVE and (o["target"] as Guest).checking_out == leaving))


static func _hungry(sim: HotelSim) -> Guest:
	for g in sim.guests:
		if Restaurant.can_be_fed(g):
			return g
	return null


## Client du hall : au départ, ou à l'arrivée (d'abord celui qui a une chambre).
static func _lobby(sim: HotelSim, leaving: bool) -> Guest:
	var found: Guest = null
	for g in sim.guests:
		if g.state == Guest.State.LOBBY and g.checking_out == leaving and not g.moving():
			if found == null or (found.room == null and g.room != null):
				found = g
	return found


static func _dirty(sim: HotelSim) -> Room:
	for room in sim.rooms:
		if room.state == Room.State.DIRTY and not room.blocked():
			return room
	return null


## Panne qui demande les outils.
static func _broken(sim: HotelSim) -> Incident:
	for i in sim.incidents.active:
		if i.data.needs_tools:
			return i
	return null


## Celui qui a la caisse à outils.
static func _holder(sim: HotelSim) -> Staff:
	for s in sim.staff:
		if s.has_tools:
			return s
	return null


static func _handy(sim: HotelSim) -> Staff:
	for s in sim.staff:
		if s.post == Staff.Post.REPAIR or s.post == Staff.Post.NONE:
			return s
	return null


# --- Où regarder ------------------------------------------------------------------

func _target_rect(main: Control, sim: HotelSim) -> Rect2:
	var hud: Hud = main.hud
	var card := -1
	if step.has("who") and main.selected_staff != sim.staff[step["who"]]:
		card = step["who"]
	elif step["id"] in [&"tools", &"repair"] and _handy(sim) != null and main.selected_staff != _handy(sim):
		card = sim.staff.find(_handy(sim))
	elif step["id"] == &"putback" and main.selected_staff != _holder(sim):
		card = sim.staff.find(_holder(sim))
	elif step["id"] in [&"post", &"back"]:
		return (hud._cards[1] as StaffCard).post_rect()
	if card >= 0:
		return hud._cards[card].get_global_rect()
	match step["id"]:
		&"cook": return _zone(&"stove")
		&"plates": return _zone(&"pass")
		&"feed": return _guest(_hungry(sim))
		&"checkout": return _guest(_lobby(sim, true))
		&"take": return _zone(&"shelf")
		&"clean": return _room(_dirty(sim))
		&"drop": return _zone(&"bin")
		&"wash", &"dry": return _zone(&"washer")
		&"fold": return _zone(&"dryer")
		&"room":
			return Rect2() if main.selected_guest != null or sim.unassigned_guests().is_empty() else _guest(sim.unassigned_guests()[0])
		&"key": return _guest(_lobby(sim, false))
		&"costs": return hud._money.get_global_rect()
		&"shop": return hud._shop.get_global_rect()
		&"tools", &"putback": return _zone(&"tools")
		&"repair": return _incident(_broken(sim))
		&"night": return hud._speed_buttons[3].get_global_rect()
		&"end": return hud._goals.get_global_rect()
	return Rect2()


func _zone(zone: StringName) -> Rect2:
	return _cells(HotelMap.CLICK_ZONES[zone])


func _cells(rect: Rect2i) -> Rect2:
	return Rect2(Vector2(rect.position * 16) + Vector2(0, Hud.TOP), Vector2(rect.size * 16))


func _room(room: Room) -> Rect2:
	return _cells(room.rect()) if room != null else Rect2()


func _guest(g: Guest) -> Rect2:
	if g == null:
		return Rect2()
	if g.state == Guest.State.IN_ROOM:
		return _room(g.room)
	return Rect2(g.pos * 16.0 + Vector2(-4, Hud.TOP - 8), Vector2(24, 26))


func _incident(i: Incident) -> Rect2:
	if i == null:
		return Rect2()
	if i.room != null:
		return _room(i.room)
	for zone: StringName in [&"washer", &"dryer", &"stove", &"fuse"]:
		if GameState.sim.incidents.in_zone(zone) == i:
			return _zone(zone)
	return Rect2()


func _draw() -> void:
	if _target.has_area():
		var grow := 1.0 + absf(sin(_time * 4.0)) * 2.0
		draw_rect(_target.grow(grow), Pal.INK, false, 3.0)
		draw_rect(_target.grow(grow), Pal.GOLD, false, 1.0)
