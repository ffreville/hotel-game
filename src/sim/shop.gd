class_name Shop
extends RefCounted
## Boutique : ce qui est à vendre, ce qui est installé. Tout se commande à
## n'importe quelle heure et prend du temps (voir Works).

var types: Array[UpgradeData]
## Types de chambres qu'on peut construire dans l'aile est.
var buildable: Array[RoomTypeData] = []
## Améliorations de l'hôtel déjà installées : id -> nombre.
var owned: Dictionary = {}
var spent: int = 0


func _init(p_types: Array[UpgradeData], room_types: Array[RoomTypeData]) -> void:
	types = p_types
	for type in room_types:
		if type.build_price > 0 and not buildable.has(type):
			buildable.append(type)


func count(upgrade: UpgradeData, room: Room = null) -> int:
	return room.upgrades.count(upgrade) if upgrade.per_room else owned.get(upgrade.id, 0)


func has(id: StringName) -> bool:
	return owned.get(id, 0) > 0


## Vrai si cet hôtel a, ou peut construire, cette pièce.
func offers(id: StringName) -> bool:
	return types.any(func(u: UpgradeData) -> bool: return u.id == id)


## Pourquoi l'achat est impossible, ou "".
func refusal(sim: HotelSim, upgrade: UpgradeData, room: Room = null) -> String:
	if upgrade.per_room and room == null:
		return "Choisis d'abord une chambre."
	if not sim.rating.unlocked(upgrade.stars):
		return "Il faut %d étoiles." % upgrade.stars
	if count(upgrade, room) >= upgrade.max_count:
		return "Acheté"
	if count(upgrade, room) + sim.works.pending(upgrade, room) >= upgrade.max_count:
		return "En cours"
	if upgrade.standing > 0 and room.standing() >= Room.MAX_STANDING:
		return "Maximum"
	if upgrade.per_room:
		if room.closed:
			return "En travaux"
		if room.guest != null:
			return "Occupée"
		if room.incident != null:
			return "En panne"
		if room.worker != null:
			return "Ménage"
	if upgrade.linen == 0 and not upgrade.delivery and sim.works.sites() >= sim.rules.sites_max:
		return "%d chantiers" % sim.rules.sites_max
	if sim.money < upgrade.price:
		return "Trop cher."
	return ""


## Commande et paie. Renvoie "" si c'est fait, sinon la raison.
func buy(sim: HotelSim, upgrade: UpgradeData, room: Room = null) -> String:
	var reason := refusal(sim, upgrade, room)
	if reason != "":
		return reason
	_pay(sim, upgrade.price)
	var job := Job.new()
	job.upgrade = upgrade
	job.room = room
	sim.works.start(job, upgrade.hours)
	return ""


func _pay(sim: HotelSim, price: int) -> void:
	sim.invest(price)
	spent += price


## Fin des travaux ou livraison.
func install(sim: HotelSim, upgrade: UpgradeData, room: Room = null) -> void:
	if upgrade.per_room:
		room.upgrades.append(upgrade)
		# Une baignoire prend une case, comme après une reprise de partie.
		sim.map.add_room(room)
		sim.step_aside()
		return
	owned[upgrade.id] = count(upgrade) + 1
	sim.shelf += upgrade.linen
	if upgrade.id == &"cat":
		sim.adopt_cat()
	if upgrade.wing:
		sim.map.open_wing(upgrade.id)
	# Ces règles sont la copie de cette partie, pas le fichier partagé.
	sim.rules.plates_per_batch += upgrade.plates
	sim.rules.wash_minutes *= upgrade.machine_time
	sim.rules.dry_minutes *= upgrade.machine_time
	sim.rules.welcome += upgrade.welcome
	sim.rules.meal_joy += upgrade.meal_joy
	sim.rules.hall_wait *= upgrade.hall_wait
	sim.rules.tip_jar += upgrade.tip_jar
	sim.rules.mess_chance *= upgrade.mess_rate
	sim.rules.mop_time *= upgrade.mop_time
	sim.rules.kid_chance *= upgrade.kid_rate
	sim.rules.kid_minutes *= upgrade.kid_time
	sim.rules.pool_dirt *= upgrade.pool_dirt_rate


## Chambres possibles à cet emplacement. Une ruine garde son type d'origine.
func choices(sim: HotelSim, lot: int) -> Array[RoomTypeData]:
	if sim.hotel.ruined():
		return [sim.hotel.rooms[lot]]
	return buildable


func build_refusal(sim: HotelSim, lot: int, type: RoomTypeData) -> String:
	var ruin := sim.hotel.ruined()
	if (lot < Room.PER_WING and not ruin) or lot < 0 or lot >= Room.LOTS or sim.room_at(lot) != null:
		return "Emplacement occupé."
	if sim.works.on_lot(lot) != null:
		return "En cours"
	if ruin and not choices(sim, lot).has(type):
		return "Impossible ici."
	if not ruin and not sim.rating.unlocked(type.stars):
		return "Il faut %d étoiles." % type.stars
	if sim.works.sites() >= sim.rules.sites_max:
		return "%d chantiers" % sim.rules.sites_max
	if sim.money < type.build_price:
		return "Trop cher."
	return ""


## Lance le chantier d'une chambre.
func build(sim: HotelSim, lot: int, type: RoomTypeData) -> String:
	var reason := build_refusal(sim, lot, type)
	if reason != "":
		return reason
	_pay(sim, type.build_price)
	var job := Job.new()
	job.kind = Job.Kind.BUILD
	job.lot = lot
	job.type = type
	sim.works.start(job, type.build_hours)
	return ""


## Chambre finie, avec sa parure sur le lit.
func open_room(sim: HotelSim, lot: int, type: RoomTypeData) -> void:
	sim.rules.daily_costs += sim.rules.room_upkeep
	var room := Room.new(lot, type)
	sim.rooms.append(room)
	sim.map.add_room(room)
