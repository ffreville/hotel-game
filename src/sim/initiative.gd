class_name Initiative
## Employés autonomes : sans ordre depuis un moment, ils choisissent seuls leur
## prochaine tâche, une à la fois. Personne ne prend ce qu'un autre a déjà en
## file, et un ordre du joueur passe toujours avant (HotelSim.order).
## Les chambres des clients, les achats et les formations restent au joueur.

## Tâches qu'une seule personne fait à la fois, même sans cible.
const ALONE: Array[Staff.Task] = [Staff.Task.WASHER, Staff.Task.DRYER, Staff.Task.COOK, Staff.Task.TOOLS, Staff.Task.COINS, Staff.Task.POOL]
## Compétence des gestes que Staff.TASK_SKILLS ne compte pas.
const OTHER_SKILLS: Dictionary = {Staff.Task.FEED: Staff.Skill.KITCHEN, Staff.Task.PILLOW: Staff.Skill.CLEAN}
## Quelqu'un dont c'est la spécialité, ou qui a déjà le nécessaire en main, passe avant.
const SPECIALTY_BONUS: float = 12.0
const READY_BONUS: float = 10.0
const PER_TILE: float = 0.4
## Rien à faire : on regarde de nouveau après ce temps.
const LOOK_AGAIN: float = 1.0
const MEAL_SOON: float = 30.0


static func step(sim: HotelSim, dt: float) -> void:
	var free: Array[Staff] = []
	for s in sim.staff:
		if not s.auto or s.absent or not s.queue.is_empty():
			s.idle = 0.0
			continue
		s.idle += dt
		if s.idle >= sim.rules.initiative_minutes:
			free.append(s)
	# Le couple personne et tâche qui convient le mieux d'abord, puis le suivant.
	while not free.is_empty():
		var best := {}
		for s in free:
			for job in _jobs(sim, s):
				if best.is_empty() or job["score"] > best["score"]:
					best = job
					best["who"] = s
		if best.is_empty():
			break
		var who: Staff = best["who"]
		_begin(sim, who, best["task"], best["target"])
		free.erase(who)
	for s in free:
		s.idle = sim.rules.initiative_minutes - LOOK_AGAIN


static func _begin(sim: HotelSim, who: Staff, task: Staff.Task, target: RefCounted) -> void:
	who.path = []
	for first in needs(sim, who, task, target):
		who.queue.append({"task": first, "target": null, "own": true})
	who.queue.append({"task": task, "target": target, "own": true})


## Ce qu'il faut faire avant cette tâche (prendre des draps, des assiettes, les
## outils, poser le linge sale), en comptant les ordres qui resteront en file.
static func needs(sim: HotelSim, who: Staff, task: Staff.Task, target: RefCounted) -> Array[Staff.Task]:
	var out: Array[Staff.Task] = []
	var kept := sim.kept_orders(who)
	var queued := func(t: Staff.Task) -> int:
		return kept.filter(func(o: Dictionary) -> bool: return o["task"] == t).size()
	var rules := sim.rules
	match task:
		Staff.Task.CLEAN:
			if who.dirty_linen + queued.call(Staff.Task.CLEAN) >= rules.carry_dirty and queued.call(Staff.Task.DROP) == 0:
				out.append(Staff.Task.DROP)
			if who.clean_linen + queued.call(Staff.Task.TAKE) * rules.carry_clean - queued.call(Staff.Task.CLEAN) <= 0:
				out.append(Staff.Task.TAKE)
		Staff.Task.FEED:
			if who.plates + queued.call(Staff.Task.PLATES) * rules.carry_plates - queued.call(Staff.Task.FEED) <= 0:
				if who.dirty_linen + queued.call(Staff.Task.CLEAN) > 0 and queued.call(Staff.Task.DROP) == 0:
					out.append(Staff.Task.DROP)
				out.append(Staff.Task.PLATES)
		Staff.Task.REPAIR:
			if (target as Incident).data.needs_tools and not who.has_tools and queued.call(Staff.Task.TOOLS) == 0:
				out.append(Staff.Task.TOOLS)
	return out


