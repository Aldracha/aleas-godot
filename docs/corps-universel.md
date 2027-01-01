# Le corps universel (29/12, soir)

Le corps des personnages vient maintenant de **Quaternius** : **Universal Base Characters** (corps, visages, 5 coiffures, une
barbe) et **Modular Character Outfits - Fantasy** (tenues du paysan et du rôdeur), versions gratuites [Standard]. Les deux sont
en **CC0** (licence lue dans chaque archive) : on peut les modifier, les mettre sur GitHub et vendre le jeu.

Il garde tout ce qu'on avait : 21 curseurs, 12 visages de départ, 13 coiffures, 7 barbes, marques, maigre et fort, rides, cheveux
gris, calvitie, 15 vêtements, teintures. **Les codes d'apparence ne changent pas** : chaque personnage garde le sien.

L'accueil laisse choisir entre « Corps d'Aléas » (celui-ci), « Premier corps » (celui de ce midi), « Pack acheté », « Modelé » et
« En blocs », pour comparer.

## Deux bâtis d'homme (1er janvier)
Le corps d'homme gratuit du pack s'appelle « Superhero » : 57 cm d'épaules pour 1,82 m. Il a été ramené à 52 cm, et deux bâtis se
choisissent à la création (page « Général ») : **Solide** (52 cm) et **Élancé** (49 cm). Ce sont des positions toutes faites des
curseurs « Carrure » et « Muscles », qui restent libres : au maximum, ils redonnent la carrure du pack. Les habitants ont l'un ou l'autre.
Réglages : `batis`, dans `donnees/p25_corps.json`. Les femmes n'ont pas changé. Le fichier Blender garde les corps du pack : pour y voir
l'homme du jeu, mettre la clé de forme « carrure » en moins à 0,5 et « muscles » en moins à 0,4.

## D'où vient chaque pièce

| Du pack | À nous, retaillé sur le nouveau corps |
|---|---|
| corps, visage, yeux, sourcils fins et épais | sourcils courts et arqués |
| coiffures : courts, ras, carré, chignon ; barbe pleine | les autres coiffures et barbes |
| tunique de toile, braies, bottes | robe, tablier, gambison, tabard sur maille |
| pourpoint, tenue du Veilleur, capuches, ceinture à boucles | chaperon, coiffe, sabots, ceinture simple |

**Comment nos pièces ont été reprises.** `outils/corps_universel/recaler.py` pose notre premier corps sur le nouveau : os par
os, puis par des repères (yeux, nez, bouche, oreilles), puis jusqu'à toucher la peau (1 mm d'écart en moyenne). Tout ce qui avait
été fait sur l'un (réglages, morphologies, habits, coiffures) passe alors sur l'autre.

## Refaire ou agrandir

```
UBC="…/Universal Base Characters[Standard]" MCO="…/Modular Character Outfits - Fantasy[Standard]" python3 outils/corps_universel/exporter.py
```

(depuis `outils/corps_universel/` ; `pip install numpy scipy numba pillow meshoptimizer` ; 40 secondes)

- **Une tenue de plus** : une ligne dans `KIT` (`exporter.py`), ses couleurs dans `universel.couleurs` de `donnees/p25_corps.json`,
  et l'objet du jeu dans `donnees/p14_apparence.json`.
- **Une coiffure de plus** : une ligne près de « Hair_SimpleParted », et son nom **à la fin** de `coiffures`.
- **Un corps de plus** (versions complètes : Regular, Teen) : `Recalage` accepte n'importe quel corps du même squelette ; il
  faudra une valeur de plus dans le code d'apparence.

## Dans Blender
`python3 outils/corps_universel/vers_blender.py sortie.blend` écrit les corps du jeu dans un fichier Blender : homme et femme, squelette,
48 clés de forme, coiffures, barbes, vêtements, images comprises. Le pack d'origine ne contient pas de `.blend`. Une coiffure ou un habit
nouveau se fait comme un objet à part ; les points des corps se déplacent, mais ne s'ajoutent ni ne s'enlèvent.

## Dans le code

| Fichier | Rôle |
|---|---|
| `scripts/client/corps_universel.gd` | lit `corps.gz`, compose les formes et les couleurs (sur un autre fil) |
| `personnages/corps_universel/corps.gdshader` | 16 matières en un seul matériau ; la teinture ne touche que l'étoffe |
| `scripts/client/corps_aleas.gd` | aiguille vers ce corps ou vers le premier (`CorpsAleas.universel`) |
| `donnees/p25_corps.json`, `universel` | quelle forme prend chaque objet, ses couleurs, ce que la teinture change |

Un personnage habillé : 10 000 à 17 000 triangles de près, trois fois moins à quelques mètres, dix fois moins au loin ; deux
appels de dessin ; composé en une vingtaine de millisecondes, sur un autre fil. 7,4 Mo dans le jeu, 45 Mo de mémoire graphique.

Contrôle : `tests/test_corps_aleas.gd` (les deux corps). Images : vitrine, `--jeu garde_robe`, `visages`, `silhouettes`.

## Les animations

**Universal Animation Library** 1 et 2 (Quaternius, CC0 ; versions gratuites) partagent ce squelette : elles se jouent sans
transposition. `outils/corps_universel/animations.py` en écrit 30 dans `gestes.gz` (0,24 Mo) ; `scripts/client/clips.gd` choisit
laquelle jouer.

| Jouées en ce moment | Nos poses, gardées |
|---|---|
| repos, parler, bras croisés, marche, course, fuite, saut, nage, danse, assis sur un siège, torche levée, abattre un arbre, coup de poing, coup d'arme | s'asseoir par terre, s'allonger, genou à terre, saluer, s'incliner, montrer, cheval, pêche, rame, arc, et les travaux qui ont leurs accessoires (scie, rabot, taille de pierre, semis…) |

- **La cadence suit le chemin parcouru** : marche et trot se mélangent selon la vitesse réelle, le pied posé ne glisse plus
  (`Clips.allure`). La marche du jeu est rapide (3,4 m/s) : c'est un pas pressé, mêlé d'un tiers de trot.
- D'un mouvement à l'autre, un fondu de 0,22 s.
- La hache touche le bois au moment où on l'entend.
- 30 millionièmes de seconde par personnage et par image.
- Le premier corps, qui n'a pas ce squelette, garde toutes nos poses.

Déjà dans le fichier, pas encore branchées : porter une charge, avancer accroupi, pousser, ramasser, ouvrir un coffre, réparer à
genoux, encaisser un coup, mourir, parer, dire oui, dire non.
