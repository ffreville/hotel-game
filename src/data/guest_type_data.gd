class_name GuestTypeData
extends Resource
## Un type de clientèle. Les groupes en cours de séjour sont des Guest.

@export var id: StringName
@export var title: String = ""
## Nombre de personnes : la chambre doit avoir au moins autant de places.
@export_range(1, 4) var party_size: int = 1
## Standing attendu (1 à 3).
@export_range(1, 3) var standing: int = 1
## Prix maximum accepté par nuit.
@export var budget: int = 70
## Minutes d'attente dans le hall avant de partir.
@export var patience: float = 90.0
## Dérange les chambres mitoyennes la nuit.
@export var noisy: bool = false
## Se plaint si une chambre mitoyenne est bruyante.
@export var light_sleeper: bool = false
@export var max_nights: int = 2
@export var spawn_weight: float = 1.0
## Étoiles que l'hôtel doit avoir pour que ces clients viennent.
@export_range(1, 5) var stars: int = 1
## Chance d'aller au bar, ou jouer, chaque soir.
@export_range(0.0, 1.0) var bar_taste: float = 0.5
@export_range(0.0, 1.0) var games_taste: float = 0.3
## Envie de se baigner, chaque jour. `kids` : vient avec des enfants.
@export_range(0.0, 1.0) var pool_taste: float = 0.5
@export var kids: bool = false
