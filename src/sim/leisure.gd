class_name Leisure
extends RefCounted
## Bar et salle de jeux, à construire, et piscine du resort. Les clients y vont d'eux-mêmes ;
## servir à boire et relever les pièces des machines, c'est au joueur de le demander.

const BAR_FROM: float = 17.0 * 60.0
const GAMES_FROM: float = 14.0 * 60.0
## Plus personne ne s'y installe après cette heure.
const LAST: float = 21.0 * 60.0
## Un repas prévu d'ici là passe d'abord.
const MEAL_SOON: float = 45.0

const BAR: Array[Vector2i] = [Vector2i(1, 15), Vector2i(3, 15), Vector2i(2, 17), Vector2i(4, 17)]
const BAR_FACING: Array[Vector2] = [Vector2.UP, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]
## Place derrière le comptoir pour servir chacune de ces places.
const BAR_STAFF: Array[Vector2i] = [Vector2i(1, 13), Vector2i(3, 13), Vector2i(2, 13), Vector2i(4, 13)]
const GAMES: Array[Vector2i] = [Vector2i(45, 4), Vector2i(47, 4), Vector2i(49, 4), Vector2i(48, 8)]
const GAMES_FACING: Array[Vector2] = [Vector2.UP, Vector2.UP, Vector2.UP, Vector2.LEFT]
const POOL: Array[Vector2i] = [Vector2i(11, 14), Vector2i(14, 14), Vector2i(17, 14), Vector2i(12, 16), Vector2i(15, 16), Vector2i(18, 16)]
const POOL_FROM: float = 9.5 * 60.0
const POOL_LAST: float = 18.0 * 60.0
const COINS_SPOT: Vector2i = Vector2i(46, 4)

## Euros dans les machines, à relever. Pleines, elles ne marchent plus.
var coins: int = 0
## Saleté de l'eau, de 0 à 100. À 100, plus personne ne se baigne.
var pool_dirt: float = 0.0
## Tirages à part : construire une pièce ne change pas les clients qui viendront.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


## Envies du client pour la fin de journée, quand il rejoint sa chambre.
func plan(sim: HotelSim, g: Guest) -> void:
	g.bar_minute = _when(sim, &"bar", g.type.bar_taste, BAR_FROM)
	g.games_minute = _when(sim, &"games", g.type.games_taste, GAMES_FROM)
	g.pool_minute = _when(sim, &"pool", g.type.pool_taste, POOL_FROM, POOL_LAST)


## Matin d'un séjour : un bain avant de sortir.
func plan_morning(sim: HotelSim, g: Guest) -> void:
	if g.nights_left > 0:
		g.pool_minute = _when(sim, &"pool", g.type.pool_taste, POOL_FROM, 12.0 * 60.0)
		if g.pool_minute >= 0.0:
			g.out_minute = maxf(g.out_minute, g.pool_minute + 15.0)


func _when(sim: HotelSim, wing: StringName, taste: float, from: float, last: float = LAST) -> float:
	if not sim.shop.has(wing) or rng.randf() >= taste:
		return -1.0
	var soonest := maxf(from, sim.minute + 15.0)
	return rng.randf_range(soonest, last - 15.0) if soonest < last - 15.0 else -1.0


## Client dans sa chambre : y va-t-il maintenant ?
func leave_room(sim: HotelSim, g: Guest) -> void:
	if sim.minute > LAST or (g.meal == Guest.Meal.PLANNED and g.meal_minute < sim.minute + MEAL_SOON):
		return
	if g.pool_minute >= 0.0 and sim.minute >= g.pool_minute:
		if sim.minute > POOL_LAST or pool_dirt >= 100.0:
			g.pool_minute = -1.0
			if pool_dirt >= 100.0:
				g.satisfaction -= sim.rules.pool_penalty
				g.note("piscine fermée")
		else:
			_go(sim, g, &"pool", POOL)
	elif g.bar_minute >= 0.0 and sim.minute >= g.bar_minute:
		_go(sim, g, &"bar", BAR)
	elif g.games_minute >= 0.0 and sim.minute >= g.games_minute and not full(sim):
		_go(sim, g, &"games", GAMES)


func _go(sim: HotelSim, g: Guest, place: StringName, spots: Array[Vector2i]) -> void:
	for i in spots.size():
		if not sim.guests.any(func(o: Guest) -> bool: return o.fun_place == place and o.fun_spot == i):
			g.fun_place = place
			g.fun_spot = i
			g.state = Guest.State.TO_FUN
			g.path = sim.map.path(g.pos, spots[i])
			if place == &"bar":
				g.bar_minute = -1.0
			elif place == &"pool":
				g.pool_minute = -1.0
			else:
				g.games_minute = -1.0
			return


