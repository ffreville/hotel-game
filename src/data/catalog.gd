class_name Catalog
## Les données du prototype, dans l'ordre des chambres 101 à 106.

const RULES: HotelRules = preload("res://data/rules.tres")
const SINGLE: RoomTypeData = preload("res://data/rooms/single.tres")
const DOUBLE: RoomTypeData = preload("res://data/rooms/double.tres")
const FAMILY: RoomTypeData = preload("res://data/rooms/family.tres")
const SUITE: RoomTypeData = preload("res://data/rooms/suite.tres")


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
static func build_sim(seed_value: int) -> HotelSim:
	return HotelSim.new(RULES, room_types(), guest_types(), seed_value, incident_types(), upgrade_types(), crew(), candidates(), star_levels())


static func new_sim(seed_value: int) -> HotelSim:
	var sim := build_sim(seed_value)
	sim.open()
	return sim
