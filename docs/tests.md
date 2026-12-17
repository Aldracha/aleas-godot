# Tests automatiques

Lancer tout : `bash tests/lancer_tests.sh`, ou `bash tests/lancer_tests.sh --rapide` pour sauter le réseau et les comptes.
Sous Windows : `outils\windows\Lancer-tests.bat`, depuis le dossier du projet, avec Godot 4.8 installé.
Dans l'éditeur Godot : ouvrir une scène `tests/test_*.tscn` puis F6. Le résultat s'affiche dans la console.

| Test | Ce qu'il vérifie | Vérifications |
|---|---|---|
| `test_fonctionnalites` | **Chaque règle du serveur, une par une** (voir ci-dessous) | 112 |
| `test_client` | **L'interface en jouant vraiment** : touches, invites, dialogues, panneaux, chat, talents, construction avec aperçu, réserve, commerce, villageois | 29 |
| `test_palier1` | Un scénario de partie complet : talents, construction, recrutement, une journée de villageois, commerce, vol, pénalités | 26 |
| `test_relief` | Le relief calculé par le serveur colle au relief affiché | 1 |
| `test_reseau.sh` | Serveur dédié et 8 clients WebSocket, dont un tricheur | bilans |
| `test_comptes.sh` | Comptes Nakama : valide, sans compte, jeton falsifié, reconnexion | 5 cas |
| `test_palier2` à `8` (branches) | Critères d'acceptation des paliers à venir, avec ce qui est déjà vérifiable | — |

## Détail de `test_fonctionnalites` (112 vérifications)

- **Déplacement** : vitesses de marche et de course, endurance, eau profonde infranchissable, gué traversable et
  plus lent, falaise, bords du monde, direction trop longue ramenée à 1.
- **Jauges** : faim et soif par minute, repos assis 3 fois plus rapide, perte de vie sans boire, mort puis retour
  par le Veilleur.
- **Boire, manger, le Veilleur** : eau à portée, consommation, refus, dons uniques.
- **Récolte** : nombre de coups, butin, ressource épuisée, repousse, hache, distance, épuisement, délai entre deux
  actions, progression du talent.
- **Fabrication** : corde, ingrédients manquants, station (feu), bâtiments à placer.
- **Construction** : distance, village, eau, arbre à dégager, chevauchement, consommation, diffusion, talent requis.
- **Talents** : points de départ, synergies, prérequis, coûts, point gagné avec le temps, titres, plafond sans
  régression.
- **Chat** : portée de chaque mode (chuchoter 3 m, dire 20 m, crier 55 m, `/me` 20 m, hors jeu partout),
  chuchotement vu sans être entendu, mode inconnu, nettoyage du texte, « Inconnu(e) », vrai pseudo en hors jeu.
- **Identités** : présentation à sens unique, distance, villageois qui se présentent.
- **Arrivée des joueurs** : pseudos invalides ou nettoyés, doublons, état initial, départs, villageois permanents.
- **Anti-triche** : file d'entrées limitée, un pas par tick, entrées rejouées ou mal formées, paramètres
  invalides, actions d'un inconnu.
- **Économie** : monnaie, prix selon la réputation, budget quotidien de Berthe, commandes, distance, don et karma
  plafonné.
- **Villageois** : conditions de recrutement, métiers, ordres d'un autre joueur refusés, faim, départ, repas,
  renvoi, retour au lit la nuit.
- **Sauvegarde** : position, inventaire, talents, réputation, connaissances, conversion des anciennes pièces,
  constructions, réserves, ressources, villageois.
- **Robots** : 2 minutes de vie autonome.
- **Client** : prédiction sans correction, recalage, interpolation des autres joueurs.

## Défauts trouvés par ces tests (et corrigés)

- La sauvegarde des villageois écrivait une valeur infinie, mal relue au chargement.
- La touche E choisissait le PNJ d'une liste fixe au lieu du plus proche (Berthe passait avant un villageois collé
  à toi).
- L'aperçu de construction annonçait un problème d'emplacement avant de signaler qu'il manquait le talent.
- Un mode de chat inventé par un client (`longueur_max`) aurait porté à 220 m. Seuls les 5 modes prévus sont
  maintenant acceptés.
