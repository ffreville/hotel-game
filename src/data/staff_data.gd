class_name StaffData
extends Resource
## Un employé de départ, ou quelqu'un qui cherche du travail.

## Aussi le nom de sa planche dans assets/sprites/.
@export var id: StringName
@export var name: String = ""
@export var character: TraitData
## Niveaux au départ : accueil, ménage, cuisine, réparations.
@export var skills: Array[int] = [0, 0, 0, 0]
## Salaire par jour. Zéro : c'est la personne qui tient l'hôtel, elle reste.
@export var wage: int = 0
## Poste à l'arrivée, s'il est libre.
@export var post: Staff.Post = Staff.Post.NONE
