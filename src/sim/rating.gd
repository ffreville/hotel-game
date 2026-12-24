class_name Rating
extends RefCounted
## Les étoiles de l'hôtel : objectifs, avancement et ce qu'elles ouvrent.
## Une étoile gagnée n'est jamais perdue.

const MAX: int = 5

var levels: Array[StarData]
var stars: int = 1
## Avancement depuis la dernière étoile.
var happy: int = 0
var meals: int = 0
var fixed: int = 0
var calm_days: int = 0


## Note sur 5 à afficher, arrondie vers le bas : 3,48 n'est pas 3,5.
static func note_text(value: float) -> String:
	return "%.1f" % (floorf(value * 10.0 + 0.001) / 10.0)


func _init(p_levels: Array[StarData]) -> void:
	levels = p_levels


## Sans objectifs (tests), tout est ouvert.
func unlocked(needed: int) -> bool:
	return levels.is_empty() or stars >= needed


## Étoile suivante, ou null.
func next() -> StarData:
	for level in levels:
		if level.stars == stars + 1:
			return level
	return null


## Objectifs de l'étoile suivante : {"text", "value", "target", "done"}.
func goals(sim: HotelSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var level := next()
	if level == null:
		return out
	var luxury := sim.rooms.filter(func(r: Room) -> bool: return r.standing() >= Room.MAX_STANDING).size()
	_goal(out, "Clients ravis (avis à 4 ou 5)", happy, level.happy)
	# La journée en cours s'ajoute aux totaux au bilan.
	var running := not sim.day_over
	_goal(out, "Repas servis", meals + (sim.today["meals"] if running else 0), level.meals)
	_goal(out, "Problèmes réglés", fixed + (sim.today["fixed"] if running else 0), level.fixed)
	_goal(out, "Jours sans client perdu ni refusé", calm_days, level.calm_days)
	_goal(out, "Réputation", sim.reputation, level.reputation)
	_goal(out, "Chambres", sim.rooms.size(), level.rooms)
	_goal(out, "Chambres de standing 3", luxury, level.luxury)
	return out


func _goal(out: Array[Dictionary], text: String, value: float, target: float) -> void:
	if target > 0.0:
		out.append({"text": text, "value": value, "target": target, "done": value >= target})


## Chaque soir, avant le bilan. Vrai si l'hôtel gagne une étoile.
func close_day(sim: HotelSim) -> bool:
	meals += sim.today["meals"]
	fixed += sim.today["fixed"]
	if sim.today["lost"] == 0 and sim.today["refused"] == 0:
		calm_days += 1
	var wanted := goals(sim)
	if wanted.is_empty() or not wanted.all(func(g: Dictionary) -> bool: return g["done"]):
		return false
	stars += 1
	happy = 0
	meals = 0
	fixed = 0
	calm_days = 0
	return true


## Ce que cette étoile ouvre, en toutes lettres.
func opens(sim: HotelSim, level: int) -> Array[String]:
	var out: Array[String] = []
	for type in sim.guest_types:
		if type.stars == level:
			out.append("Clients : %s." % type.title)
	for type in sim.shop.buildable:
		if type.stars == level and not sim.hotel.ruined():
			out.append("À construire : %s." % type.title)
	for upgrade in sim.shop.types:
		if upgrade.stars == level:
			out.append("Boutique : %s." % upgrade.title)
	if sim.rules.hire_stars == level:
		out.append("Une quatrième personne dans l'équipe.")
	out.append("+%d € par nuit, mais clients plus exigeants et charges plus hautes." % sim.rules.star_fee)
	return out