## Vrai si ce qu'il faut d'abord est là : draps, assiettes ou outils que
## personne d'autre n'est déjà parti chercher. Un ordre du joueur (`taking`)
## passe devant ce que les autres ont choisi seuls.
static func can_prepare(sim: HotelSim, who: Staff, first: Array[Staff.Task], taking: bool = false) -> bool:
	var others := func(t: Staff.Task) -> int:
		return sim.staff.filter(func(s: Staff) -> bool: return s != who and s.has_order(t) and not (taking and s.queue[s.find_order(t)].get("own", false))).size()
	if first.has(Staff.Task.TAKE) and sim.shelf <= others.call(Staff.Task.TAKE) * sim.rules.carry_clean:
		return false
	if first.has(Staff.Task.PLATES) and sim.restaurant.plates <= others.call(Staff.Task.PLATES) * sim.rules.carry_plates:
		return false
	return not first.has(Staff.Task.TOOLS) or (sim.tools_available() and others.call(Staff.Task.TOOLS) == 0)


# --- Choisir ----------------------------------------------------------------------

## Tâches que cette personne peut commencer : {"task", "target", "score"}.
static func _jobs(sim: HotelSim, who: Staff) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if sim.serving == null and not sim.staff.any(func(s: Staff) -> bool: return s.queue.any(func(o: Dictionary) -> bool: return o["task"] == Staff.Task.SERVE)):
		for g in sim.guests:
			if sim.can_be_served(g):
				_add(out, sim, who, Staff.Task.SERVE, g, 88.0 + minf(10.0, g.waited * 0.1), HotelMap.DESK_STAFF[0])
	for r in sim.requests.active:
		if r.open(sim.minute):
			_add(out, sim, who, r.task(), r, 80.0, HotelMap.DESK_STAFF[0] if r.kind == Request.Kind.TAXI else sim._door_of(r))
	for i in sim.incidents.active:
		_add(out, sim, who, Staff.Task.REPAIR, i, 66.0 + minf(20.0, i.data.drain * 20.0), i.spot())
	_meals(out, sim, who)
	if who.has_tools and not sim.incidents.active.any(func(i: Incident) -> bool: return i.data.needs_tools and not _taken(sim, Staff.Task.REPAIR, i)):
		_add(out, sim, who, Staff.Task.TOOLS, null, 55.0, HotelMap.TOOLS_SPOT)
	# La nuit, on ne se lève que pour ce qui presse.
	if sim.night:
		return out
	if who.tired(sim.rules) and not sim.staff.any(func(s: Staff) -> bool: return s.has_order(Staff.Task.BREAK)):
		_add(out, sim, who, Staff.Task.BREAK, null, 79.0 if who.energy > sim.rules.tired_below / 2.0 else 99.0, HotelMap.COFFEE_SPOT)
	for g in sim.leisure.waiting(sim):
		_add(out, sim, who, Staff.Task.DRINK, g, 74.0, Leisure.BAR_STAFF[g.fun_spot])
	if sim.leisure.coins * 2 >= sim.rules.coins_max:
		_add(out, sim, who, Staff.Task.COINS, null, 34.0, Leisure.COINS_SPOT)
	if sim.cat != null and not sim.cat.fed:
		_add(out, sim, who, Staff.Task.CAT, sim.cat, 45.0, Vector2i(sim.cat.pos.round()))
	for kid in sim.kids.active:
		if kid.stoppable():
			_add(out, sim, who, Staff.Task.KID, kid, 90.0, Vector2i(kid.pos.round()))
	if sim.leisure.murky(sim):
		_add(out, sim, who, Staff.Task.POOL, null, 73.0, HotelMap.POOL_SPOT)
	for mess in sim.filth.active:
		_add(out, sim, who, Staff.Task.MOP, mess, 60.0, mess.cell)
	_linen(out, sim, who)
	return out


