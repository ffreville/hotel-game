class_name Team
extends RefCounted
## Ce qui se décide le soir pour le personnel : formation, embauche, départ.

const OFFERS: int = 3

var pool: Array[StaffData] = []
## Personnes à embaucher ce soir.
var offers: Array[StaffData] = []
var spent: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(p_pool: Array[StaffData], seed_value: int) -> void:
	pool = p_pool.duplicate()
	# Tirages à part : embaucher ne change pas les clients qui viendront.
	_rng.seed = seed_value + 7919


## Nouvelles candidatures, chaque soir.
func new_offers(sim: HotelSim) -> void:
	var free := pool.filter(func(d: StaffData) -> bool: return not _hired(sim, d))
	offers.clear()
	while offers.size() < OFFERS and not free.is_empty():
		offers.append(free.pop_at(_rng.randi_range(0, free.size() - 1)))


func _hired(sim: HotelSim, data: StaffData) -> bool:
	return sim.staff.any(func(s: Staff) -> bool: return s.id == data.id)


## Pourquoi la formation est impossible, ou "".
func train_refusal(sim: HotelSim, who: Staff, skill: Staff.Skill) -> String:
	if not sim.shop.is_open(sim):
		return "Les formations ont lieu le soir."
	if who.skills[skill] >= sim.rules.training_max:
		return "Déjà au maximum."
	if who.trained_tonight:
		return "Une seule formation par soir."
	if sim.money < sim.rules.training_price:
		return "Trop cher."
	return ""


func train(sim: HotelSim, who: Staff, skill: Staff.Skill) -> String:
	var reason := train_refusal(sim, who, skill)
	if reason != "":
		return reason
	sim.money -= sim.rules.training_price
	spent += sim.rules.training_price
	who.skills[skill] += 1
	who.trained_tonight = true
	who.energy = maxf(0.0, who.energy - sim.rules.training_energy)
	sim.cue.emit(&"buy")
	return ""


func hire_refusal(sim: HotelSim, data: StaffData) -> String:
	if not sim.shop.is_open(sim):
		return "On embauche le soir."
	if not sim.rating.unlocked(sim.rules.hire_stars):
		return "Il faut %d étoiles." % sim.rules.hire_stars
	if sim.staff.size() >= sim.rules.team_max:
		return "L'équipe est au complet."
	if not offers.has(data):
		return "Cette personne n'est plus disponible."
	if sim.money < data.wage:
		return "Trop cher."
	return ""


## Commence demain. Le salaire s'ajoute aux charges de chaque soir.
func hire(sim: HotelSim, data: StaffData) -> String:
	var reason := hire_refusal(sim, data)
	if reason != "":
		return reason
	offers.erase(data)
	sim.staff.append(Staff.from_data(data, HotelMap.EXTRA_REST))
	sim.rules.daily_costs += data.wage
	sim.cue.emit(&"buy")
	return ""


## Seules les personnes embauchées en cours de partie peuvent partir.
func dismiss(sim: HotelSim, who: Staff) -> String:
	if not sim.shop.is_open(sim):
		return "Ça se décide le soir."
	if who.wage == 0 or not sim.staff.has(who):
		return "%s fait partie de la maison." % who.name
	sim.staff.erase(who)
	sim.rules.daily_costs -= who.wage
	return ""
