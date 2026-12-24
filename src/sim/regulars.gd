class_name Regulars
extends RefCounted
## Le carnet des habitués : qui le devient, qui revient quand, et ce qu'un
## séjour réussi ou raté change. Ils prennent la place d'un client ordinaire :
## l'hôtel ne reçoit pas plus de monde.

const SINGLES: Array[String] = ["Dominique", "Maxime", "Morgan", "Charlie", "Alix", "Andréa", "Eden", "Swann"]
const GROUPS: Array[String] = ["Les Martin", "Les Garnier", "Les Lopez", "Les Nguyen", "Les Moreau", "Les Haddad", "Les Petit", "Les Leroy"]
## Retours prévus au plus dans une journée.
const PER_DAY: int = 2

var book: Array[Regular] = []
## Tirages à part : ils ne changent pas ceux des clients ordinaires.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


# --- Retours ----------------------------------------------------------------------

## Habitués attendus aujourd'hui, avec la chambre retirée de `free` pour chacun.
func returning(sim: HotelSim, free: Array[Room]) -> Array[Regular]:
	var out: Array[Regular] = []
	for r in book:
		if out.size() >= PER_DAY or r.next_day > sim.day or sim.guests.any(func(g: Guest) -> bool: return g.regular == r):
			continue
		for room in free:
			if room.type.capacity >= r.type.party_size and (r.wish != Regular.Wish.ROOM or room.number == r.room_number):
				free.erase(room)
				out.append(r)
				break
	return out


func plan_return(sim: HotelSim, r: Regular) -> void:
	r.next_day = sim.day + rng.randi_range(sim.rules.regular_days_min, sim.rules.regular_days_max)


# --- Pendant le séjour ------------------------------------------------------------

## Il n'a pas eu ce qu'il aime. Une seule remarque par séjour.
func disappoint(sim: HotelSim, g: Guest, wish: Regular.Wish) -> void:
	if g.regular == null or g.regular.wish != wish or g.wish_broken:
		return
	g.wish_broken = true
	sim.message.emit("%s : « Vous m'aviez oublié... »" % g.title(), true)


func check_room(sim: HotelSim, g: Guest) -> void:
	if g.regular != null and g.room.number != g.regular.room_number:
		disappoint(sim, g, Regular.Wish.ROOM)


# --- Départ -----------------------------------------------------------------------

## Avant l'avis : l'habitude compte dans la satisfaction. Renvoie le pourboire.
func settle(sim: HotelSim, g: Guest) -> int:
	if g.regular == null:
		return 0
	if g.wish_broken:
		g.satisfaction -= sim.rules.regular_penalty
		g.note("habitude oubliée")
		return 0
	g.satisfaction += sim.rules.regular_bonus
	g.note("comme chez soi")
	return sim.rules.regular_tip


## Après l'avis : il reviendra, ou pas. Un client ravi peut entrer au carnet.
func after_stay(sim: HotelSim, g: Guest, room_number: int) -> void:
	var r := g.regular
	if r != null:
		r.visits += 1
		sim.records["old_friend"] = maxi(sim.record("old_friend"), r.visits)
		if not g.wish_broken:
			sim.add_record("welcomed")
		if g.stars >= 4:
			plan_return(sim, r)
		else:
			lose(sim, g)
	elif g.stars == 5 and not g.critic and room_number > 0 and book.size() < sim.rules.regular_max and rng.randf() < sim.rules.regular_chance:
		_join(sim, g, room_number)


func _join(sim: HotelSim, g: Guest, room_number: int) -> void:
	var r := Regular.new()
	r.type = g.type
	var used := book.map(func(o: Regular) -> String: return o.name)
	var names := (SINGLES if g.type.party_size == 1 else GROUPS).filter(func(n: String) -> bool: return not used.has(n))
	r.name = names[rng.randi_range(0, names.size() - 1)]
	var wishes: Array[Regular.Wish] = [Regular.Wish.ROOM]
	if sim.serves_meals():
		wishes.append(Regular.Wish.MEALS)
	# Un client bruyant ne réclame pas le silence.
	if not g.type.noisy:
		wishes.append(Regular.Wish.QUIET)
	r.wish = wishes[rng.randi_range(0, wishes.size() - 1)]
	r.room_number = room_number
	plan_return(sim, r)
	book.append(r)
	sim.message.emit("%s : ravi, ce client reviendra ! Il aime %s." % [r.name, r.wish_text()] if g.type.party_size == 1 else "%s reviendront ! Ils aiment %s." % [r.name, r.wish_text()], true)


## Parti fâché, perdu ou refusé : on ne le reverra plus.
func lose(sim: HotelSim, g: Guest) -> void:
	if g.regular == null:
		return
	book.erase(g.regular)
	sim.message.emit("%s ne reviendr%s plus." % [g.regular.name, "a" if g.type.party_size == 1 else "ont"], true)
