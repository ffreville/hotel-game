class_name UpgradeData
extends Resource
## Une amélioration vendue à la boutique. Les effets s'additionnent ;
## une valeur à zéro ne change rien.

@export var id: StringName
@export var title: String = ""
@export var description: String = ""
@export var icon: String = "icon_star"
@export var price: int = 100
## Heures de travaux ou de livraison. La chambre est fermée pendant ce temps.
@export var hours: float = 4.0
## Vrai : s'achète chambre par chambre. Faux : pour tout l'hôtel.
@export var per_room: bool = false
## Nombre d'achats possibles (par chambre si per_room).
@export var max_count: int = 1
## Étoiles que l'hôtel doit avoir pour la vendre.
@export_range(1, 5) var stars: int = 1

@export_group("Chambre")
@export var standing: int = 0
## Supplément par nuit, payé par tous les clients.
@export var night_fee: int = 0
@export var satisfaction: float = 0.0
@export var guest_note: String = ""
@export var soundproof: bool = false

@export_group("Hôtel")
## Grands travaux d'un hôtel en ruine (voir HotelData.restorations).
@export var restoration: bool = false
## Nouvelle pièce, qui porte cet id (voir HotelMap.WINGS).
@export var wing: bool = false
## Livré sans chantier.
@export var delivery: bool = false
## Objet visible dans l'hôtel, vendu dans l'onglet Objets (voir HotelView).
@export var decor: bool = false
## Multiplie les saletés laissées, et la durée pour les nettoyer.
@export var mess_rate: float = 1.0
@export var mop_time: float = 1.0
## Multiplie les bêtises d'enfants, le temps qu'ils y mettent, et la saleté
## laissée dans la piscine.
@export var kid_rate: float = 1.0
@export var kid_time: float = 1.0
@export var pool_dirt_rate: float = 1.0
## Satisfaction gagnée à l'arrivée, et à chaque repas servi.
@export var welcome: float = 0.0
@export var meal_joy: float = 0.0
## Multiplie la vitesse de l'attente dans le hall.
@export var hall_wait: float = 1.0
## Euros laissés par chaque client content qui part.
@export var tip_jar: int = 0
@export var linen: int = 0
@export var plates: int = 0
## Multiplie la durée des cycles de lavage et de séchage.
@export var machine_time: float = 1.0
## Appareils arrêtés pendant la pose (IncidentData.Target).
@export var closes: Array[int] = []
