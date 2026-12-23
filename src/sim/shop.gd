class_name Shop
extends RefCounted
## Boutique du soir : ce qui est à vendre, ce qui est acheté.

var types: Array[UpgradeData]
## Améliorations de l'hôtel déjà achetées : id -> nombre.
var owned: Dictionary = {}
var spent: int = 0


func _init(p_types: Array[UpgradeData]) -> void:
	types = p_types


func count(upgrade: UpgradeData, room: Room = null) -> int:
	return room.upgrades.count(upgrade) if upgrade.per_room else owned.get(upgrade.id, 0)


func has(id: StringName) -> bool:
	return owned.get(id, 0) > 0


## Ouverte après le bilan, sauf le dernier soir : plus rien n'aurait le temps de servir.
func is_open(sim: HotelSim) -> bool:
	return sim.day_over and not sim.finished and sim.day < sim.rules.days


## Pourquoi l'achat est impossible, ou "".
func refusal(sim: HotelSim, upgrade: UpgradeData, room: Room = null) -> String:
	if not is_open(sim):
		return "La boutique est fermée."
	if upgrade.per_room and room == null:
		return "Choisis d'abord une chambre."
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
	if upgrade.per_room:
		room.upgrades.append(upgrade)
		return ""
	owned[upgrade.id] = count(upgrade) + 1
	sim.shelf += upgrade.linen
	# Ces règles sont la copie de cette partie, pas le fichier partagé.
	sim.rules.plates_per_batch += upgrade.plates
	sim.rules.wash_minutes *= upgrade.machine_time
	sim.rules.dry_minutes *= upgrade.machine_time
	return ""
