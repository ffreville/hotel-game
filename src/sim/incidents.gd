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
	var options := types.filter(func(t: IncidentData) -> bool: return t.first_day <= day)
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


## Déclenche une panne. Renvoie null si elle n'a nulle part où se produire.
func start(sim: HotelSim, data: IncidentData, room: Room = null) -> Incident:
	var incident := Incident.new(data)
	if data.target == IncidentData.Target.ROOM:
		var free := sim.rooms.filter(func(r: Room) -> bool: return r.incident == null and r.worker == null)
		if room == null and not free.is_empty():
			room = free[rng.randi_range(0, free.size() - 1)]
		if room == null or room.incident != null:
			return null
		incident.room = room
		room.incident = incident
	elif on_target(data.target) != null:
		return null
	elif data.target == IncidentData.Target.LOBBY:
		incident.teleport(Vector2i(rng.randi_range(8, 20), 6))
	active.append(incident)
	sim.message.emit("%s !" % incident.label(), true)
	sim.cue.emit(&"alert")
	return incident


# --- Effets -----------------------------------------------------------------------

func on_target(target: IncidentData.Target) -> Incident:
	for incident in active:
		if incident.data.target == target:
			return incident
	return null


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
		start(sim, planned.pop_front()["data"])
	for incident in active:
		if incident.data.target == IncidentData.Target.LOBBY and incident.worker == null:
			_scurry(sim, incident, dt)
		if incident.data.drain > 0.0:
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
	if incident.room != null:
		incident.room.incident = null
		# Après une fuite, la chambre est à refaire.
		if incident.data.blocks_room and incident.room.state == Room.State.READY:
			incident.room.state = Room.State.DIRTY
		incident.room = null
	sim.message.emit("%s : réglé." % incident.data.title, false)
	sim.cue.emit(&"fixed")


## Une nuit de plus avec la panne.
func night(sim: HotelSim) -> void:
	for incident in active:
		incident.worker = null
		if incident.data.night_penalty > 0.0:
			for g in sim.guests:
				if affects(incident, g):
					g.satisfaction -= incident.data.night_penalty
					g.note(incident.data.complaint)
