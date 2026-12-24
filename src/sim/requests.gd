class_name Requests
extends RefCounted
## Demandes spéciales : un oreiller en soirée, un réveil à 6 h, un taxi au
## départ. Le client les annonce, et c'est au joueur d'y penser à temps.

const WAKE_FROM: float = 29.0 * 60.0 + 50.0
const WAKE_TO: float = 30.0 * 60.0 + 45.0
## Dernière heure pour demander, par Request.Kind.
const LAST_ASK: Array[float] = [21.0 * 60.0, 21.5 * 60.0, 9.5 * 60.0]
## Heures où chaque demande peut tomber, par Request.Kind.
const ASK_FROM: Array[float] = [17.5 * 60.0, 19.5 * 60.0, 7.2 * 60.0]

var active: Array[Request] = []
## Prévues aujourd'hui : {"minute": float, "kind": Request.Kind}, par heure.
var planned: Array[Dictionary] = []
## Tirages à part : ils ne changent pas ceux des clients et des pannes.
var rng: RandomNumberGenerator = RandomNumberGenerator.new()


func plan_day(sim: HotelSim) -> void:
	planned.clear()
	# Le premier jour, on apprend. Sans pannes au catalogue (tests), rien.
	if sim.day < 2 or sim.incidents.types.is_empty():
		return
	@warning_ignore("integer_division")
	for i in 1 + sim.rating.stars / 2:
		var kind: Request.Kind = rng.randi_range(0, 2) as Request.Kind
		planned.append({"minute": rng.randf_range(ASK_FROM[kind], LAST_ASK[kind]), "kind": kind})
	planned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["minute"] < b["minute"])


func of_guest(g: Guest) -> Request:
	for r in active:
		if r.guest == g:
			return r
	return null


func step(sim: HotelSim) -> void:
	while not planned.is_empty() and planned[0]["minute"] <= sim.minute:
		var event: Dictionary = planned.pop_front()
		if ask(sim, event["kind"]) == null and sim.minute + 15.0 <= LAST_ASK[event["kind"]]:
			# Personne pour demander maintenant : un peu plus tard, peut-être.
			event["minute"] = sim.minute + 15.0
			planned.push_front(event)
			planned.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["minute"] < b["minute"])
	for r: Request in active.duplicate():
		if r.kind == Request.Kind.WAKE and not r.rung and r.open(sim.minute):
			r.rung = true
			sim.message.emit("6h bientôt : réveille la %d !" % r.room_number, true)
			sim.cue.emit(&"bell")
			sim.night_call.emit()
		elif sim.minute > r.until:
			miss(sim, r)


## Un client au hasard fait cette demande. Null si personne ne peut.
func ask(sim: HotelSim, kind: Request.Kind) -> Request:
	var able := sim.guests.filter(func(g: Guest) -> bool:
		if g.state != Guest.State.IN_ROOM or g.meal == Guest.Meal.WAITING or of_guest(g) != null:
			return false
		return kind != Request.Kind.TAXI or g.checkout_minute >= 0.0)
	if able.is_empty():
		return null
	var r := Request.new()
	r.kind = kind
	r.guest = able[rng.randi_range(0, able.size() - 1)]
	r.room_number = r.guest.room.number
	r.from = WAKE_FROM if kind == Request.Kind.WAKE else sim.minute
	r.until = WAKE_TO if kind == Request.Kind.WAKE else sim.minute + sim.rules.request_minutes
	if kind == Request.Kind.TAXI:
		# Le temps d'appeler avant qu'il descende régler.
		r.guest.checkout_minute = maxf(r.guest.checkout_minute, sim.minute + 30.0)
	active.append(r)
	sim.message.emit("%d : %s" % [r.room_number, ["un oreiller de plus, s'il vous plaît !", "réveillez-moi à 6h demain !", "un taxi, s'il vous plaît !"][kind]], true)
	sim.cue.emit(&"bell")
	return r


func finish(sim: HotelSim, r: Request) -> void:
	active.erase(r)
	r.guest.satisfaction += sim.rules.request_bonus
	r.guest.note("aux petits soins")
	sim.money += sim.rules.request_tip
	sim.today["income"] += sim.rules.request_tip
	sim.add_record("requests")
	sim.message.emit("%s : merci ! +%d €" % [r.guest.title(), sim.rules.request_tip], false)
	sim.cue.emit(&"coin")


func miss(sim: HotelSim, r: Request) -> void:
	active.erase(r)
	r.guest.satisfaction -= sim.rules.request_penalty
	r.guest.note(Request.MISSED[r.kind])
	sim.message.emit("%s : %s !" % [r.guest.title(), Request.MISSED[r.kind]], true)
	sim.cue.emit(&"lost")


## À 22 h, il est trop tard pour l'oreiller. Le réveil, lui, attend le matin.
func evening(sim: HotelSim) -> void:
	planned.clear()
	for r: Request in active.duplicate():
		if r.kind != Request.Kind.WAKE:
			miss(sim, r)


## Le client s'en va : ce qu'il attendait encore est raté.
func close(sim: HotelSim, g: Guest) -> void:
	var r := of_guest(g)
	if r != null:
		miss(sim, r)
