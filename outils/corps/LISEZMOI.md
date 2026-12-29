# Fabrique des personnages

`personnages/corps/corps.gz` (formes, squelette, réglages) et les deux images de `personnages/corps/` sortent d'ici.

```
git clone --depth 1 https://github.com/makehumancommunity/makehuman ~/makehuman     # données CC0 : corps, cibles, poids
pip install numpy scipy numba pillow
MAKEHUMAN=~/makehuman python3 exporter.py ../../personnages/corps/corps.gz           # 35 secondes
python3 textures.py ../../personnages/corps                                          # marques du visage, grain des matières
```

| Fichier | Rôle |
|---|---|
| `mh.py` | lit le maillage de base, les cibles de morphologie et les poids d'os (assets MakeHuman, CC0) |
| `base.py` | les deux corps au style du jeu, le squelette réduit à 28 os |
| `pieces.py` | corps allégé, zones (lèvres, joues, barbe, crâne), yeux, sourcils |
| `habits.py` | outils de couture : patrons, coupe nette, lissage, ourlets, jupes, ceintures |
| `tenues.py` | chaque vêtement du jeu ; calcule aussi ce qu'il recouvre |
| `poils.py` | coiffures et barbes : une calotte et des mèches qui poussent |
| `exporter.py` | réglages du visage et de la silhouette, écriture du fichier |

**Ajouter un vêtement** : une ligne dans `garde_robe()` (`tenues.py`), au nom de l'objet ; ses couleurs dans
`donnees/p25_corps.json` ; son rang dans `vetements` de `donnees/p14_apparence.json` (toujours à la fin).
**Ajouter une coiffure** : `R[13] = …` dans `coiffures()` (`poils.py`), et son nom à la fin de `coiffures`.
