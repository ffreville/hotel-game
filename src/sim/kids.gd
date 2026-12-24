class_name Kids
extends RefCounted
## Les enfants des familles : ils sortent en douce, vont quelque part, et font
## une bêtise si personne ne les arrête à temps (HotelRules.kid_chance).

const BROKEN: IncidentData = preload("res://data/incidents/broken.tres")
const DRAWING: IncidentData = preload("res://data/incidents/drawing.tres")
## Devant les plantes du hall, et devant les murs nus du couloir.
const POTS: Array[Vector2i] = [Vector2i(1, 2), Vector2i(6, 2)]
const WALLS: Array[Vector2i] = [Vector2i(11, 5), Vector2i(16, 5), Vector2i(21, 5), Vector2i(27, 5), Vector2i(33, 5), Vector2i(38, 5)]
const SOAP_SPOT: Vector2i = Vector2i(9, 15)
const FROM: float = 8.0 * 60.0
const LAST: float = 20.5 * 60.0

var active: Array[Kid] = []
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func step(sim: HotelSim, dt: float) -> void:
	if sim.rules.kid_chance > 0.0 and not sim.night and sim.minute >= FROM and sim.minute <= LAST:
		for g in sim.guests:
			if g.type.kids and g.state in [Guest.State.IN_ROOM, Guest.State.AT_FUN, Guest.State.AT_TABLE] and of(g) == null and rng.randf() < sim.rules.kid_chance * dt:
				escape(sim, g)
	for kid: Kid in active.duplicate():
		_step_kid(sim, kid, dt)


func of(g: Guest) -> Kid:
	for kid in active:
		if kid.parent == g:
			return kid
	return null


## Un enfant de cette famille part faire une bêtise. Null si rien n'est possible.
func escape(sim: HotelSim, g: Guest, prank: int = -1) -> Kid:
	var spots := {}
	for p: Kid.Prank in Kid.Prank.values():
		var at := _spots(sim, p)
		if not at.is_empty():
			spots[p] = at
	if prank < 0:
		var odds := PackedFloat32Array([3.0, 3.0, 1.0, 2.0, 3.0])
		for p in odds.size():
			if not spots.has(p):
				odds[p] = 0.0
		prank = rng.rand_weighted(odds)
	if not spots.has(prank):
		return null
	var kid := Kid.new()
	kid.parent = g
	kid.prank = prank as Kid.Prank
	kid.left = sim.rules.kid_minutes
	kid.teleport(Vector2i(g.pos.round()))
	kid.path = sim.map.path(kid.pos, spots[prank][rng.randi_range(0, spots[prank].size() - 1)])
	active.append(kid)
	sim.message.emit("Un enfant %s !" % kid.plan(), true)
	sim.cue.emit(&"alert")
	return kid


## Où cette bêtise est possible en ce moment.
func _spots(sim: HotelSim, prank: Kid.Prank) -> Array[Vector2i]:
	var fuse := not sim.incidents.power_out() and sim.incidents.known(&"blackout") != null
	var soap := sim.shop.has(&"pool") and sim.leisure.pool_dirt < 100.0
	if (prank == Kid.Prank.FUSE and not fuse) or (prank == Kid.Prank.SOAP and not soap):
		return []
	match prank:
		Kid.Prank.BREAK: return _untouched(sim, POTS)
		Kid.Prank.DRAW: return _untouched(sim, WALLS)
		Kid.Prank.FUSE: return [HotelMap.FUSE_SPOT]
		Kid.Prank.SOAP: return [SOAP_SPOT]
	return [Vector2i(4, 6), Vector2i(14, 6), Vector2i(20, 6)]


func _untouched(sim: HotelSim, cells: Array[Vector2i]) -> Array[Vector2i]:
	return cells.filter(func(c: Vector2i) -> bool:
		return not sim.incidents.active.any(func(i: Incident) -> bool: return i.data.target == IncidentData.Target.PLACE and i.spot() == c))


func _step_kid(sim: HotelSim, kid: Kid, dt: float) -> void:
	# Ses parents s'en vont : il les suit.
	if not sim.guests.has(kid.parent) or kid.parent.checking_out or kid.parent.room == null:
		active.erase(kid)
	elif kid.moving():
		kid.advance(dt / sim.rules.minutes_per_tile)
	elif kid.state == Kid.State.GOING_BACK:
		active.erase(kid)
	else:
		kid.state = Kid.State.BUSY
		kid.left -= dt
		if kid.left <= 0.0:
			_misbehave(sim, kid)
			_go_back(sim, kid)


func _misbehave(sim: HotelSim, kid: Kid) -> void:
	var cell := Vector2i(kid.pos.round())
	sim.add_record("pranks")
	sim.today["pranks"] = sim.today.get("pranks", 0) + 1
	match kid.prank:
		Kid.Prank.BREAK: sim.incidents.place(sim, BROKEN, cell)
		Kid.Prank.DRAW: sim.incidents.place(sim, DRAWING, cell)
		Kid.Prank.FUSE: sim.incidents.start(sim, sim.incidents.known(&"blackout"))
		Kid.Prank.SOAP:
			sim.leisure.pool_dirt = 100.0
			sim.message.emit("De la mousse plein la piscine !", true)
			sim.cue.emit(&"alert")
		Kid.Prank.MESS: sim.filth.drop(sim, Mess.Kind.FOOD, cell, kid.parent)


## Un employé l'arrête à temps.
func catch_kid(sim: HotelSim, kid: Kid) -> void:
	kid.parent.satisfaction += sim.rules.kid_joy
	kid.parent.note("enfants bien surveillés")
	sim.add_record("kids")
	sim.today["kids"] = sim.today.get("kids", 0) + 1
	sim.message.emit("Bêtise évitée !", false)
	sim.cue.emit(&"fixed")
	_go_back(sim, kid)
	Restoration.check(sim)


func _go_back(sim: HotelSim, kid: Kid) -> void:
	kid.state = Kid.State.GOING_BACK
	kid.path = sim.map.path(kid.pos, kid.parent.room.stay_spot())


## 22 h : au lit.
func close() -> void:
	active.clear()
