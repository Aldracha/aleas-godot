# Vêtements : comment le jeu les fait, et comment en ajouter

Pour qui modélise ou dessine. Modèle de référence : `Aleas-personnages-de-base.blend` (fait par
`outils/corps_universel/vers_blender.py`).

## Le corps
- Un homme (1,82 m) et une femme (1,78 m), bras écartés, à l'échelle : 1 unité = 1 mètre. Corps de Quaternius (Universal Base
  Characters, CC0), avec nos réglages.
- **Un seul squelette de 52 os**, mêmes noms pour les deux, ceux de Quaternius (`pelvis`, `spine_01`, `upperarm_l`…).
- **Morphologies** : 21 curseurs du visage et du corps, plus mince, fort et âgé. Ce sont des clés de forme, à mélanger.
  La taille se règle en agrandissant tout le personnage.

## Deux sortes de vêtements

### 1. Les vêtements fixes : des maillages qu'on échange
Tunique, braies, bottes, robe, capuche… Un maillage par vêtement, tenu par le même squelette. Il porte les mêmes clés de forme que le
corps : il grossit avec lui. Le jeu n'affiche pas la peau qu'il recouvre. Dans le `.blend` : collections « 4. Vêtements ».

### 2. L'atelier de couture : tout est calculé
**Il n'y a pas de bibliothèque de manches ou de cols à échanger.** Le vêtement est taillé sur le corps de celui qui le porte, avec
ses morphologies, à partir d'un petit texte (le patron) :
- **corsage et pantalon** : la peau elle-même, écartée de 1 à 2 cm, tendue d'une bosse à l'autre comme un tissu, puis coupée
  le long de l'encolure, de la taille, des chevilles ;
- **manches** : des anneaux le long du bras, qui partent de l'emmanchure ; la coupe règle leur largeur ;
- **jupes et bas de robe** : des anneaux qui tombent de la taille, avec évasement, plis, fente, traîne. Seize os ajoutés les
  écartent devant les jambes ;
- **bords** : galon, dentelle, volant, fourrure, franges, col, posés le long des coupes ;
- **ornements** : de petits modèles posés à un endroit ou en ligne.

Dans le `.blend` : collections « 5. Cousus par l'atelier » (une robe, un pourpoint et un pantalon bouffant). Ce sont des exemples
pour voir le résultat : les retoucher ne change pas l'atelier.

## Ce qu'on peut ajouter

| Quoi | Ce qu'il faut fournir |
|---|---|
| **Motif** de tissu | PNG carré 256 × 256 qui se répète bord à bord : fond noir, et jusqu'à trois couleurs (rouge, vert, bleu purs). Le joueur les teint. À essayer tout de suite en le mettant dans `mes_motifs`, à côté du jeu |
| **Emblème** | pareil, un seul dessin centré |
| **Galon** | 256 × 64, mêmes couleurs, se répète en longueur |
| **Dentelle** | 256 × 128, fil blanc sur noir, cousue par le haut, se répète en longueur |
| **Ornement** (broche, fermoir, breloque…) | un petit modèle de 20 à 200 triangles, face vers l'avant, origine au point de couture |
| **Vêtement fixe**, chapeau, cape, chaussures, gants | un modèle sur le corps de référence, selon les règles ci-dessous |
| **Nouvelle coupe** pour l'atelier (manche, encolure, jupe) | un croquis de face, de côté et de dos, ou un modèle : on le traduit en calcul |

## Modéliser un vêtement fixe
1. Ne pas bouger, agrandir ni retoucher le corps. Un objet par vêtement, une version par corps (homme, femme).
2. Le garder 5 à 15 mm au-dessus de la peau, avec une épaisseur visible aux ouvertures. Rien dessous : la peau sera cachée.
3. 1 000 à 4 000 triangles ; plus de boucles aux épaules, coudes, hanches et genoux.
4. Poids : les copier depuis le corps (modificateur « Transfert de données », groupes de sommets), quatre os au plus par point.
5. Clés de forme : inutile, on les transfère depuis le corps.
6. Dépliage UV fait. Matières : si possible celles du fichier (Étoffe, Cuir, Mailles, Matelassé, Bois) ; sinon une image de
   1024 × 1024 par vêtement. Dire quelle partie doit pouvoir se teindre.
7. Appliquer rotation et échelle, puis envoyer le `.blend`.
