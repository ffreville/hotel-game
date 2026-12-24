class_name RoomTypeData
extends Resource
## Un type de chambre.

@export var id: StringName
@export var title: String = ""
@export_range(1, 4) var capacity: int = 1
@export_range(1, 3) var standing: int = 1
## Prix par nuit.
@export var price: int = 60
## Construction d'une chambre de ce type à l'étage. 0 : pas à vendre.
@export var build_price: int = 0
## Heures de chantier.
@export var build_hours: float = 24.0
## Étoiles que l'hôtel doit avoir pour la construire.
@export_range(1, 5) var stars: int = 1
