# Phase 0 : bilan des tests techniques (15 décembre 2026)

Moteur : Godot 4.8 stable, GDScript, rendu « Compatibility » (le seul qui fonctionne sur le web).
Vérifications faites dans un environnement sans carte graphique (rendu logiciel), donc **les chiffres de
fluidité restent à mesurer sur vos vrais appareils** (F3 en jeu).

## Test 1 : vallée en relief avec Terrain3D, export web — RÉUSSI

- Vallée de 512 x 512 m, de 0,5 à 123 m d'altitude : rivière avec deux gués, lac, falaises en gradins à l'est,
  collines boisées à l'ouest, village-base en terrasse. 420 pins, 380 chênes, 110 rochers, 90 buissons de baies.
- Terrain3D 1.1 se charge dans Godot 4.8 sur PC et **dans le navigateur** (testé dans Chrome).
  La version web pèse 45 Mo, dont environ 10 Mo transférés après compression.
  **Elle n'a pas besoin des en-têtes d'isolation** : GitHub Pages suffit pour l'héberger.
- Le serveur calcule le relief à partir du même fichier que l'affichage. Aux sommets de la grille,
  l'écart est nul. Entre les sommets, l'écart médian est de 1 mm, le 99e centile de 8,5 cm et le maximum
  de 17 cm sur les terrains praticables : les pieds ne flottent pas.
- Deux ajustements ont été nécessaires :
  - l'« autoshader » de Terrain3D rendait l'herbe presque blanche en mode Compatibility. Le mélange herbe/roche
    selon la pente est donc calculé à la génération ;
  - `get_height()` de Terrain3D ne fait pas d'interpolation, d'où le test réalisé sur les sommets.
- **Reste à mesurer** : la fluidité sur ton PC, ton téléphone et celui d'Arthy (bouton F3, ou panneau visible
  par défaut sur le web).

## Test 2 : serveur qui fait autorité, 8 clients en WebSocket — RÉUSSI

- Un serveur Godot sans affichage et 8 clients robots (dont un tricheur) pendant 30 à 60 s, sur la même machine.
- **Prédiction du client** : 0 recalage pour les 7 clients honnêtes. Le client et le serveur appliquent le même
  code de déplacement aux mêmes entrées, au pas de 1/20 s.
- **Triche bloquée** :
  - vitesse multipliée par 8 et 5 pas par tick : le serveur ignore l'excédent (2 949 entrées rejetées) et ramène
    le tricheur à sa vraie position (écart corrigé jusqu'à 4,5 m) ;
  - récolte à distance : toujours refusée (« C'est trop loin »).
- Ping local d'environ 7 ms. Débit des instantanés : environ 1,5 Ko/s par joueur avec 8 joueurs. La distance de
  visibilité (150 m) limite ce que chacun reçoit.
- **Jeu de rôle** : chat de proximité (dire 20 m, crier 55 m, `/me`, `/hrp`). Les noms restent inconnus tant
  qu'on ne s'est pas présenté (« Inconnu(e) »), et les robots se présentent quand on les approche.
- Robots en mode local (sans réseau, 6 robots pendant 5 min) : 405 actions, 3 feux de camp construits. Ils
  passent la rivière par les gués et contournent les cibles inaccessibles.

## Test 3 : comptes Nakama — RÉUSSI

- Nakama 3.43 et PostgreSQL 16 en local.
- Le client ouvre un compte par e-mail (API REST), puis présente son jeton au serveur de jeu.
- Le serveur de jeu **vérifie lui-même la signature du jeton**, sans rappeler Nakama, et identifie le
  personnage par l'identifiant du compte (stable même si le nom change).
- Résultats :
  - deux comptes valides acceptés ;
  - un client sans compte refusé ;
  - un jeton falsifié refusé ;
  - reconnexion de Mahaut : même personnage, même inventaire (8 bois).
- **À faire avant la mise en ligne** :
  - choisir l'hébergement (Nakama + PostgreSQL + serveur Godot) ;
  - passer en wss:// (TLS) ;
  - changer les clés de test ;
  - désactiver la télémétrie de Nakama.

## Test 4 : personnage en blocs avec une skin — RÉUSSI

- Modèle humanoïde de 1,84 m qui lit **directement une skin 64 x 64 au format Minecraft**, calques compris
  (capuche, veste).
- Animations de marche, de course, de coup (hache ou cueillette) et de position assise.
- 7 skins provisoires originales (voyageur, voyageuse, bûcheron, herboriste, pêcheur, tisserande, Veilleur).
  **Arthy peut déposer ses skins dans `personnages/skins/`** sous le même nom : elles s'affichent sans toucher au code.

## Ce qui est jouable dans le prototype

- Arrivée amnésique, voix intérieure, le Veilleur qui donne la tunique et 5 pièces de bronze.
- Quatre jauges (vie, faim, soif, énergie) et l'endurance pendant l'effort.
- Boire à la rivière, cueillir, abattre, casser des rochers, avec repousse.
- Fabriquer une hache de pierre, un feu de camp (lumière, repos plus rapide) et un abri, et cuire des galettes au feu.
- Cycle jour/nuit (un jour dure 20 minutes réelles).
- Mort en mode Sécurisé : le Veilleur ramène le personnage au village.
- Sauvegarde du monde : ressources, constructions et personnages par compte.

## Décision proposée

Les quatre tests sont concluants : **Godot + Terrain3D + serveur Godot qui fait autorité + Nakama** tient la route.
Il reste une mesure à faire de votre côté : la fluidité sur vos appareils. Ensuite, on peut passer au palier 1.
