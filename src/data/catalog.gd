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
	]


static func upgrade_types() -> Array[UpgradeData]:
	return [
		preload("res://data/upgrades/linen.tres"),
		preload("res://data/upgrades/stove.tres"),
		preload("res://data/upgrades/machines.tres"),
		preload("res://data/upgrades/bed.tres"),
		preload("res://data/upgrades/bath.tres"),
		preload("res://data/upgrades/walls.tres"),
	]


static func new_sim(seed_value: int) -> HotelSim:
	var sim := HotelSim.new(RULES, room_types(), guest_types(), seed_value, incident_types(), upgrade_types())
	sim.open()
	return sim
