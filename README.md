# Complet ce soir

Jeu de gestion d'hôtel en 2D vue de dessus, avec **Godot 4.7** et GDScript.
Six chambres vides, 400 € et personne pour aider au départ : embaucher ou non, attribuer
les chambres, faire le ménage,
servir les repas, ne jamais manquer de draps propres, et mener l'hôtel jusqu'à cinq étoiles.

## Hôtels à thème

« Nouvelle partie » demande quel hôtel jouer. Chacun est un fichier de `data/hotels/`.

| Hôtel | S'ouvre | But |
|---|---|---|
| Le Classique | tout de suite | cinq étoiles |
| L'auberge à restaurer | à 3 étoiles dans le Classique | restaurer 9 chambres, la cuisine, le toit et la façade, et rembourser 2500 € |
| Le Crassebourg | une fois l'auberge restaurée | nettoyer 250 saletés, réussir 15 soirs propres et avoir 4 étoiles |
| Le Resort | une fois le but du Crassebourg atteint | éviter 60 bêtises d'enfants, 100 baignades et 4 étoiles |

Aucun n'a de date limite. `tools/balance.gd` accepte « auberge », « ville » ou « resort » en dernier argument.

Dans tous les hôtels, un client peut salir le sol (boue, vomi, pipi, nourriture, déchets) : rare ailleurs, constant au Crassebourg. Voir `src/sim/filth.gd` et le groupe « Saletés » de `src/data/hotel_rules.gd`.

Le Resort a une piscine dont l'eau se salit (`src/sim/leisure.gd`), et des enfants qui sortent faire des bêtises : casser, dessiner, couper le courant, savonner la piscine (`src/sim/kids.gd`).

## Lancer

```bash
godot --path .
```

`godot --path . -- --seed=12` rejoue toujours la même partie, sans toucher à la sauvegarde.

## Version en ligne

https://ffreville.github.io/hotel-game/ (sur ordinateur, à la souris)

À chaque push sur `main`, `.github/workflows/web.yml` lance les tests, exporte la
version web et la publie sur GitHub Pages. Si un test échoue, le site ne change pas.

## Jouer

Les employés ne font rien d'eux-mêmes. Un clic sur un endroit, un client ou un problème
ouvre un petit menu avec ce que l'employé choisi peut y faire. Ce qui est impossible est
grisé, avec la raison. Les ordres s'ajoutent à la file de l'employé.

