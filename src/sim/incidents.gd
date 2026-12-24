class_name Incidents
extends RefCounted
## Pannes et imprévus : tirage du matin, déclenchement et effets.
## Le hasard est séparé de celui des clients, pour pouvoir régler l'un sans
## changer l'autre.

var types: Array[IncidentData]
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var active: Array[Incident] = []
## Prévus aujourd'hui : {"minute": float, "data": IncidentData}, par heure.
var planned: Array[Dictionary] = []


func _init(p_types: Array[IncidentData], seed_value: int) -> void:
	types = p_types
	rng.seed = hash([seed_value, "incidents"])


# --- Tirage -----------------------------------------------------------------------

func plan_day(day: int) -> void:
	planned.clear()
	var options := types.filter(func(t: IncidentData) -> bool: return t.first_day <= day and t.moment != IncidentData.Moment.NIGHT)
	if options.is_empty():
		return
	var weights := PackedFloat32Array()
	for t: IncidentData in options:
		weights.append(t.spawn_weight)
	# Un seul le premier jour, l'après-midi ; jusqu'à trois en fin de semaine.
	var count := 1 if day == 1 else (2 if day < 5 else 3)
	for i in count:
		planned.append({
			"minute": rng.randf_range(13.0 * 60.0 if day == 1 else 8.0 * 60.0, 20.0 * 60.0),
			"data": options[rng.rand_weighted(weights)],
		})
	planned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["minute"] < b["minute"])


## Toit abîmé : parfois, une fuite de plus.
func plan_rain(chance: float) -> void:
	for t in types:
		if t.id == &"leak" and rng.randf() < chance:
			planned.append({"minute": rng.randf_range(9.0 * 60.0, 19.0 * 60.0), "data": t})
	planned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["minute"] < b["minute"])


## Voisins bruyants, et parfois un imprévu. Sans panne au catalogue (tests),
## la nuit est calme.
func plan_night(sim: HotelSim) -> void:
	if types.is_empty():
		return
	for t in types:
		if t.noise:
			for room in sim.rooms:
				if sim.disturbs(room):
					planned.append({"minute": rng.randf_range(22.3 * 60.0, 24.5 * 60.0), "data": t, "room": room})
	if sim.day >= 2 and rng.randf() < sim.rules.night_chance:
		var event := {"minute": rng.randf_range(22.5 * 60.0, 27.0 * 60.0), "data": null, "what": &"late"}
		var options := types.filter(func(t: IncidentData) -> bool: return t.moment == IncidentData.Moment.ANY and t.first_day <= sim.day)
		var pick := rng.randi_range(0, options.size() + 1)
		if pick < options.size():
			event["data"] = options[pick]
		elif pick == options.size():
			event["what"] = &"hungry"
		planned.append(event)
	planned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["minute"] < b["minute"])


## Déclenche une panne. Renvoie null si elle n'a nulle part où se produire.
func start(sim: HotelSim, data: IncidentData, room: Room = null) -> Incident:
	var incident := Incident.new(data)
	if data.target == IncidentData.Target.ROOM:
		var free := sim.rooms.filter(func(r: Room) -> bool: return r.incident == null and r.worker == null and not r.closed)
		if room == null and not free.is_empty():
			room = free[rng.randi_range(0, free.size() - 1)]
		if room == null or room.incident != null:
			return null
		incident.room = room
		room.incident = incident
	elif on_target(data.target) != null or data.target == IncidentData.Target.STOVE and not sim.serves_meals():
		return null
	elif data.target == IncidentData.Target.LOBBY:
		incident.teleport(Vector2i(rng.randi_range(8, 20), 6))
	active.append(incident)
	sim.message.emit("%s !" % incident.label(), true)
	sim.cue.emit(&"alert")
	if sim.night:
		sim.night_call.emit()
	return incident


## Dégât à cet endroit précis (bêtise d'enfant).
func place(sim: HotelSim, data: IncidentData, cell: Vector2i) -> Incident:
	var incident := Incident.new(data)
	incident.teleport(cell)
	active.append(incident)
	sim.message.emit("%s !" % data.title, true)
	sim.cue.emit(&"alert")
	return incident


