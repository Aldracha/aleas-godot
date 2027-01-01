# Grottes et métaux (lot 6 du 29/12)

On ne creuse pas la carte : on entre à pied dans des **grottes**. Données : `donnees/p20_metaux.json` (généré par
`outils/generer_metaux.py`). Tests : `tests/test_carte.gd`.

## Les grottes
Mine des Monts de Fer, Trou aux Cuivres, Grotte aux Étains, Caverne du Pic d'Argent. Il y fait noir : prendre une torche. On peut y poser
torches sur pied, lanternes, braseros et feux, rien d'autre. Une grotte visitée s'inscrit sur la carte du personnage.

## Du filon à l'outil
| Étape | Où | Quoi |
|---|---|---|
| Miner | filon, pioche en main | pioche de pierre : cuivre, étain, charbon ; **pioche de bronze** : fer, argent, or |
| Charbon | meule à charbon | 4 bois → 3 charbons, ou 2 charbons de terre → 3 |
| Fondre | bas fourneau | 3 minerais + charbon → 1 lingot (4 pour le fer) ; bronze : 3 cuivre + 1 étain → 4 |
| Forger | forge | outils, armes, clous, bijoux |

Le cuivre, l'étain et le bronze sont ouverts à tous. Le fer, l'argent et l'or demandent le talent **Forge** ; les bijoux,
**Orfèvrerie**. Un filon épuisé revient en 30 minutes (charbon) à 2 heures (or). La meule, le bas fourneau et la forge se bâtissent aussi
chez soi (B > Atelier).

## Code
Une grotte est l'**étage −1** (`scripts/commun/grottes.gd`) : une surface, des parois et une rampe derrière la bouche.
`scripts/client/grottes_visuel.gd` dessine la bouche et le dedans ; dehors n'est plus affiché quand on est dessous.

Les mines dessinées dans le mode créatif (`docs/mode-creatif.md`) ont **plusieurs niveaux** : étages −1 à −6. `Mines.niveaux` répartit les
galeries : deux morceaux restent au même étage tant qu'aucun ne passe au-dessus de l'autre ; là où un tunnel en lacets change d'étage,
un **joint** (`Batiments.joints`) fait passer le marcheur de l'un à l'autre. `CarteCreation` en fait les sols et les parois du jeu.
