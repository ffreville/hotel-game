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
}

const QUEUE_MAX: int = 6

var id: StringName
var name: String
var home: Vector2i
## File : {"task": Task, "target": Room, Guest, DiningTable, Incident ou null}. La première entrée est en cours.
var queue: Array[Dictionary] = []
var clean_linen: int = 0
var dirty_linen: int = 0
var plates: int = 0
var has_tools: bool = false
## Travail sur place en cours.
var work_left: float = 0.0
var work_total: float = 0.0
var status: String = ""


func _init(p_id: StringName, p_name: String, p_home: Vector2i) -> void:
	id = p_id
	name = p_name
	home = p_home
	teleport(p_home)


func at(cell: Vector2i) -> bool:
	return path.is_empty() and pos.is_equal_approx(Vector2(cell))


func at_desk() -> bool:
	return HotelMap.DESK_STAFF.any(at)


func has_order(task: Task, target: RefCounted = null) -> bool:
	for order in queue:
		if order["task"] == task and order["target"] == target:
			return true
	return false
