# La carte « val » (lot 5 du 29/12)

Un kilomètre de côté (l'ancienne vallée en faisait un demi). Tout sort de **`outils/generer_val.py`** : relief, sols, routes,
ville, grottes, bêtes, ressources, parcelles. Modifier le script puis le relancer ; `outils/apercu_val.png` et
`outils/apercu_ville.png` montrent le résultat sans lancer le jeu. Tests : `tests/test_carte.gd`.

## Le pays
- À l'ouest les **Monts de Fer**, au nord-ouest le **Pic d'Argent**, à l'est les **Falaises Vertes**, au sud un lac ; une rivière,
  deux gués et un pont. Quatre grottes à minerais (`docs/mines.md`).
- 141 bêtes sur 86 territoires, trois camps de brigands. Une bête à plus de 130 m de tout joueur dort : elle ne coûte rien au serveur.

## La ville
- Deux portes : **Porte du Pont** (est) et **Porte de la Mine** (ouest), reliées par la Grande Rue ; une rue qui fait le tour, des
  venelles vers la place. **76 bâtiments** posés le long des rues, à leur propre angle, chacun sur sa parcelle.
- La place avec sa **halle du marché** et son puits, la chapelle et son **clocher** (c'est lui qui sonne), la taverne, la prévôté.
- La **halle des ateliers** : établi, billot, métier à tisser, table d'architecte, chevalet, forge, bas fourneau et meule à charbon,
  à la disposition de tous.
- Les quatre escaliers **longent le rempart** et arrivent sur un palier.
- Faubourgs : 37 terrains à vendre des deux côtés de la rivière et sur la route de la mine.

## Changer de carte
`--carte vallee` lance l'ancienne. Une sauvegarde faite sur une autre carte **déménage** au premier démarrage
(`scripts/serveur/p22_demenagement.gd`) : l'ancien fichier est copié à côté (`monde_local.vallee.json`) ; les personnages gardent sac,
bourse, talents et lettres et arrivent sur la place ; terres et bâtiments sont remboursés ; le contenu des coffres et les meubles
attendent en consigne chez le greffier ; les bêtes de ferme suivent leur maître.

## Dans les rues
Les maisons se serrent : la caméra se relève pour voir par-dessus les toits, puis se rapproche si cela ne suffit pas
(`Jeu._degager_vue`). Au-delà de 48 m, murs et toits se dessinent sans leurs reliefs (`MondeVisuel._alleger`).
