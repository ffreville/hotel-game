class_name Staff
extends Walker
## Un employé et sa file d'ordres. Sans ordre, il reste où il est : chaque
## action vient d'un clic du joueur.

enum Task {
	CLEAN,  ## Faire ou rafraîchir une chambre (il faut porter une parure propre).
	TAKE,  ## Prendre des parures propres sur l'étagère.
	DROP,  ## Déposer le linge sale au bac.
	WASHER,  ## Lancer une lessive, ou passer le linge lavé au sèche-linge.
	DRYER,  ## Ranger les draps secs.
	DESK,  ## Se placer à l'accueil.
	SERVE,  ## Remettre une clé ou encaisser un départ.
	COOK,  ## Préparer une fournée d'assiettes.
	PLATES,  ## Prendre des assiettes prêtes sur le passe.
	FEED,  ## Servir une assiette, à table ou en chambre.
	CLEAR,  ## Débarrasser une table.
	TOOLS,  ## Prendre ou reposer la caisse à outils.
	REPAIR,  ## Régler une panne ou un imprévu.
	BREAK,  ## Souffler à la machine à café.
	TRASH,  ## Jeter les assiettes portées.
	PILLOW,  ## Porter un oreiller en chambre.
	WAKE,  ## Réveiller un client.
	TAXI,  ## Appeler un taxi, à l'accueil.
	CAT,  ## Nourrir le chat.
}
enum Skill { DESK, CLEAN, KITCHEN, REPAIR }

## Poste occupé. Sans poste, on peut tout faire, mais sans le bonus de vitesse.
## Même ordre que Skill, après NONE.
enum Post { NONE, DESK, CLEAN, KITCHEN, REPAIR }

const POST_NAMES: Array[String] = ["Sans poste", "Accueil", "Ménage", "Cuisine", "Entretien"]
## Poste demandé par chaque ordre. Les autres sont ouverts à tout le monde.
const TASK_POSTS: Dictionary = {
	Task.DESK: Post.DESK, Task.SERVE: Post.DESK, Task.TAXI: Post.DESK, Task.PILLOW: Post.CLEAN,
	Task.TAKE: Post.CLEAN, Task.CLEAN: Post.CLEAN, Task.WASHER: Post.CLEAN, Task.DRYER: Post.CLEAN,
	Task.COOK: Post.KITCHEN, Task.PLATES: Post.KITCHEN, Task.FEED: Post.KITCHEN, Task.CLEAR: Post.KITCHEN,
	Task.TOOLS: Post.REPAIR, Task.REPAIR: Post.REPAIR,
}
const SKILL_NAMES: Array[String] = ["Accueil", "Ménage", "Cuisine", "Réparer"]
## Compétence utilisée par chaque travail sur place.
const TASK_SKILLS: Dictionary = {
	Task.CLEAN: Skill.CLEAN, Task.WASHER: Skill.CLEAN, Task.DRYER: Skill.CLEAN,
	Task.SERVE: Skill.DESK, Task.TAXI: Skill.DESK, Task.COOK: Skill.KITCHEN, Task.CLEAR: Skill.KITCHEN,
	Task.REPAIR: Skill.REPAIR,
}
const ENERGY_MAX: float = 100.0

const QUEUE_MAX: int = 6

var id: StringName
var name: String
var home: Vector2i
## File : {"task": Task, "target": Room, Guest, DiningTable, Incident, Request, HotelCat ou null}. La première entrée est en cours.
var queue: Array[Dictionary] = []
var clean_linen: int = 0
var dirty_linen: int = 0
var plates: int = 0
var has_tools: bool = false
## Travail sur place en cours.
var work_left: float = 0.0
var work_total: float = 0.0
var status: String = ""
## Forme, de 0 à 100. Seuls une pause et le repos de la nuit en rendent.
var energy: float = ENERGY_MAX
var character: TraitData = TraitData.new()
## Niveau de formation, par Skill.
var skills: Array[int] = [0, 0, 0, 0]
## Salaire par jour d'une personne embauchée en cours de partie, sinon 0.
var wage: int = 0
## Parti en formation : ni visible, ni disponible.
var absent: bool = false
var post: Post = Post.NONE


func _init(p_id: StringName, p_name: String, p_home: Vector2i) -> void:
	id = p_id
	name = p_name
	home = p_home
	teleport(p_home)


static func from_data(data: StaffData, p_home: Vector2i) -> Staff:
	var s := Staff.new(data.id, data.name, p_home)
	if data.character != null:
		s.character = data.character
	s.skills = data.skills.duplicate()
	s.wage = data.wage
	s.post = data.post
	return s


## 1 en forme, puis ralentit jusqu'à `exhausted_speed` à bout de forces.
func speed(rules: HotelRules) -> float:
	return lerpf(rules.exhausted_speed, 1.0, clampf(energy / rules.tired_below, 0.0, 1.0))


func tired(rules: HotelRules) -> bool:
	return energy < rules.tired_below


func on_break() -> bool:
	return work_left > 0.0 and queue[0]["task"] == Task.BREAK


## Durée réelle d'un travail pour cet employé, dans sa forme actuelle.
func duration(minutes: float, task: Task, rules: HotelRules) -> float:
	if not TASK_SKILLS.has(task):
		return minutes
	var skill: Skill = TASK_SKILLS[task]
	var bonus := rules.post_time if post == skill + 1 else 1.0
	return minutes * bonus * character.work_time(skill) * pow(rules.training_time, skills[skill]) / speed(rules)


## Vrai si son poste lui permet cet ordre.
func allowed(task: Task, target: RefCounted = null) -> bool:
	if post == Post.NONE or not TASK_POSTS.has(task):
		return true
	# Chacun peut reposer les outils qu'il porte, et régler ce qui n'en demande pas.
	if task == Task.TOOLS and has_tools:
		return true
	if task == Task.REPAIR and target != null and not (target as Incident).data.needs_tools:
		return true
	return TASK_POSTS[task] == post


func at(cell: Vector2i) -> bool:
	return path.is_empty() and pos.is_equal_approx(Vector2(cell))


func at_desk() -> bool:
	return HotelMap.DESK_STAFF.any(at)


func has_order(task: Task, target: RefCounted = null) -> bool:
	for order in queue:
		if order["task"] == task and order["target"] == target:
			return true
	return false
