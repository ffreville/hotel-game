class_name Filth
extends RefCounted
## Les saletés au sol. À chaque trajet, un client a une petite chance d'en
## laisser une (HotelRules.mess_chance). Ceux qui passent à côté sont dégoûtés.

## Sols où l'on salit : hall, couloir, restaurant, bar, salle de jeux et bord de piscine.
const PLACES: String = "._rbgp"

var active: Array[Mess] = []
## Tirage à part, pour ne pas changer les autres événements.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Un pas de ce client.
func walk(sim: HotelSim, g: Guest) -> void:
	if not g.strolling:
		g.strolling = true
		g.mess_after = -1
		var wet := sim.shop.has(&"pool") and HotelMap.POOL_WATER.has_point(Vector2i(g.pos.round()))
		if sim.day >= sim.rules.mess_first_day and rng.randf() < (sim.rules.wet_chance if wet else sim.rules.mess_chance):
			g.mess_kind = Mess.Kind.WATER if wet else _kind(sim, g)
			g.mess_after = rng.randi_range(1, maxi(1, g.path.size() - 1))
	var cell := Vector2i(g.pos.round())
	if g.mess_after >= 0 and g.path.size() <= g.mess_after and _free(sim, cell):
		g.mess_after = -1
		drop(sim, g.mess_kind as Mess.Kind, cell, g)
	for mess in active:
		if g.messes_seen < sim.rules.mess_seen_max and g.pos.distance_to(Vector2(mess.cell)) <= 1.0 and not mess.seen.has(g):
			mess.seen.append(g)
			g.messes_seen += 1
			g.satisfaction -= sim.rules.mess_penalty
			g.note("sol sale")


func drop(sim: HotelSim, kind: Mess.Kind, cell: Vector2i, by: Guest = null) -> Mess:
	var mess := Mess.new(kind, cell)
	if by != null:
		mess.seen.append(by)
	active.append(mess)
	return mess


func clean(sim: HotelSim, mess: Mess) -> void:
	active.erase(mess)
	sim.add_record("mopped")
	sim.today["mopped"] = sim.today.get("mopped", 0) + 1
	sim.cue.emit(&"clean")
	Restoration.check(sim)


## À 22 h : un soir propre, c'est une trace au plus.
func evening(sim: HotelSim) -> void:
	for mess in active:
		mess.seen = mess.seen.filter(func(g: Guest) -> bool: return sim.guests.has(g))
	if active.size() <= 1:
		sim.add_record("clean_nights")
		Restoration.check(sim)


## Ce qu'il laisse dépend d'où il vient.
func _kind(sim: HotelSim, g: Guest) -> Mess.Kind:
	var from := Vector2i(g.pos.round())
	var odds := PackedFloat32Array([0.0, 1.0, 2.0, 1.0, 5.0])
	if from == HotelMap.ENTRANCE:
		odds = PackedFloat32Array([4.0, 0.0, 0.0, 0.0, 1.0])
	else:
		match HotelMap.tile_with(from, _open(sim)):
			"r": odds = PackedFloat32Array([0.0, 1.0, 0.0, 4.0, 0.0])
			"b": odds = PackedFloat32Array([0.0, 3.0, 2.0, 0.0, 0.0])
	return rng.rand_weighted(odds) as Mess.Kind


func _free(sim: HotelSim, cell: Vector2i) -> bool:
	return cell != HotelMap.ENTRANCE and active.size() < sim.rules.mess_max and HotelMap.tile_with(cell, _open(sim)) in PLACES \
		and not active.any(func(m: Mess) -> bool: return m.cell == cell)


func _open(sim: HotelSim) -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in HotelMap.WINGS:
		if sim.shop.has(id):
			out.append(id)
	return out
