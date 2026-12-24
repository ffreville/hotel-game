class_name Team
extends RefCounted
## Personnel : formations, embauches et départs.

const OFFERS: int = 3

var pool: Array[StaffData] = []
## Personnes à embaucher aujourd'hui.
var offers: Array[StaffData] = []
var spent: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(p_pool: Array[StaffData], seed_value: int) -> void:
	pool = p_pool.duplicate()
	# Tirages à part : embaucher ne change pas les clients qui viendront.
	_rng.seed = seed_value + 7919


## Nouvelles candidatures, chaque matin.
func new_offers(sim: HotelSim) -> void:
	var free := pool.filter(func(d: StaffData) -> bool: return not _hired(sim, d))
	offers.clear()
	while offers.size() < OFFERS and not free.is_empty():
		offers.append(free.pop_at(_rng.randi_range(0, free.size() - 1)))


func _hired(sim: HotelSim, data: StaffData) -> bool:
	return sim.staff.any(func(s: Staff) -> bool: return s.id == data.id) or sim.works.hires().any(func(j: Job) -> bool: return j.person == data)


## Pourquoi la formation est impossible, ou "".
func train_refusal(sim: HotelSim, who: Staff, skill: Staff.Skill) -> String:
	if who.absent:
		return "Déjà en formation."
	if who.skills[skill] >= sim.rules.training_max:
		return "Déjà au maximum."
	if sim.money < sim.rules.training_price:
		return "Trop cher."
	return ""


## La personne pose tout, part quelques heures et revient plus rapide.
func train(sim: HotelSim, who: Staff, skill: Staff.Skill) -> String:
	var reason := train_refusal(sim, who, skill)
	if reason != "":
		return reason
	sim.invest(sim.rules.training_price)
	spent += sim.rules.training_price
	sim.drop_everything(who)
	who.absent = true
	var job := Job.new()
	job.kind = Job.Kind.TRAINING
	job.who = who
	job.skill = skill
	sim.works.start(job, sim.rules.training_hours)
	return ""


func come_back(sim: HotelSim, who: Staff, skill: int) -> void:
	who.absent = false
	who.skills[skill] += 1
	who.energy = maxf(0.0, who.energy - sim.rules.training_energy)
	_walk_in(sim, who)


func _walk_in(sim: HotelSim, who: Staff) -> void:
	who.teleport(HotelMap.ENTRANCE)
	who.path = sim.map.path(who.pos, who.home)


func hire_refusal(sim: HotelSim, data: StaffData) -> String:
	if not sim.rating.unlocked(sim.rules.hire_stars):
		return "Il faut %d étoiles." % sim.rules.hire_stars
	if sim.staff.size() + sim.works.hires().size() >= sim.rules.team_max:
		return "L'équipe est au complet."
	if not offers.has(data):
		return "Cette personne n'est plus disponible."
	if sim.money < data.wage:
		return "Trop cher."
	return ""


## Délai avant l'arrivée : quelqu'un de déjà formé a un préavis plus long.
func notice_hours(sim: HotelSim, data: StaffData) -> float:
	return sim.rules.hire_hours_skilled if data.skills.max() > 0 else sim.rules.hire_hours


## Signe le contrat. Le salaire ne compte qu'à partir de l'arrivée.
func hire(sim: HotelSim, data: StaffData) -> String:
	var reason := hire_refusal(sim, data)
	if reason != "":
		return reason
	offers.erase(data)
	sim.add_record("hired")
	var job := Job.new()
	job.kind = Job.Kind.HIRE
	job.person = data
	sim.works.start(job, notice_hours(sim, data))
	sim.cue.emit(&"buy")
	return ""


func welcome(sim: HotelSim, data: StaffData) -> void:
	var who := Staff.from_data(data, HotelMap.EXTRA_REST)
	sim.staff.append(who)
	sim.rules.daily_costs += data.wage
	_walk_in(sim, who)


## Seules les personnes embauchées en cours de partie peuvent partir.
func dismiss(sim: HotelSim, who: Staff) -> String:
	if who.wage == 0 or not sim.staff.has(who):
		return "%s fait partie de la maison." % who.name
	if who.absent:
		return "%s est en formation." % who.name
	sim.drop_everything(who)
	sim.staff.erase(who)
	sim.rules.daily_costs -= who.wage
	return ""