func arrive(sim: HotelSim, g: Guest) -> void:
	g.state = Guest.State.AT_FUN
	g.fun_waited = 0.0
	g.fun_left = 0.0
	if g.fun_place == &"games":
		g.facing = GAMES_FACING[g.fun_spot]
		g.fun_left = sim.rules.play_minutes
	elif g.fun_place == &"pool":
		g.facing = Vector2.DOWN
		g.fun_left = sim.rules.swim_minutes
	else:
		g.facing = BAR_FACING[g.fun_spot]


func step(sim: HotelSim, g: Guest, dt: float) -> void:
	if g.fun_left > 0.0:
		g.fun_left -= dt
		if g.fun_left <= 0.0:
			if g.fun_place == &"games":
				coins = mini(sim.rules.coins_max, coins + sim.rules.play_price * g.type.party_size)
				g.satisfaction += sim.rules.play_joy
				g.note("salle de jeux")
			elif g.fun_place == &"pool":
				_swum(sim, g)
			_back(sim, g)
		return
	# On ne s'impatiente plus quand le verre arrive.
	if sim.staff.any(func(s: Staff) -> bool: return s.work_left > 0.0 and s.queue[0]["task"] == Staff.Task.DRINK and s.queue[0]["target"] == g):
		return
	g.fun_waited += dt
	if g.fun_waited >= sim.rules.drink_patience:
		g.satisfaction -= sim.rules.drink_penalty
		g.note("personne au bar")
		sim.message.emit("%s : personne au bar !" % g.title(), true)
		_back(sim, g)


func murky(sim: HotelSim) -> bool:
	return pool_dirt >= sim.rules.pool_murky


func _swum(sim: HotelSim, g: Guest) -> void:
	if murky(sim):
		g.satisfaction -= sim.rules.pool_penalty
		g.note("eau trouble")
	else:
		g.satisfaction += sim.rules.swim_joy
		g.note("piscine")
	g.bill += sim.rules.swim_price * g.type.party_size
	pool_dirt = minf(100.0, pool_dirt + sim.rules.pool_dirt)
	sim.add_record("swims")
	Restoration.check(sim)


func treat_pool(sim: HotelSim) -> void:
	pool_dirt = 0.0
	sim.money -= sim.rules.pool_cost
	sim.today["repairs"] += sim.rules.pool_cost
	sim.cue.emit(&"clean")


func _back(sim: HotelSim, g: Guest) -> void:
	forget(g)
	g.state = Guest.State.TO_ROOM
	g.path = sim.map.path(g.pos, g.room.stay_spot())


static func forget(g: Guest) -> void:
	g.fun_place = &""
	g.fun_spot = -1
	g.fun_left = 0.0
	g.fun_waited = 0.0


## À la fermeture : tout le monde au lit.
func close(sim: HotelSim) -> void:
	for g in sim.guests:
		forget(g)
		g.bar_minute = -1.0
		g.games_minute = -1.0
		g.pool_minute = -1.0


static func waits_for_drink(g: Guest) -> bool:
	return g.state == Guest.State.AT_FUN and g.fun_place == &"bar" and g.fun_left <= 0.0


func waiting(sim: HotelSim) -> Array[Guest]:
	return sim.guests.filter(waits_for_drink)


static func drink_price(rules: HotelRules, g: Guest) -> int:
	return rules.drink_price * g.type.party_size


func serve(sim: HotelSim, g: Guest) -> void:
	g.fun_left = sim.rules.sip_minutes
	g.bill += drink_price(sim.rules, g)
	g.satisfaction += sim.rules.drink_joy
	g.note("un verre au bar")
	var cost := sim.rules.drink_cost * g.type.party_size
	sim.money -= cost
	sim.today["food"] += cost
	sim.today["drinks"] = sim.today.get("drinks", 0) + 1
	sim.add_record("drinks")
	sim.cue.emit(&"plate")


func full(sim: HotelSim) -> bool:
	return coins >= sim.rules.coins_max


func collect(sim: HotelSim) -> void:
	sim.money += coins
	sim.today["income"] += coins
	sim.add_record("coins", coins)
	sim.today["coins"] = sim.today.get("coins", 0) + coins
	sim.message.emit("Machines relevées : +%d €" % coins, false)
	coins = 0
	sim.cue.emit(&"coin")
