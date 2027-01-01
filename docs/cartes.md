# Plusieurs cartes, et les chemins qui les relient

Le jeu commence dans le val. Au bord de la carte, au bout d'un chemin (ou au fond d'une mine), un **passage** mène à une autre
carte, dessinée dans le mode créatif. On peut en enchaîner autant qu'on veut, chacune avec son relief, son climat, ses mines et ses
habitants.

## Ajouter une région

1. **Dessiner la carte.** Mode créatif → « Carte vierge » : forme (plaine, collines, île, montagnes), climat (tempéré, froid,
   aride) et quantité de bois. Relief, rivières, mines, routes, maisons, habitants : tout le mode créatif sert
   (`docs/mode-creatif.md`).
2. **Poser un passage** au bout d'un chemin : rayon « Routes », « Passage vers une autre carte ». Deux bornes et un panneau
   marquent la ligne à franchir. Dans le panneau de droite : son nom, la carte où il mène, et le passage par lequel on arrive.
   Au fond d'une galerie : le même, dans le rayon « Mines ».
3. **Mettre en jeu** : menu « Projet » → « Mettre cette carte en jeu… ». On y choisit aussi si des bêtes sauvages y vivent, et si
   l'on a le droit d'y bâtir. « Essayer en jeu » lance une partie directement sur cette carte.
4. **Ouvrir le chemin dans l'autre sens.** Un passage ne mène que d'un côté : pour revenir, il en faut un aussi sur la carte
   d'arrivée. Pour le val : mode créatif → « Retoucher le val », qui garde la ville et les gens, et y ajoute ce qu'on dessine.

Un projet en jeu porte un ● dans la liste. On le modifie quand on veut : la partie suivante prend la dernière version.

## Ce que voit le joueur

- En approchant, le nom de la région s'affiche ; le panneau l'écrit aussi. Passer la ligne (ou E devant le panneau) suffit.
- L'écran se voile, la carte se charge, et l'on arrive de l'autre côté, face au chemin.
- On garde tout : sac, vêtements, état du corps, talents, réputation, monture, bêtes qui suivent, charrette et son contenu.
- On ne passe pas trop chargé pour marcher, ni en barque.
- L'heure, la saison et le jour sont les mêmes partout. Le temps qu'il fait change avec le climat : il gèle plus tôt et plus
  longtemps en pays froid.
- M ouvre la carte de la région où l'on est.
- En quittant la partie, on revient là où l'on était.

## À plusieurs

Chacun peut être sur une carte différente. On ne voit et l'on n'entend que ceux de la même carte ; le salon hors jeu (HRP) reste
commun. Le serveur fait foi : celui qui n'a pas une carte, ou qui en a une autre version, la reçoit en arrivant, et la garde pour
la fois suivante.

## Les deux cartes d'exemple

- **Col du Sud** : une retouche du val. Un chemin part du cimetière vers le sud et passe un col.
- **Hautes-Terres** : un pays de collines et de neige, avec une rivière, un lac, un hameau, et la mine du Glacier, sur deux niveaux.

Elles servent à essayer. Pour les ôter : mode créatif, en bas de la liste des projets, « Retirer du jeu ». Les ouvrir et les
changer en fait une copie à soi, qui remplace l'exemple.

## Ce qui n'y est pas encore

- Sur une carte dessinée, pas de garde, de prévôt, de marchande ni de greffier : ses habitants se promènent et parlent, sans plus.
- Le courrier, les parcelles et les annonces restent sur la carte où l'on est.
- Les modèles 3D personnels (`mes_modeles`) ne voyagent pas avec la carte : chaque joueur doit avoir les mêmes.
- On ne fait pas encore le tour d'une carte par la mer.

## Pour le code

| Fichier | Rôle |
|---|---|
| `scripts/commun/cartes.gd` | la liste des cartes en jeu, où les chercher, celles reçues d'un serveur |
| `scripts/commun/carte_creation.gd` | d'un projet créatif à une carte jouable : sol, murs, étages, mines, ressources, postes, passages |
| `scripts/commun/donnees.gd` | `activer(carte)` : le monde, la ville et les ressources de la carte dont on s'occupe |
| `scripts/serveur/p30_voyage.gd` | franchir un passage ; ce qu'on emporte |
| `scripts/serveur/simulation.gd` | une simulation par carte ; temps, calendrier et numéros d'objets en commun |
| `scripts/commun/reseau.gd` | à quelle carte va chaque message ; envoi de la carte ; `s_voyage`, `c_pret`, `s_carte` |
| `scripts/client/passage_visuel.gd`, `ecran_voyage.gd`, `creatif/habitants.gd` | bornes et panneau, voile, habitants |

- Une carte est un fichier de projet créatif. Sa clé est le nom du fichier ; « val » pour une retouche du val.
- Recherche : `cartes/` (livrées), `user://creations`, `creations/` à côté du jeu, puis `--cartes dossier`. La dernière l'emporte.
- Sauvegardes : une par carte (`<partie>-<clé>.json`) ; le joueur est dans celle de la carte principale, avec la carte où il se trouve.
- Lancer sur une carte : `Aleas.exe -- --demo --sur exemple-hautes-terres`.
- Refaire les exemples : `godot --headless res://outils/exemple_cartes.tscn`.
- Essais : `tests/test_voyage.tscn`, `tests/test_reseau_cartes.sh`.
