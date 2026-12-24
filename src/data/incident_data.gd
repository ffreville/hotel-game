class_name IncidentData
extends Resource
## Un type de panne ou d'imprévu. Ceux qui sont en cours sont des Incident.

enum Target { ROOM, WASHER, DRYER, STOVE, FUSE, LOBBY, PLACE }
enum Moment { DAY, ANY, NIGHT }

@export var id: StringName
@export var title: String = ""
## Ce que le client écrit dans son avis.
@export var complaint: String = ""
@export var target: Target = Target.ROOM
@export var icon: String = "icon_wrench"
@export var work_minutes: float = 20.0
@export var needs_tools: bool = true
## Pièces de rechange.
@export var cost: int = 0
## La chambre est inhabitable : ni clé, ni ménage avant réparation.
@export var blocks_room: bool = false
## Satisfaction perdue par minute par les clients touchés.
@export var drain: float = 0.0
## Satisfaction perdue si la nuit se passe sans réparation.
@export var night_penalty: float = 0.0
@export var first_day: int = 1
@export var moment: Moment = Moment.DAY
## Client bruyant à calmer : réglé, ses voisins dorment bien.
@export var noise: bool = false
@export var spawn_weight: float = 1.0
