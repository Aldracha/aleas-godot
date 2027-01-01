# Atelier de couture (1er janvier)

Au **métier à tisser** (ou dans un atelier) : « Atelier de couture : composer un vêtement… ». On règle à gauche, on voit au milieu sur
un mannequin ou sur soi, et à droite ce que le vêtement demande et vaudra. Rien ne se dépense avant **Coudre**.

Essai sans matériel ni niveau : `/mj couture`.

## Ce qu'on règle
| Onglet | |
|---|---|
| Patrons | douze patrons du métier, les siens, un tirage au hasard, copier et coller un patron en texte |
| Coupe | haut ou robe, jupe, pantalon : encolure, manches (forme, longueur, ampleur), longueur, taille, ampleur, épaisseur, évasement, plis, fente, bas, traîne |
| Étoffes | jusqu'à trois : matière, teinture, motif ; où va chacune ; moitié droite différente (mi-parti) ; doublure |
| Bords | galon, volant, dentelle, fourrure, franges, col, à l'encolure, aux poignets, à la taille, en bas |
| Ornements | boutons, nœuds, rosettes, perles, pierres, breloques, grelots, pompons, plumes : d'un clic sur le vêtement, ou en ligne ; un emblème sur la poitrine |

Glisser : tourner. Molette : approcher. Clic droit : retirer un ornement. Ctrl+Z / Ctrl+Y.

## Les teintures se mélangent
Chaque colorant **absorbe** sa part de lumière, comme un vrai : guède (bleu) et gaude (jaune) donnent du vert, guède et garance du
violet. Jusqu'à trois colorants, de 1 à 9 doses. Le mordant compte : alun (vif), fer (sombre ; avec la noix de galle, noir), cendre,
ou rien (pâle). La soie et le velours prennent mieux que la toile ; le cuir part de son brun.

Garance, guède et gaude se cultivent ; le vert-de-gris se fabrique ; le reste s'achète.

## Le métier
Le talent **Ouvrage Textile** ouvre les choix un à un (le niveau est écrit entre parenthèses), et le nombre d'ornements : ravaudeur,
apprenti tailleur (10), couturier (25), maître couturier (45), grand couturier (70).

Un vêtement cousu a sa chaleur, son poids, sa solidité et sa **prestance** (0 à 100 : de « haillon » à « princier »). La prestance fait
son prix de vente ; elle n'a pas encore d'effet sur les gens.

## Ajouter un motif
**Un joueur** : déposer une image dans `mes_motifs`, à côté du jeu (bouton « Ouvrir le dossier »), puis « Relire le dossier ».
N'importe quelle image convient : on y prend le fond et jusqu'à trois couleurs, à teindre ensuite. Mieux vaut un dessin simple, qui se
répète bord à bord. Les autres joueurs reçoivent le motif en voyant le vêtement.

**Dans le jeu** : une image carrée noire, rouge, verte et bleue (le noir laisse voir l'étoffe, chaque couleur est une teinture) dans
`personnages/couture/motifs/`, et une ligne dans `donnees/p32_couture.json`, « motifs ». Les nôtres sont dessinés par
`outils/couture/motifs.py`.

Modéliser une pièce, dessiner un galon ou une dentelle : [vetements-a-modeler.md](vetements-a-modeler.md).

## Comment c'est fait
- **Le patron** (`scripts/commun/patrons.gd`) est un petit texte d'un ou deux ko. Le serveur (`p32_couture.gd`) le revérifie, compte
  les fournitures, tire la qualité et le garde sous un numéro. L'objet ne porte que ce numéro ; le code d'apparence aussi
  (`…~12~0` : le haut, le bas). Qui voit le vêtement demande le patron une fois.
- **Les formes** (`scripts/client/couture/`) se taillent sur le corps de celui qui le porte, avec sa carrure : `tailleur.gd` (corsage,
  manches, jupes, pantalons), `garnitures.gd` (bords, ornements), `etoffes.gd` (matières). Sur un autre fil : l'image ne s'arrête pas.
- **Les jupes** pendent à seize os ajoutés au squelette, repoussés par les jambes à chaque image (`corps_squelette.gd`). Une basque ou
  une jupe courte suit aussi les cuisses, en partie (`COURTE`, dans `tailleur.gd`).
- Images : `outils/vitrine/couture.tscn`, `outils/vitrine/atelier_couture.tscn`. Tests : `tests/test_couture.gd`.

## Limites
- Les vêtements d'avant (tunique, robe, gambison…) ne se modifient pas ici. Sous un tabard, une jupe large peut dépasser.
- En pleine course, un genou peut percer un instant une jupe, et le bout d'une botte le bas d'une robe.
- Pas encore de capes, de chapeaux, de gants ni de chaussures sur mesure.

## Étude : la couture par pièces
Demande d'Arthy (1er janvier) : composer un vêtement de pièces interchangeables, calculées ou modelées dans Blender. Rien n'est encore
dans le jeu. L'essai (une manche et un col modelés, portés par les six corps ; un surcot par-dessus une robe) est sur la branche
`essai-pieces` : `scripts/client/couture/pieces_modelees.gd`, `outils/couture/pieces_essai.py`, `outils/essai/mesures.gd`.
