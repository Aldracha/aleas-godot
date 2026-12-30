# Arbres, plantes et rochers (30/12)

Tout vient du **Stylized Nature MegaKit [Standard]** de **Quaternius** (<https://quaternius.com>), 68 modèles en **CC0**
(domaine public). La licence est copiée dans `modeles/nature/LICENCE.txt`.

- `python3 -I outils/nature_quaternius.py "Stylized Nature MegaKit[Standard].zip"` écrit `modeles/nature/` : `pieces.gz` (les
  modèles, 2,4 Mo) et `matieres.webp` (écorces, feuilles, fleurs, roches, 0,9 Mo).
- `scripts/client/nature.gd` : un modèle, à une distance donnée (`Nature.maillage("Pine_1", 0)`), et **un seul matériau**
  (`nature.gdshader`) : vent, neige, couleurs d'automne, un vert un peu différent pour chaque arbre.
- `scripts/client/foret.gd` : les arbres, rochers et buissons **de la carte** (2 890). Mêmes places et mêmes règles qu'avant ;
  seul l'aspect change. Chaque plante passe d'une version à l'autre quand on s'approche.

| | De près | À mi-distance | Au loin |
|---|---|---|---|
| Arbre de la carte | jusqu'à 36 m, 1 550 à 3 360 triangles | jusqu'à 105 m, 390 à 960 | jusqu'à 460 m, 60 à 190 |
| Rocher | jusqu'à 50 m | jusqu'à 230 m | — |
| Buisson | jusqu'à 24 m | jusqu'à 230 m | — |

En pleine forêt : environ 320 000 triangles et 50 appels de dessin. Sur téléphone et dans un navigateur, les distances sont
réduites de 30 %.

**Saisons** : à l'automne chaque chêne prend sa couleur, du jaune au rouge ; l'hiver, ils sont nus et la neige se pose ; les pins
gardent leurs aiguilles et les buissons leurs feuilles.

**Mode créatif** : rayons « Arbres et buissons », « Plantes et champs », « Rochers et dalles ». Un clic pose une plante ; bouton
enfoncé, on sème. Les arbres existent aussi en roux, doré, rouge et en fleurs (`Nature.VARIANTES`).

Essais : `tests/test_nature.tscn`. Pour les voir côte à côte : `outils/vitrine/murs.tscn -- --jeu arbres` (ou `plantes`,
`niveaux`, avec `--saison hiver`).
