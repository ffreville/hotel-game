class_name Shop
extends RefCounted
## Boutique du soir : ce qui est à vendre, ce qui est acheté.

var types: Array[UpgradeData]
## Types de chambres qu'on peut construire à l'étage.
var buildable: Array[RoomTypeData] = []
## Améliorations de l'hôtel déjà achetées : id -> nombre.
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


## Ouverte tous les soirs, après le bilan.
func is_open(sim: HotelSim) -> bool:
	return sim.day_over


## Pourquoi l'achat est impossible, ou "".
func refusal(sim: HotelSim, upgrade: UpgradeData, room: Room = null) -> String:
	if not is_open(sim):
		return "La boutique est fermée."
	if upgrade.per_room and room == null:
		return "Choisis d'abord une chambre."
	if not sim.rating.unlocked(upgrade.stars):
		return "Il faut %d étoiles." % upgrade.stars
	if count(upgrade, room) >= upgrade.max_count:
		return "Déjà acheté."
	if upgrade.standing > 0 and room.standing() >= Room.MAX_STANDING:
		return "Déjà au maximum."
	if sim.money < upgrade.price:
		return "Trop cher."
	return ""


## Renvoie "" si c'est acheté, sinon la raison.
func buy(sim: HotelSim, upgrade: UpgradeData, room: Room = null) -> String:
	var reason := refusal(sim, upgrade, room)
	if reason != "":
		return reason
	sim.money -= upgrade.price
	spent += upgrade.price
	sim.cue.emit(&"buy")
	if upgrade.per_room:
		room.upgrades.append(upgrade)
		# Une baignoire prend une case, comme après une reprise de partie.
		sim.map.add_room(room)
		return ""
	owned[upgrade.id] = count(upgrade) + 1
	sim.shelf += upgrade.linen
	# Ces règles sont la copie de cette partie, pas le fichier partagé.
	sim.rules.plates_per_batch += upgrade.plates
	sim.rules.wash_minutes *= upgrade.machine_time
	sim.rules.dry_minutes *= upgrade.machine_time
	return ""


func build_refusal(sim: HotelSim, lot: int, type: RoomTypeData) -> String:
	if not is_open(sim):
		return "La boutique est fermée."
	if lot < Room.PER_FLOOR or lot >= Room.LOTS or sim.room_at(lot) != null:
		return "Emplacement occupé."
	if not sim.rating.unlocked(type.stars):
		return "Il faut %d étoiles." % type.stars
	if sim.money < type.build_price:
		return "Trop cher."
	return ""


## Construit une chambre, prête pour le lendemain, avec sa parure sur le lit.
func build(sim: HotelSim, lot: int, type: RoomTypeData) -> String:
	var reason := build_refusal(sim, lot, type)
	if reason != "":
		return reason
	sim.money -= type.build_price
	spent += type.build_price
	sim.cue.emit(&"buy")
	sim.rules.daily_costs += sim.rules.room_upkeep
	var room := Room.new(lot, type)
	sim.rooms.append(room)
	sim.map.add_room(room)
	return ""
