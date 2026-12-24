class_name HotelData
extends Resource
## Un hôtel à thème : son point de départ, son but et ce qui le débloque.

@export var id: StringName
@export var title: String = ""
## Dans la liste des parties.
@export var short: String = ""
## Présentation courte, sur la carte de l'écran de sélection.
@export_multiline var text: String = ""
@export var picture: String = ""
@export var rules: HotelRules
## Fin des noms des sols et des murs qui lui sont propres (voir FloorView).
@export var theme: String = ""

@export_group("Déblocage")
## Hôtel où il faut avoir gagné `needs_stars` étoiles. Vide : toujours ouvert.
@export var needs: StringName = &""
@export_range(1, 5) var needs_stars: int = 1

@export_group("Restauration")
## Type des douze chambres. Celles qui ne sont pas ouvertes au départ sont en
## ruine. Vide : les six chambres du catalogue, et l'aile est à construire.
@export var rooms: Array[RoomTypeData] = []
@export var open_rooms: int = 0
## Grands travaux de cet hôtel, en plus de la boutique.
@export var restorations: Array[UpgradeData] = []
## Dette de départ. Aucune date limite, mais des intérêts chaque matin.
@export var debt: int = 0
@export var story: Array[String] = []


## Vrai s'il faut le remettre en état.
func ruined() -> bool:
	return not rooms.is_empty()
