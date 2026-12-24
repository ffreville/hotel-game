class_name Restaurant
extends RefCounted
## Petits-déjeuners, dîners et room service : tables, assiettes prêtes et
## déroulé du repas de chaque client. Une assiette nourrit un groupe entier.

const BREAKFAST_FROM: float = 7.0 * 60.0 + 20.0
const BREAKFAST_TO: float = 8.0 * 60.0 + 50.0
const DINNER_FROM: float = 18.0 * 60.0 + 45.0
const DINNER_TO: float = 20.0 * 60.0 + 30.0

var tables: Array[DiningTable] = []
## Assiettes prêtes sur le passe.
var plates: int = 0


func _init() -> void:
	for i in HotelMap.TABLES.size():
		tables.append(DiningTable.new(i, HotelMap.TABLES[i]))


# --- Prévoir ----------------------------------------------------------------------

func plan_breakfast(sim: HotelSim, g: Guest) -> void:
	_plan(sim, g, false, sim.rules.breakfast_chance, sim.rng.randf_range(BREAKFAST_FROM, BREAKFAST_TO))


func plan_dinner(sim: HotelSim, g: Guest) -> void:
	var at := maxf(sim.minute + 20.0, sim.rng.randf_range(DINNER_FROM, DINNER_TO))
	if at <= DINNER_TO + 15.0:
		_plan(sim, g, true, sim.rules.dinner_chance, at)


func _plan(sim: HotelSim, g: Guest, dinner: bool, chance: float, at: float) -> void:
	g.meal = Guest.Meal.NONE
	if not sim.serves_meals():
		return
	var skips := sim.rng.randf() >= chance
	if skips and not (g.regular != null and g.regular.wish == Regular.Wish.MEALS):
		return
	g.meal = Guest.Meal.PLANNED
	g.meal_is_dinner = dinner
	g.meal_in_room = sim.rng.randf() < sim.rules.room_service_chance
	g.meal_minute = at
	g.meal_waited = 0.0


# --- Déroulé ----------------------------------------------------------------------

## Fait avancer le repas d'un client dans sa chambre ou à table. Vrai tant
## que ce repas l'occupe : il ne sort pas et ne part pas avant la fin.
func step(sim: HotelSim, g: Guest, dt: float) -> bool:
	match g.meal:
		Guest.Meal.PLANNED:
			if sim.minute < g.meal_minute:
				return false
			if g.meal_in_room:
				g.meal = Guest.Meal.WAITING
				sim.message.emit("%d : room service !" % g.room.number, true)
				sim.cue.emit(&"bell")
				return true
			for table in tables:
				if table.available():
					table.guest = g
					g.table = table
					g.meal = Guest.Meal.WAITING
					g.state = Guest.State.TO_TABLE
					g.path = sim.map.path(g.pos, table.seat())
					return true
			# Plus de table : il patiente dans sa chambre.
			_wait(sim, g, dt)
			return g.meal != Guest.Meal.NONE
		Guest.Meal.WAITING:
			_wait(sim, g, dt)
			return true
		Guest.Meal.EATING:
			g.meal_left -= dt
			if g.meal_left <= 0.0:
				_leave_table(sim, g, true)
			return true
	return false


func _wait(sim: HotelSim, g: Guest, dt: float) -> void:
	g.meal_waited += dt
	if g.meal_waited >= sim.rules.meal_patience:
		miss(sim, g)


## Repas jamais servi.
func miss(sim: HotelSim, g: Guest) -> void:
	g.satisfaction -= sim.rules.meal_penalty
	g.note("repas jamais servi")
	sim.regulars.disappoint(sim, g, Regular.Wish.MEALS)
	sim.today["meals_missed"] += 1
	sim.message.emit("%s : repas jamais servi !" % g.title(), true)
	sim.cue.emit(&"lost")
	_leave_table(sim, g, false)


func _leave_table(sim: HotelSim, g: Guest, used: bool) -> void:
	g.meal = Guest.Meal.NONE
	if g.table != null:
		g.table.guest = null
		g.table.dirty = used
		g.table = null
		g.state = Guest.State.TO_ROOM
		g.path = sim.map.path(g.pos, g.room.stay_spot())


static func can_be_fed(g: Guest) -> bool:
	return g.meal == Guest.Meal.WAITING and (g.state == Guest.State.AT_TABLE or g.state == Guest.State.IN_ROOM)


func feed(sim: HotelSim, g: Guest) -> void:
	g.meal = Guest.Meal.EATING
	g.meal_left = sim.rules.eat_minutes
	g.bill += price(sim.rules, g)
	sim.today["meals"] += 1
	g.satisfaction += sim.rules.meal_joy
	if sim.night:
		sim.add_record("night_meals")
	if g.meal_waited <= sim.rules.meal_patience * 0.5:
		g.satisfaction += sim.rules.meal_bonus
		g.note("repas vite servi")
	else:
		sim.regulars.disappoint(sim, g, Regular.Wish.MEALS)


static func price(rules: HotelRules, g: Guest) -> int:
	var each := rules.dinner_price if g.meal_is_dinner else rules.breakfast_price
	return each * g.type.party_size + (rules.room_service_fee if g.meal_in_room else 0)


## Fermeture : on finit les assiettes entamées, le reste est perdu.
func close(sim: HotelSim) -> void:
	for g in sim.guests:
		if g.meal == Guest.Meal.WAITING:
			miss(sim, g)
		g.meal = Guest.Meal.NONE
		g.table = null
	plates = 0
	for table in tables:
		table.guest = null
		table.dirty = false


## Groupes qui attendent une assiette en ce moment.
func waiting(sim: HotelSim) -> int:
	return sim.guests.filter(can_be_fed).size()