## Ce type de panne, si l'hôtel le connaît.
func known(id: StringName) -> IncidentData:
	for t in types:
		if t.id == id:
			return t
	return null


# --- Effets -----------------------------------------------------------------------

func on_target(target: IncidentData.Target) -> Incident:
	for incident in active:
		if incident.data.target == target:
			return incident
	return null


## Panne liée à une zone cliquable (HotelMap.CLICK_ZONES), ou null.
func in_zone(zone: StringName) -> Incident:
	var targets := {&"washer": IncidentData.Target.WASHER, &"dryer": IncidentData.Target.DRYER,
		&"stove": IncidentData.Target.STOVE, &"fuse": IncidentData.Target.FUSE}
	return on_target(targets[zone]) if targets.has(zone) else null


func power_out() -> bool:
	return on_target(IncidentData.Target.FUSE) != null


## Raison pour laquelle un appareil ne marche pas, ou "".
func out_of_order(target: IncidentData.Target) -> String:
	if power_out():
		return "plus de courant, clique le tableau électrique."
	if on_target(target) != null:
		return "c'est en panne, il faut réparer."
	return ""


func step(sim: HotelSim, dt: float) -> void:
	while not planned.is_empty() and planned[0]["minute"] <= sim.minute:
		var event: Dictionary = planned.pop_front()
		if event["data"] != null:
			start(sim, event["data"], event.get("room"))
		elif event["what"] == &"hungry":
			sim.night_hunger()
		else:
			sim.late_arrival()
	for incident in active:
		if incident.data.target == IncidentData.Target.LOBBY and incident.worker == null:
			_scurry(sim, incident, dt)
		# La nuit, les clients dorment : seule compte la panne encore là au matin.
		if incident.data.drain > 0.0 and not sim.night:
			for g in sim.guests:
				if affects(incident, g):
					g.satisfaction -= incident.data.drain * dt
					g.note(incident.data.complaint)


static func affects(incident: Incident, g: Guest) -> bool:
	match incident.data.target:
		IncidentData.Target.ROOM:
			return g.state == Guest.State.IN_ROOM and g.room == incident.room
		IncidentData.Target.FUSE:
			return g.state == Guest.State.IN_ROOM or g.state == Guest.State.AT_TABLE
		IncidentData.Target.LOBBY:
			return g.state == Guest.State.LOBBY or g.state == Guest.State.AT_TABLE
		IncidentData.Target.PLACE:
			return g.state == Guest.State.LOBBY or g.state == Guest.State.TO_ROOM
	return false


## La souris trottine entre le hall et le couloir.
func _scurry(sim: HotelSim, mouse: Incident, dt: float) -> void:
	if mouse.moving():
		mouse.advance(dt / sim.rules.minutes_per_tile * 0.6)
	elif rng.randf() < 0.1 * dt:
		mouse.path = sim.map.path(mouse.pos, Vector2i(rng.randi_range(1, 20), rng.randi_range(5, 7)))


func fix(sim: HotelSim, incident: Incident) -> void:
	active.erase(incident)
	incident.worker = null
	sim.money -= incident.data.cost
	sim.today["repairs"] += incident.data.cost
	sim.today["fixed"] += 1
	sim.add_record("fixed")
	if incident.data.id == &"mouse":
		sim.add_record("mice")
	if incident.data.noise:
		sim.add_record("hushed")
	if incident.room != null:
		if incident.data.noise and incident.room.guest != null:
			incident.room.guest.calmed = true
		incident.room.incident = null
		# Après une fuite, la chambre est à refaire.
		if incident.data.blocks_room and incident.room.state == Room.State.READY:
			incident.room.state = Room.State.DIRTY
		incident.room = null
	sim.message.emit("%s : réglé." % incident.data.title, false)
	sim.cue.emit(&"fixed")


## Au matin : effet des pannes restées toute la nuit. Le bruit, lui, s'arrête.
func night(sim: HotelSim) -> void:
	for incident in active:
		if incident.data.night_penalty > 0.0:
			for g in sim.guests:
				if affects(incident, g):
					g.satisfaction -= incident.data.night_penalty
					g.note(incident.data.complaint)
	for incident: Incident in active.filter(func(i: Incident) -> bool: return i.data.noise):
		incident.room.incident = null
		incident.room = null
		active.erase(incident)