static func _meals(out: Array[Dictionary], sim: HotelSim, who: Staff) -> void:
	var soon := 0
	for g in sim.guests:
		if Restaurant.can_be_fed(g):
			_add(out, sim, who, Staff.Task.FEED, g, 84.0 + minf(10.0, g.meal_waited * 0.2), g.table.serve_spot() if g.table != null else g.room.work_spot())
		if g.meal == Guest.Meal.WAITING or (g.meal == Guest.Meal.PLANNED and g.meal_minute < sim.minute + MEAL_SOON):
			soon += 1
	var ready := sim.restaurant.plates
	for s in sim.staff:
		ready += s.plates
	if ready < soon and sim.out_of_order(IncidentData.Target.STOVE) == "" and sim.restaurant.plates + sim.rules.plates_per_batch <= sim.rules.pass_capacity:
		_add(out, sim, who, Staff.Task.COOK, null, 82.0, HotelMap.STOVE_SPOT)
	if who.plates > 0 and soon == 0:
		_add(out, sim, who, Staff.Task.TRASH, null, 20.0, HotelMap.TRASH_SPOT)
	var full := sim.restaurant.tables.all(func(t: DiningTable) -> bool: return not t.available())
	for table in sim.restaurant.tables:
		if table.dirty:
			_add(out, sim, who, Staff.Task.CLEAR, table, 76.0 if full else 42.0, table.serve_spot())


static func _linen(out: Array[Dictionary], sim: HotelSim, who: Staff) -> void:
	var work := false
	for room in sim.rooms:
		if room.can_be_cleaned() and not room.blocked():
			if not _taken(sim, Staff.Task.CLEAN, room):
				work = true
			# D'abord les chambres promises, puis les vides, puis les séjours.
			var score := 36.0 if room.state != Room.State.DIRTY else (72.0 if room.guest != null else 52.0)
			_add(out, sim, who, Staff.Task.CLEAN, room, score, room.work_spot())
	if who.dirty_linen > 0 and (not work or sim.shelf == 0):
		_add(out, sim, who, Staff.Task.DROP, null, 50.0, HotelMap.BIN_SPOT)
	var washer_ok := sim.out_of_order(IncidentData.Target.WASHER) == ""
	# Plus de draps : la lessive passe devant.
	var hurry := 20.0 if sim.shelf == 0 else 0.0
	if sim.dryer.done() and sim.out_of_order(IncidentData.Target.DRYER) == "":
		_add(out, sim, who, Staff.Task.DRYER, null, 49.0 + hurry, HotelMap.DRYER_SPOT)
	if washer_ok and ((sim.washer.done() and sim.dryer.empty()) or (sim.washer.empty() and (sim.dirty_bin >= 2 or (sim.dirty_bin > 0 and sim.shelf == 0)))):
		_add(out, sim, who, Staff.Task.WASHER, null, 47.0 + hurry, HotelMap.WASHER_SPOT)


static func _taken(sim: HotelSim, task: Staff.Task, target: RefCounted) -> bool:
	return sim.staff.any(func(s: Staff) -> bool: return s.has_order(task, target))


static func _add(out: Array[Dictionary], sim: HotelSim, who: Staff, task: Staff.Task, target: RefCounted, score: float, at: Vector2i) -> void:
	if (target != null or task in ALONE) and _taken(sim, task, target):
		return
	var first := needs(sim, who, task, target)
	if not can_prepare(sim, who, first) or sim.order_refusal(who, task, target) != "":
		return
	if who.specialty >= 0 and Staff.TASK_SKILLS.get(task, OTHER_SKILLS.get(task, -1)) == who.specialty:
		score += SPECIALTY_BONUS
	if first.is_empty() and task in [Staff.Task.CLEAN, Staff.Task.FEED, Staff.Task.REPAIR]:
		score += READY_BONUS
	score -= (absf(who.pos.x - at.x) + absf(who.pos.y - at.y)) * PER_TILE
	out.append({"task": task, "target": target, "score": score})