| Clic sur | Actions du menu |
|---|---|
| Un client du hall | Choisir ou changer sa chambre, remettre la clé (numéro doré), encaisser (pièce d'or), refuser |
| Un client à table | Servir une assiette |
| Une chambre | Room service, réparer, reloger le client, faire ou rafraîchir la chambre |
| L'étagère | Prendre jusqu'à deux parures propres |
| Le bac, à côté de l'étagère | Déposer le linge sale porté |
| Le lave-linge, le sèche-linge | Laver, passer au sèche-linge, ranger |
| Le fourneau, le passe | Cuisiner, prendre des assiettes |
| La poubelle de la cuisine | Jeter les assiettes portées (elles disparaissent) |
| Une table sale | Débarrasser |
| La caisse à outils | La prendre ou la reposer (il n'y en a qu'une) |
| La machine à café | Faire une pause |
| L'accueil | Se placer au comptoir |

Une fois « Choisir sa chambre » cliqué, un clic sur une chambre la réserve (vert :
convient, orange : plaintes, rouge : impossible).

| Autres commandes | Effet |
|---|---|
| Tab, ou clic sur un employé | Change d'employé |
| Clic sur un ordre, dans sa carte | Annule cet ordre |
| Clic droit sur un client, ou sur une chambre en panne | Choisit directement une autre chambre |
| Clic ailleurs, clic droit ou Échap | Ferme le menu ou désélectionne le client |
| Échap, ou bouton Menu | Pause : règles, options, menu principal |
| Glisser la carte, ou flèches | La déplace |
| Molette, ou touche Z | Agrandit ou dézoome |
| Icône à gauche | Notification : montre l'endroit, un par un s'il y en a plusieurs |
| Touche O, ou clic sur l'étoile en haut | Objectifs de la prochaine étoile (O ou Échap les referme) |
| Touche A, ou « Auto » sur une carte | La personne enchaîne seule ses tâches, ou attend tes ordres |
| Touche M | Coupe ou remet le son |
| Espace, 1, 2, 3 | Pause, vitesses ×1, ×2, ×4 (×20 la nuit) |
| Touche B, bouton Boutique, ou clic sur un emplacement vide | Boutique, personnel et travaux en cours (le temps s'arrête) |

## Spécialités

Tout le monde peut tout faire. Chacun a une spécialité (accueil, ménage, cuisine ou
réparations), montrée par l'icône de sa carte : ce travail-là lui prend 30 % de temps en
moins. Réglages : `specialty` (`data/staff/`) et `specialty_time` (`src/data/hotel_rules.gd`).

## Employés autonomes

Une personne embauchée enchaîne seule ses tâches : bouton « Auto » de sa carte, ou touche A.
La première personne attend tes clics, mais on peut aussi la passer en « Auto ».

- Après 4 minutes sans ordre (`initiative_minutes`), elle choisit la tâche la plus utile,
  de préférence dans sa spécialité et près d'elle, et va chercher seule draps, assiettes ou outils.
- Personne ne prend une tâche déjà dans la file d'un autre.
- Tes ordres passent devant ses idées. Si tu donnes sa tâche à quelqu'un d'autre avant
  qu'elle l'ait commencée, elle en change aussitôt. Marcher ne compte pas comme commencer.
- Le choix des chambres, les achats, les formations et la place du chat restent au joueur.

Règles et priorités : `src/sim/initiative.gd`.

## Départ et équipe

La partie s'ouvre à 9 h, dans un hôtel vide, avec Camille seulement. Lou, Noé et Sacha
postulent aussitôt (boutique, onglet Personnel) et arrivent deux heures après l'embauche ;
quelqu'un de déjà formé met un jour. Trois personnes au plus, quatre dès deux étoiles.
Chaque salaire s'ajoute aux charges du matin, et la journée d'une personne renvoyée reste due.
Réglages : `start_money`, `daily_costs` (`data/rules.tres`), `opening_guests`, `small_team`
et `hire_hours` (`src/data/hotel_rules.gd`), salaires dans `data/staff/`.

Les tests partent d'un hôtel déjà lancé (`tests/started_hotel.gd`).

## Travaux et délais

Tout se commande à n'importe quelle heure, se paie tout de suite et prend du temps, de
quelques heures à trois jours. Durées : champs `hours` (`data/upgrades/`), `build_hours`
(`data/rooms/`), `training_hours` et `hire_hours` (`src/data/hotel_rules.gd`).

- Une chambre est fermée pendant ses travaux. Elle doit être libre au départ.
- Le fourneau et les machines sont arrêtés pendant leur remplacement.
- Deux chantiers au plus à la fois (`sites_max`). Les livraisons, formations et embauches
  ne comptent pas.
- Une personne en formation est absente. Une personne embauchée arrive après un ou deux
  jours, et n'est payée qu'à partir de là.

## Bar et salle de jeux

Deux pièces à construire (boutique, Hôtel, « Pièces »), chacune avec sa porte
(`HotelMap.WINGS`) : le bar sous le restaurant, les jeux au bout du couloir.

- Bar (2 étoiles) : les clients y viennent de 17 h à 21 h et attendent qu'on les serve.
  Le verre s'ajoute à leur note.
- Salle de jeux (3 étoiles) : ils y jouent seuls, de 14 h à 21 h. Il faut relever les
  pièces, sinon les machines s'arrêtent.

Goûts par type de client : `bar_taste` et `games_taste` (`data/guests/`). Prix : groupe
« Bar et jeux » de `HotelRules`. Règles : `src/sim/leisure.gd`.

## La nuit

À 22 h, les clients se couchent et le hall ferme. La nuit se joue jusqu'à 7 h, puis vient
le bilan. L'équipe se repose si on ne lui donne pas d'ordre. L'accéléré ×20 repasse à ×1
quand il se passe quelque chose : client bruyant à calmer, fuite, coupure de courant,
arrivée tardive ou petite faim. Hors bruit, une nuit sur deux est calme (`night_chance`).

## Menu et premier jour guidé

- Trois places de sauvegarde. « Continuer » reprend la dernière partie jouée, « Mes
  parties » les montre toutes et permet d'en effacer une (deux clics).
- Le premier jour guidé (`src/ui/guide.gd`) arrête le temps et entoure l'endroit à
  cliquer, au moment où chaque geste sert. « Passer le tutoriel » l'arrête à tout moment.
- Son, volume et plein écran sont communs à toutes les parties (`user://settings.cfg`).

## Habitués

Un client parti à 5 étoiles peut entrer au carnet (`src/sim/regulars.gd`) : il revient
2 à 5 jours plus tard, avec un nom et une habitude (sa chambre, le calme ou des repas
servis vite), à la place d'un client ordinaire. Mal reçu, perdu ou refusé, il ne revient plus.
Les réglages sont dans `HotelRules`, groupe « Habitués ».

## Demandes et chat

À partir du jour 2, des clients demandent un oreiller, un réveil à 6 h ou un taxi
(`src/sim/requests.gd`). Il faut y répondre à temps.

Le chat s'adopte à la boutique (`src/sim/hotel_cat.gd`). Nourri chaque jour, il fait
patienter le hall et finit par attraper la souris. Des clients y sont allergiques :
on peut l'envoyer au service.

## Objets

Cinq objets de décoration (`data/upgrades/`, avec `decor = true`) se voient dans l'hôtel
et ont chacun un petit effet, réglé dans leur fichier.

## Succès

Vingt-quatre succès (`src/sim/achievements.gd`), communs à toutes les parties et gardés à part
(`user://succes.cfg`) : effacer une partie ne les efface pas. Ils regardent la partie
sans la changer. Pour savoir lesquels tombent, et à quelle fréquence :
`godot --headless --path . --script res://tools/balance.gd -- 8 soigneux 7 succès`.

## Étoiles, semaines et sauvegarde

- L'hôtel commence avec une étoile. Chaque matin, si tous les objectifs sont remplis, il
  en gagne une autre, pour toujours. Objectifs : `data/stars/`.
- Une étoile ouvre des clients, des chambres ou des améliorations (champ `stars` des
  fichiers de `data/`). Elle rapporte plus par nuit, mais les clients attendent moins
  longtemps, sont plus difficiles à satisfaire, et les charges montent.
- La partie n'a pas de fin : un bilan plus complet s'affiche tous les sept jours.
- La partie est sauvegardée toutes les dix secondes, au bilan, après chaque achat et en
  quittant (`user://partie.save`, `partie_2.save` et `partie_3.save`, dans le navigateur pour la version web). Si une
  modification du code empêche de relire les anciennes parties, augmenter
  `SaveGame.VERSION` : elles seront ignorées au lieu de planter.

## Organisation

| Dossier | Contenu |
|---|---|
| `src/sim/` | Simulation pure, sans nœud (`HotelSim`, `Restaurant`, `Room`, `Guest`, `Staff`, `Team`, `Rating`, `HotelMap`) et sauvegarde (`SaveGame`) |
| `src/data/` | Classes `Resource` et catalogue |
| `data/` | Clients, chambres, personnel, caractères et réglages (`rules.tres`), modifiables dans l'inspecteur |
| `src/view/` | Affichage de l'hôtel |
| `src/ui/` | Interface |
| `assets/sprites/` | Graphismes **provisoires**, dessinés par `tools/make_art.gd` |
| `tests/`, `tools/` | Tests et équilibrage |

## Vérifier et régler

- `tests/run.sh` : tests de la simulation, puis vrais clics sur l'écran de jeu.
- `tools/balance.sh 100` : 100 parties d'une semaine par bot, bots en parallèle.
  `tools/balance.sh 20 28` : 20 parties de quatre semaines.
- Captures d'écran : `godot --path . res://tests/ui_smoke.tscn -- --shots=/un/dossier`

## Remplacer les graphismes

Garder le nom et la taille de chaque fichier de `assets/sprites/`. Cases de 16 × 16.
Personnages : planche de 6 images de 16 × 24 (face arrêt, pas 1, pas 2, puis dos).
Lits : 2 images côte à côte (fait, défait). Ne plus lancer `tools/make_art.gd`
ensuite : il écrase les fichiers.

## Crédits

Police Tiny5, The Tiny5 Project Authors, SIL Open Font License 1.1 (`assets/fonts/OFL.txt`).
