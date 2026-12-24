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


## Le jour de l'ouverture : toujours les mêmes.
func first_offers() -> void:
	offers = pool.slice(0, OFFERS)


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


## Personnes qu'on peut encore embaucher. Un petit hôtel n'attire qu'une petite équipe.
func places(sim: HotelSim) -> int:
	var most := sim.rules.team_max if sim.rating.unlocked(sim.rules.hire_stars) else sim.rules.small_team
	return most - sim.staff.size() - sim.works.hires().size()


func hire_refusal(sim: HotelSim, data: StaffData) -> String:
	if places(sim) <= 0:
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
	var who := Staff.from_data(data, _free_rest(sim, data))
	if sim.at_post(who.post).size() >= sim.rules.post_places[who.post]:
		who.post = Staff.Post.NONE
	sim.staff.append(who)
	sim.records["crew"] = maxi(sim.record("crew"), sim.staff.size())
	sim.rules.daily_costs += data.wage
	_walk_in(sim, who)


## Coin de repos libre. La cuisine attend près du fourneau.
func _free_rest(sim: HotelSim, data: StaffData) -> Vector2i:
	var spots: Array[Vector2i] = [HotelMap.REST_SPOT, HotelMap.EXTRA_REST, HotelMap.COOK_REST]
	if data.post == Staff.Post.KITCHEN:
		spots.reverse()
	for spot in spots:
		if not sim.staff.any(func(s: Staff) -> bool: return s.home == spot):
			return spot
	return HotelMap.EXTRA_REST


## Seules les personnes embauchées peuvent partir. Leur journée reste due.
func dismiss(sim: HotelSim, who: Staff) -> String:
	if who.wage == 0 or not sim.staff.has(who):
		return "%s fait partie de la maison." % who.name
	if who.absent:
		return "%s est en formation." % who.name
	sim.drop_everything(who)
	sim.staff.erase(who)
	sim.rules.daily_costs -= who.wage
	sim.today["last_wages"] = sim.today.get("last_wages", 0) + who.wage
	return ""
