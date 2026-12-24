class_name Works
extends RefCounted
## Tout ce qui est commandé et pas encore fini. Avance jour et nuit.

var jobs: Array[Job] = []


func start(job: Job, hours: float) -> void:
	job.total = hours * 60.0
	job.left = job.total
	jobs.append(job)
	if job.room != null:
		job.room.closed = true


func sites() -> int:
	return jobs.filter(func(j: Job) -> bool: return j.is_site()).size()


func on_room(room: Room) -> Job:
	return _find(func(j: Job) -> bool: return j.room == room)


func on_lot(lot: int) -> Job:
	return _find(func(j: Job) -> bool: return j.kind == Job.Kind.BUILD and j.lot == lot)


## Chantier qui arrête cet appareil, ou null.
func closing(target: IncidentData.Target) -> Job:
	return _find(func(j: Job) -> bool: return j.kind == Job.Kind.UPGRADE and j.upgrade.closes.has(target))


func training(who: Staff) -> Job:
	return _find(func(j: Job) -> bool: return j.who == who)


func pending(upgrade: UpgradeData, room: Room = null) -> int:
	return jobs.filter(func(j: Job) -> bool: return j.upgrade == upgrade and j.room == room).size()


func hires() -> Array[Job]:
	return jobs.filter(func(j: Job) -> bool: return j.kind == Job.Kind.HIRE)


## Le prochain à finir, ou null.
func next() -> Job:
	var best: Job = null
	for job in jobs:
		if best == null or job.left < best.left:
			best = job
	return best


func _find(test: Callable) -> Job:
	for job in jobs:
		if test.call(job):
			return job
	return null


func step(sim: HotelSim, dt: float) -> void:
	for job: Job in jobs.duplicate():
		job.left = maxf(0.0, job.left - dt)
		if job.left == 0.0:
			jobs.erase(job)
			_finish(sim, job)


func _finish(sim: HotelSim, job: Job) -> void:
	match job.kind:
		Job.Kind.UPGRADE:
			if job.room != null:
				job.room.closed = false
			sim.shop.install(sim, job.upgrade, job.room)
			# Le chat s'annonce lui-même.
			if job.upgrade.id != &"cat":
				sim.message.emit("%s : %s !" % [job.label(), "livraison faite" if job.upgrade.linen > 0 or job.upgrade.delivery else "terminé"], true)
		Job.Kind.BUILD:
			sim.shop.open_room(sim, job.lot, job.type)
			sim.message.emit("La chambre %d est ouverte !" % Room.number_for(job.lot), true)
		Job.Kind.TRAINING:
			sim.team.come_back(sim, job.who, job.skill)
			sim.message.emit("%s revient de formation." % job.who.name, true)
		Job.Kind.HIRE:
			sim.team.welcome(sim, job.person)
			sim.message.emit("%s arrive dans l'équipe !" % job.person.name, true)
	Restoration.check(sim)
	sim.cue.emit(&"fixed")
