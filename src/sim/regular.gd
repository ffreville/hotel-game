class_name Regular
extends RefCounted
## Un habitué : un client qu'on connaît, et ce qu'il aime retrouver.

enum Wish {
	ROOM,  ## La même chambre.
	QUIET,  ## Aucun voisin bruyant.
	MEALS,  ## Ses repas servis vite.
}

var name: String
var type: GuestTypeData
var wish: Wish = Wish.ROOM
## Sa chambre préférée (Wish.ROOM).
var room_number: int = 0
## Retours à l'hôtel, sans compter le premier séjour.
var visits: int = 0
## Jour du prochain retour, repoussé tant que l'hôtel ne peut pas le loger.
var next_day: int = 0


## Complète « Aime... » : court, pour les listes.
func wish_text() -> String:
	match wish:
		Wish.ROOM: return "la %d" % room_number
		Wish.QUIET: return "le calme"
	return "manger vite"


## Encore plus court, pour la liste des arrivées.
func wish_tag() -> String:
	return ["la %d" % room_number, "calme", "repas"][wish]


## Ce qu'il faut faire, en toutes lettres.
func wish_help() -> String:
	match wish:
		Wish.ROOM: return "Veut sa chambre : la %d." % room_number
		Wish.QUIET: return "Veut du calme : aucun voisin bruyant."
	return "Veut ses repas servis vite."
