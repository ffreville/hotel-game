class_name Mess
extends RefCounted
## Une saleté par terre, laissée par un client.

enum Kind { MUD, VOMIT, PEE, FOOD, TRASH, WATER }

const TITLES: Array[String] = ["Traces de boue", "Vomi par terre", "Flaque de pipi", "Nourriture au sol", "Déchets par terre", "Flaque d'eau"]
const SPRITES: Array[String] = ["mess_mud", "mess_vomit", "mess_pee", "mess_food", "mess_trash", "mess_water"]
## Minutes pour nettoyer, avant spécialité, formation et matériel.
const MINUTES: Array[float] = [7.0, 10.0, 8.0, 6.0, 5.0, 4.0]

var kind: Kind
var cell: Vector2i
## Clients que cette saleté a déjà dégoûtés, et celui qui l'a faite.
var seen: Array[Guest] = []


func _init(p_kind: Kind = Kind.MUD, p_cell: Vector2i = Vector2i.ZERO) -> void:
	kind = p_kind
	cell = p_cell


func title() -> String:
	return TITLES[kind]
