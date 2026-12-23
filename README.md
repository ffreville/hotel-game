# Complet ce soir

Prototype de jeu de gestion d'hôtel en 2D vue de dessus, avec **Godot 4.7** et GDScript.
Six chambres, trois employés, sept jours : attribuer les chambres, faire le ménage,
servir les repas et ne jamais manquer de draps propres.

Le prototype doit répondre à une question : est-ce que jongler entre chambres,
ménage et linge est déjà prenant ?

## Lancer

```bash
godot --path .
```

`godot --path . -- --seed=12` rejoue toujours la même partie.

## Version en ligne

https://ffreville.github.io/hotel-game/ (sur ordinateur, à la souris)

À chaque push sur `main`, `.github/workflows/web.yml` lance les tests, exporte la
version web et la publie sur GitHub Pages. Si un test échoue, le site ne change pas.

## Jouer

Les employés ne font rien d'eux-mêmes : chaque action vient d'un clic, et les
ordres s'ajoutent à la file de l'employé choisi.

| Action | Effet |
|---|---|
| Clic sur un client du hall, puis sur une chambre | Réserve la chambre (vert : convient, orange : plaintes, rouge : impossible) |
| Clic sur un client au numéro doré | L'employé choisi lui remet la clé |
| Clic sur un client à la pièce d'or | L'employé choisi encaisse son départ |
| Clic sur l'étagère | Prend jusqu'à deux parures propres |
| Clic sur une chambre à faire | Fait la chambre (il faut porter une parure propre) |
| Clic sur le bac | Dépose le linge sale porté |
| Clic sur le lave-linge | Lance le linge du bac, ou passe le linge lavé au sèche-linge |
| Clic sur le sèche-linge | Range les draps secs sur l'étagère |
| Clic sur le fourneau | Prépare deux assiettes (une assiette nourrit un groupe) |
| Clic sur le passe | Prend jusqu'à deux assiettes prêtes |
| Clic sur un client à table | Lui sert une assiette |
| Clic sur une chambre à la cloche | Room service |
| Clic sur une table sale | La débarrasse |
| Clic sur la caisse à outils | La prend, ou la repose (il n'y en a qu'une) |
| Clic sur un problème (chambre, machine, tableau électrique, souris) | Envoie l'employé le régler |
| Clic droit sur une chambre en panne | Choisit son client, puis clic sur une chambre prête pour le reloger |
| Le soir, après le bilan | Boutique : améliore une chambre ou l'hôtel avec l'argent gagné |
| Touche E, ou clic sur un escalier | Montre l'étage ou le rez-de-chaussée |
| Touche M, ou bouton Son | Coupe ou remet le son |
| Clic sur l'accueil | Place l'employé au comptoir |
| Clic sur un ordre, dans la carte d'un employé | Annule cet ordre |
| Tab, ou clic sur un employé | Change d'employé |
| Espace, 1, 2, 3 | Pause, vitesses ×1, ×2, ×4 |
| Clic droit sur un client | Change sa chambre |
| Clic droit ailleurs, ou Échap | Désélectionne le client |

## Organisation

| Dossier | Contenu |
|---|---|
| `src/sim/` | Simulation pure, sans nœud (`HotelSim`, `Restaurant`, `Room`, `Guest`, `Staff`, `HotelMap`) |
| `src/data/` | Classes `Resource` et catalogue |
| `data/` | Clients, chambres et réglages (`rules.tres`), modifiables dans l'inspecteur |
| `src/view/` | Affichage de l'hôtel |
| `src/ui/` | Interface |
| `assets/sprites/` | Graphismes **provisoires**, dessinés par `tools/make_art.gd` |
| `tests/`, `tools/` | Tests et équilibrage |

## Vérifier et régler

- `tests/run.sh` : tests de la simulation, puis vrais clics sur l'écran de jeu.
- `tools/balance.sh 100` : 100 parties par bot, bots en parallèle.
- Captures d'écran : `godot --path . res://tests/ui_smoke.tscn -- --shots=/un/dossier`

## Remplacer les graphismes

Garder le nom et la taille de chaque fichier de `assets/sprites/`. Cases de 16 × 16.
Personnages : planche de 6 images de 16 × 24 (face arrêt, pas 1, pas 2, puis dos).
Lits : 2 images côte à côte (fait, défait). Ne plus lancer `tools/make_art.gd`
ensuite : il écrase les fichiers.

## Crédits

Police Tiny5, The Tiny5 Project Authors, SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).
