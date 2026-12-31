# Kits de Quaternius : la ville habillée

La ville (maisons, halles, remparts, porte, clocher, rues, étals, tonneaux, charrettes) prend ses pièces et ses matières
dans deux kits de **Quaternius** (<https://quaternius.com>), tous deux en **CC0** (domaine public : on peut les modifier, les
redistribuer et les vendre dans un jeu, sans obligation de citer) :

| Kit | Ce qu'on en prend |
|---|---|
| Medieval Village MegaKit [Standard] | murs, portes, fenêtres, volets, colombages, toits, cheminées, vigne, matières |
| Fantasy Props MegaKit [Standard] | étals, tonneaux, caisses, sacs, chaudrons, lanternes, bannières, légumes |

La licence a été lue dans chaque archive le 29/12/2026.

## Comment c'est fait

- `outils/kits_quaternius.py "<Village>.zip" "<Props>.zip"` lit les archives et écrit `modeles/kits/` : `pieces.gz`
  (269 pièces, 3,1 Mo ; toutes celles du Medieval Village MegaKit), `matieres.webp` (16 matières de 1024 px) et `reliefs.webp`. Les archives ne sont pas dans le dépôt.
- `scripts/client/kits.gd` : pièces, matériau unique (`kits.gdshader`), et `Kits.Assemblage`, qui soude des pièces en **une
  seule surface**. Une maison entière = un seul appel de dessin (plus ses vitres et ses battants).
- `scripts/client/habit_ville.gd` : habille les modules d'un plan (`mur_*`, `toit_*`, portes, planchers…). **Les plans, les
  murs qui arrêtent le pas, les portes, les parcelles et les prix ne changent pas** : seul l'aspect change. De loin (48 m),
  une version à très peu de triangles prend le relais.
- `scripts/commun/decor_ville.gd` : objets des rues, étals de la halle, réserves dans les cours. Le serveur et les joueurs en
  tirent la même liste ; étals, charrettes et réserves arrêtent le pas.
- `Kits.habille(mesh, cle)` donne les matières des kits à un modèle simple du jeu (forge, établi, autel, remparts…).

Pour voir tous les plans côte à côte : scène `outils/vitrine/ville.tscn`.

## Où ça s'applique

Pour l'instant **la ville seulement** (`HabitVille.pour`). Les maisons que bâtissent les joueurs gardent leurs modèles.

## Poids

2 textures de 16 couches, compressées pour la carte graphique (environ 14 Mo de mémoire). Pour la version web, le fichier à
télécharger grossit d'autant dans deux formats (ordinateurs et téléphones) : à peser avant la prochaine publication.
