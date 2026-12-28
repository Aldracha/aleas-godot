# Faune, créatures et brigands

> Lot 6 (28 décembre) : modèles refaits (`scripts/client/bete.gd`, proportions dans `outils/formes_betes.py`), cinq
> petites espèces en plus (lièvre, belette, blaireau, rat, raton laveur), chasse à l'arc, pièges, pêche :
> `docs/chasse-et-eau.md`. Bêtes de ferme : `docs/elevage.md`. Les tableaux ci-dessous datent de la nuit de Noël.

## Les bêtes

| Espèce | Comportement | Vie | Dégâts | Butin |
|---|---|---|---|---|
| Cerf, biche | craintif (fuit à 14-16 m) | 45, 35 | — | viande, cuir, os (bois de cerf pour le cerf) |
| Lapin, renard | craintif | 6, 14 | — | viande, fourrure |
| Sanglier | neutre : riposte si on le frappe | 60 | 9 | viande, cuir, os |
| Ours brun | neutre | 140 | 18 | viande, fourrure, os |
| Loup (en meute de 3) | hostile : attaque à 13 m | 40 | 7 | viande, fourrure, os |
| **Tourbard** (créature) | hostile, des tourbières | 120 | 14 | mousse de Tourbard, cuir, viande |
| **Cendrecorne** (créature) | hostile, des hauteurs | 170 | 20 | corne de Cendrecorne, fourrure, os |
| **Brumeloup** (créature) | hostile, **la nuit seulement** | 70 | 11 | fourrure de Brumeloup, os |

Les trois créatures sont **originales** (pas de bestiaire existant) ; leurs noms, leur description et leur place dans
le lore sont à revoir avec Arthy.

- 46 bêtes dans 24 territoires choisis sur le relief (forêt, prairie, montagne, marais), loin de la capitale (les
  créatures à plus de 140 m). Une bête ne s'éloigne pas de plus de 34 m de son territoire, n'entre jamais dans la
  capitale et ne se jette pas à l'eau.
- Les bêtes hostiles ne s'en prennent pas à qui est dans la capitale ni sur un chemin de ronde.
- Abattue, une bête réapparaît dans son territoire 4 minutes plus tard (15 pour une créature).

## Les brigands

Deux camps de trois brigands, dans les bois (110 à 220 m de la capitale). Ils attaquent à 14 m, apostrophent leur
victime (« La bourse ou la vie ! »), et lâchent quelques pièces et objets. Les camps ne figurent pas sur les cartes
vendues. Les gardes de la capitale chassent les brigands qui s'approchent.

## Chasse et combat simple

- **Clic gauche** (ou **E** près d'une bête ou d'un brigand) : frapper. Une frappe toutes les 0,8 s, à 2,4 m au plus.
- Dégâts : mains nues 3, hache ou pioche 7, couteau 5, **gourdin 7, lance d'os 12, épée courte 17** ; × la Force
  (même effet que pour la récolte). L'arme s'use.
- Les bêtes mordent ou chargent : les dégâts sont réduits par la Constitution. À 0 de vie, le Veilleur ramène le
  personnage (mode Sécurisé, comme avant).
- Nouvelles recettes : **gourdin** (3 bois, à la main), **lance d'os** (2 bois, 2 os, 1 corde), **viande grillée** (au
  feu de camp : 30 de faim contre 6 pour la viande crue). L'épée courte s'achète chez Berthe (70 bronze).
- Berthe achète le cuir, la fourrure, les os, les bois de cerf et (cher) les trophées des créatures.

## Modèles

Modèles par code, à quatre pattes (`scripts/client/personnage.gd`, `_construire_bete`), d'après la « forme » de chaque
espèce : taille, couleurs, bois, défenses, corne, pics dorsaux, oreilles, queue, yeux lumineux. Ils marchent et
courent (pattes en diagonale) et donnent un coup de tête pour attaquer. À remplacer par des modèles Blender quand il y
en aura.

Données : `donnees/p8_faune.json`, produit par `outils/generer_faune.py`. Code serveur : `scripts/serveur/p8_faune.gd`.
