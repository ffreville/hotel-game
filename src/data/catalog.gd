class_name Catalog
## Les données du jeu.

const RULES: HotelRules = preload("res://data/rules.tres")
const CLASSIC: HotelData = preload("res://data/hotels/classic.tres")
const INN: HotelData = preload("res://data/hotels/inn.tres")
const CITY: HotelData = preload("res://data/hotels/city.tres")
const RESORT: HotelData = preload("res://data/hotels/resort.tres")
const SINGLE: RoomTypeData = preload("res://data/rooms/single.tres")
const DOUBLE: RoomTypeData = preload("res://data/rooms/double.tres")
const FAMILY: RoomTypeData = preload("res://data/rooms/family.tres")
const SUITE: RoomTypeData = preload("res://data/rooms/suite.tres")


## Hôtels à thème, dans l'ordre où ils se débloquent.
static func hotels() -> Array[HotelData]:
	return [CLASSIC, INN, CITY, RESORT]


## Une sauvegarde d'avant les hôtels à thème est celle du classique.
static func hotel(id: StringName) -> HotelData:
	for data in hotels():
		if data.id == id:
			return data
	return CLASSIC


## Chambres 101 à 106 de l'hôtel classique.
static func room_types() -> Array[RoomTypeData]:
	return [SINGLE, DOUBLE, FAMILY, SINGLE, DOUBLE, SUITE]


static func guest_types() -> Array[GuestTypeData]:
	return [
		preload("res://data/guests/salesman.tres"),
		preload("res://data/guests/retirees.tres"),
		preload("res://data/guests/family.tres"),
		preload("res://data/guests/trucker.tres"),
		preload("res://data/guests/newlyweds.tres"),
		preload("res://data/guests/executive.tres"),
		preload("res://data/guests/celebrity.tres"),
		preload("res://data/guests/ambassadors.tres"),
	]


static func incident_types() -> Array[IncidentData]:
	return [
		preload("res://data/incidents/leak.tres"),
		preload("res://data/incidents/bulb.tres"),
		preload("res://data/incidents/washer.tres"),
		preload("res://data/incidents/dryer.tres"),
		preload("res://data/incidents/stove.tres"),
		preload("res://data/incidents/blackout.tres"),
		preload("res://data/incidents/mouse.tres"),
		preload("res://data/incidents/noise.tres"),
	]


static func upgrade_types() -> Array[UpgradeData]:
	return [
		preload("res://data/upgrades/linen.tres"),
		preload("res://data/upgrades/stove.tres"),
		preload("res://data/upgrades/machines.tres"),
		preload("res://data/upgrades/cat.tres"),
		preload("res://data/upgrades/bar.tres"),
		preload("res://data/upgrades/games.tres"),
		preload("res://data/upgrades/tip_jar.tres"),
		preload("res://data/upgrades/rug.tres"),
		preload("res://data/upgrades/radio.tres"),
		preload("res://data/upgrades/aquarium.tres"),
		preload("res://data/upgrades/painting.tres"),
		preload("res://data/upgrades/bed.tres"),
		preload("res://data/upgrades/bath.tres"),
		preload("res://data/upgrades/walls.tres"),
		preload("res://data/upgrades/palace.tres"),
	]


## Au départ, on est seul.
static func crew() -> Array[StaffData]:
	return [preload("res://data/staff/receptionist.tres")]


## Ceux qui cherchent du travail. Les trois premiers postulent dès l'ouverture.
static func candidates() -> Array[StaffData]:
	return [
		preload("res://data/staff/housekeeper.tres"),
		preload("res://data/staff/cook.tres"),
		preload("res://data/staff/sacha.tres"),
		preload("res://data/staff/ines.tres"),
		preload("res://data/staff/malo.tres"),
		preload("res://data/staff/jade.tres"),
		preload("res://data/staff/elio.tres"),
		preload("res://data/staff/rose.tres"),
	]


static func star_levels() -> Array[StarData]:
	return [
		preload("res://data/stars/star_2.tres"),
		preload("res://data/stars/star_3.tres"),
		preload("res://data/stars/star_4.tres"),
		preload("res://data/stars/star_5.tres"),
	]


## Hôtel complet mais vide de clients, avant le premier matin.
static func build_sim(seed_value: int, data: HotelData = CLASSIC) -> HotelSim:
	var rooms := data.rooms.slice(0, data.open_rooms) if data.ruined() else room_types() if data.first_rooms.is_empty() else data.first_rooms
	var sim := HotelSim.new(data.rules, rooms, guest_types(), seed_value, incident_types(), upgrade_types() + data.gifts + data.restorations, crew(), candidates(), star_levels())
	sim.hotel = data
	sim.debt = data.debt
	for upgrade in data.gifts:
		sim.shop.install(sim, upgrade)
	return sim


static func new_sim(seed_value: int, data: HotelData = CLASSIC) -> HotelSim:
	var sim := build_sim(seed_value, data)
	sim.open()
	return sim
