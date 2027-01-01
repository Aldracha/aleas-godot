# Crochetage (1er janvier)

Données : `donnees/p31_serrures.json`. Calcul commun au joueur et au serveur : `scripts/commun/serrures.gd`. Serveur :
`scripts/serveur/p31_crochetage.gd`. Écran : `scripts/client/crochetage.gd`. Tests : `tests/test_crochetage.gd`.

## Le jeu
On tire sur le pêne (la **tension**, de 1 à 5) et on cherche les chevilles à l'oreille et au doigt.

1. Sous tension, **une seule cheville résiste** : c'est elle qui coince. Les autres sont molles. Il faut la trouver.
2. On la lève doucement. Au bon endroit : un **déclic**, elle tient, et une autre se met à résister.
3. Trop haut, elle se bloque : on relâche un peu (clic droit) et on recommence celle-là.
4. Trop de tension : le crochet plie, puis casse. Pas assez : tout retombe.

Dans une même serrure, l'ordre est toujours le même : on peut l'apprendre. Deux serrures n'ont pas le même.

| Commande | |
|---|---|
| Souris | promener le crochet, lever une cheville |
| Clic gauche ou Espace | tirer sur le pêne |
| Molette | plus ou moins de tension |
| Clic droit | relâcher un peu |
| Échap | renoncer |

## Six serrures
Loquet (2 chevilles), bois (3), ferrée (4), fer (5), maître (6), trésor (7). En montant : chevilles plus lourdes, ressorts qui
les rabattent, **gorges** qui font un faux déclic, tension qui dérive. Le talent Maraudage, la dextérité et la perception
élargissent la marge et font mieux entendre.

Crochets : bois dur, fer, trousse de serrurier. Ils se fabriquent ; les serrures ferrées et au-delà aussi, et se posent sur une
porte à soi ou sur un coffre.

## Le bruit
Chaque geste a une **portée en mètres**, affichée à l'écran : quelques mètres pour un déclic, beaucoup plus pour une cheville qui
retombe ou un crochet qui casse. Qui est à portée et pas occupé ailleurs vient voir.

- **Ce qui couvre** : la pluie, l'orage, la cloche qui sonne. La nuit et la neige, au contraire, portent loin ou étouffent.
- Un garde alerté vient où il a entendu, cherche 25 s, et prend celui qu'il voit à l'ouvrage : crochet confisqué, amende, karma.
- **Les rayures** : une serrure crochetée, ou ratée, garde des traces. Son propriétaire les remarque.

## Ce qu'on peut ouvrir
Portes fermées à clé, coffres, et une serrure qu'on a dans son sac (« S'exercer dessus » : on apprend, sans risque, jusqu'au
niveau 20). **Les biens d'un joueur déconnecté ne se crochètent pas** (`proprietaire_absent` dans les données).

## Essayer
`/mj crochet 0` à `/mj crochet 5` ouvre une serrure d'essai de ce niveau.

## À décider
- Protéger les joueurs absents : oui pour l'instant.
- Amende : 25 bronze.
- Les modes d'implication (Flâneur, Initié, Engagé) ne limitent pas encore le vol.
