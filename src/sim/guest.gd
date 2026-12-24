class_name Guest
extends Walker
## Un groupe de clients, de son arrivée à son avis.

enum State {
	EXPECTED,  ## Attendu aujourd'hui, pas encore arrivé.
	LOBBY,  ## Attend dans le hall (arrivée ou départ).
	AT_DESK,  ## Au comptoir, en cours d'enregistrement ou de règlement.
	TO_ROOM,
	IN_ROOM,
	GOING_OUT,
	OUT,
	TO_TABLE,
	AT_TABLE,
	LEAVING,
	GONE,
	TO_FUN,
	AT_FUN,  ## Au bar ou à la salle de jeux (voir Leisure).
}

enum Meal { NONE, PLANNED, WAITING, EATING }

var type: GuestTypeData
var state: State = State.EXPECTED
var nights: int = 1
var nights_left: int = 1
var arrival_minute: float = 0.0
var room: Room = null
var checking_out: bool = false
## Numéro de la chambre rendue, au départ.
var last_room: int = 0
## Nuits passées, à régler au départ.
var bill: int = 0
var satisfaction: float = 0.0
var waited: float = 0.0
## Attente acceptée dans le hall, et supplément par nuit : fixés à l'arrivée.
var patience: float = 90.0
var extra_fee: int = 0
var spot: int = -1
## Vient à l'improviste : personne ne l'attend, il n'est pas annoncé.
var surprise: bool = false
## Saletés : en trajet, cases restantes quand il en laissera une (-1 : aucune),
## laquelle, et combien l'ont déjà dégoûté.
var strolling: bool = false
var mess_after: int = -1
var mess_kind: int = 0
var messes_seen: int = 0
## Heures de la journée en cours (séjour) : -1 si sans objet.
var out_minute: float = -1.0
var back_minute: float = -1.0
var checkout_minute: float = -1.0
## Prochain repas de la journée, ou celui en cours.
var meal: Meal = Meal.NONE
var meal_is_dinner: bool = false
var meal_in_room: bool = false
var meal_minute: float = 0.0
var meal_waited: float = 0.0
var meal_left: float = 0.0
var table: DiningTable = null
var pool_minute: float = -1.0
## Heures de sortie au bar et aux jeux, -1 sans envie. Puis la pièce et la place
## où il est, l'attente d'un verre, et ce qu'il reste à boire ou à jouer.
var bar_minute: float = -1.0
var games_minute: float = -1.0
var fun_place: StringName = &""
var fun_spot: int = -1
var fun_waited: float = 0.0
var fun_left: float = 0.0
## Bruyant, mais on est venu lui demander de se calmer cette nuit.
var calmed: bool = false
## Critique de guide : le joueur ne sait pas que c'est lui.
var critic: bool = false
## L'habitué que c'est, ou null, et s'il n'a pas eu ce qu'il aime cette fois.
var regular: Regular = null
var wish_broken: bool = false
## Allergique au chat, temps passé près de lui, et s'il a déjà éternué.
var allergic: bool = false
var near_cat: float = 0.0
var sneezed: bool = false
var stars: int = 0
## Raisons qui ont marqué le séjour, pour l'avis.
var notes: Array[String] = []


func _init(p_type: GuestTypeData) -> void:
	type = p_type
	# Vide pendant la lecture d'une sauvegarde.
	if type != null:
		patience = type.patience


func title() -> String:
	return type.title if regular == null else regular.name


## Se plaindra d'un voisin bruyant.
func needs_quiet() -> bool:
	return type.light_sleeper or (regular != null and regular.wish == Regular.Wish.QUIET)


## Vrai si cet habitué tient à cette chambre-là.
func wants(some_room: Room) -> bool:
	return regular != null and regular.wish == Regular.Wish.ROOM and regular.room_number == some_room.number


func stay_price(for_room: Room) -> int:
	return mini(for_room.type.price, type.budget) + for_room.night_fee() + extra_fee


func patience_left() -> float:
	return clampf(1.0 - waited / patience, 0.0, 1.0)


func note(text: String) -> void:
	if not notes.has(text):
		notes.append(text)
