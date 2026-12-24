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

## Chambres 101 à 106, si elles ne sont pas celles du classique.
@export var first_rooms: Array[RoomTypeData] = []
## Déjà installé à l'ouverture.
@export var gifts: Array[UpgradeData] = []

@export_group("Déblocage")
## Hôtel où il faut avoir gagné `needs_stars` étoiles. Vide : toujours ouvert.
@export var needs: StringName = &""
@export_range(1, 5) var needs_stars: int = 1
## Vrai : il faut avoir atteint le but de cet hôtel, et non ses étoiles.
@export var needs_finished: bool = false
@export var needs_text: String = ""

@export_group("But")
## Onglet de cet hôtel dans la boutique. Vide : seul but, les cinq étoiles.
@export var page: String = ""
@export var goal_title: String = ""
@export var done_title: String = ""
@export var done_text: String = ""
@export var open_text: String = "Ouvrir l'hôtel"
## Saletés à nettoyer, soirs propres et étoiles à atteindre. À zéro : sans objet.
@export var clean_goal: int = 0
@export var clean_nights: int = 0
@export var goal_stars: int = 0
## Bêtises évitées et baignades à atteindre.
@export var kids_goal: int = 0
@export var swims_goal: int = 0

@export_group("Restauration")
## Type des douze chambres. Celles qui ne sont pas ouvertes au départ sont en
## ruine. Vide : les six chambres du catalogue, et l'aile est à construire.
@export var rooms: Array[RoomTypeData] = []
@export var open_rooms: int = 0
## Achats propres à cet hôtel, en plus de la boutique.
@export var restorations: Array[UpgradeData] = []
## Dette de départ. Aucune date limite, mais des intérêts chaque matin.
@export var debt: int = 0
@export var story: Array[String] = []


## Ce qu'il faut avoir fait pour l'ouvrir.
func lock_text(needed: HotelData) -> String:
	return needs_text if needs_text != "" else "Il faut %d étoiles dans %s." % [needs_stars, needed.title]


## Vrai s'il faut le remettre en état.
func ruined() -> bool:
	return not rooms.is_empty()
