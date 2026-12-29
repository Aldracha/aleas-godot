# Mobilier et décor (lot 8 du 29/12)

Vingt-sept meubles, plus les quatre anciens redessinés dans le même style. Données : `donnees/p24_meubles.json` (généré par
`outils/generer_meubles.py`). Modèles : `scripts/client/formes_meubles.gd`. Tests : `tests/test_meubles.gd`.
Voir tout d'un coup : `godot --rendering-method gl_compatibility res://outils/vitrine/vitrine.tscn -- --jeu meubles --sortie f.png`.

| Usage | Meubles |
|---|---|
| S'asseoir | chaise, banc (deux places), fauteuil |
| Ranger | armoire 140 kg, commode 80, tonneau 70, étagère 60, caisse 50, panier 18, étagère murale 15 |
| Dormir | lit de bois, grand lit |
| Éclairer | chandelier, bougeoir, lanterne murale |
| Décorer | grande table, guéridon, berceau, paravent, pot de fleurs, jardinière, livres, tonnelet, râtelier, portemanteau, miroir, écu |

- Un meuble se pose chez soi. Banc, tonneau, caisse, tonnelet, pot et jardinière se posent aussi **dehors**, sur sa parcelle.
- **Accrocher au mur** : on vise le mur, A/R ou la molette règle la hauteur.
- Tout est fait maison : les packs Fab interdits à l'IA n'ont été ni ouverts ni regardés.

## Murs et toits
Appareil de pierres inégales, linteaux et jambages clairs, trois dessins de pans de bois qui alternent, abouts de solives, volets de
planches, rangs de tuiles et de bardeaux qui se recouvrent, bouts de chevrons (`scripts/client/formes_batiments.gd`).
