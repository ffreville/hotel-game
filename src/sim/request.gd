class_name Request
extends RefCounted
## Une demande en cours, d'un client qui a une chambre.

enum Kind { PILLOW, WAKE, TAXI }

const ICONS: Array[String] = ["icon_pillow", "icon_alarm", "icon_taxi"]
const TASKS: Array[Staff.Task] = [Staff.Task.PILLOW, Staff.Task.WAKE, Staff.Task.TAXI]
## Ce que le client écrit dans son avis si personne ne s'en occupe.
const MISSED: Array[String] = ["oreiller jamais venu", "réveil oublié", "taxi oublié"]

var kind: Kind = Kind.PILLOW
var guest: Guest = null
## Numéro de sa chambre : au départ, il l'a déjà rendue.
var room_number: int = 0
## Pas avant, et au plus tard (minute de la journée ; 30 h = 6 h du matin).
var from: float = 0.0
var until: float = 0.0
## L'heure du réveil a sonné.
var rung: bool = false
## L'oreiller est pris sur l'étagère.
var fetched: bool = false


func open(minute: float) -> bool:
	return minute >= from


func icon() -> String:
	return ICONS[kind]


func task() -> Staff.Task:
	return TASKS[kind]


## Pour le menu.
func action() -> String:
	return ["Apporter un oreiller à la %d", "Réveiller la %d", "Appeler un taxi pour la %d"][kind] % room_number


## Pour le panneau du bas.
func text(minute: float) -> String:
	if kind == Kind.WAKE and not open(minute):
		return "Réveil demandé à 6h : à faire entre %s et %s." % [HotelSim.clock(from), HotelSim.clock(until)]
	return "%s, avant %s." % [["Veut un oreiller de plus", "C'est l'heure de le réveiller", "Veut un taxi"][kind], HotelSim.clock(until)]
