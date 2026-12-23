class_name StarData
extends Resource
## Ce qu'il faut réussir pour obtenir une étoile d'hôtel. Une valeur à zéro
## n'est pas demandée. Clients, repas, réparations et jours calmes se comptent
## depuis l'étoile précédente ; le reste se regarde chaque soir.

@export_range(2, 5) var stars: int = 2

@export_group("Depuis la dernière étoile")
## Avis à 4 ou 5 étoiles.
@export var happy: int = 0
@export var meals: int = 0
@export var fixed: int = 0
## Journées sans client perdu ni refusé.
@export var calm_days: int = 0

@export_group("Le soir")
@export var reputation: float = 0.0
@export var rooms: int = 0
## Chambres de standing 3.
@export var luxury: int = 0
