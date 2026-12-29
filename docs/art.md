# Tableaux, tapis, bas-reliefs (lot 7 du 29/12)

On les dessine **point par point**, dans le jeu. Données : `donnees/p23_art.json` (généré par `outils/generer_art.py`). Tests :
`tests/test_art.gd`.

## Formats et niveaux (proposition, à ajuster ensemble)
| Niveau | Tableau (illustration, au chevalet) | Tapis (tissage, au métier) | Bas-relief (sculpture, au billot) |
|---|---|---|---|
| 0 | 20 × 30 | 20 × 30 | 20 × 30, 2 crans |
| 10 à 20 | 32 × 48 | 30 × 50 | 32 × 48, 3 crans |
| 25 à 30 | 48 × 72 | 40 × 70 | 4 crans |
| 40 à 50 | 64 × 96 | 60 × 90 | 48 × 72, **percer** |
| 60 à 80 | 90 × 135, puis **120 × 200** | 80 × 120 | 60 × 90 |

Sans le talent, on plafonne au niveau 9 : le petit format s'essaie, les autres se méritent.

## En jeu
1. Fabriquer une toile, un tapis ou une plaque au bon poste (F, ou E sur le chevalet).
2. **Peindre…** depuis le sac ou le chevalet. Crayon, gomme, remplissage, ligne, rectangle, ovale, pipette, quatre tailles de trait,
   symétries, annuler. Une toile vierge se tourne en paysage.
3. **Enregistrer** coûte des **pots de couleurs** (1 pour 800 points changés) et fait progresser. S'il en manque, le dessin reste sur
   la machine.
4. **Signer** avec un titre : on n'y touche plus. L'œuvre se donne, se vend au comptoir, s'expose sur un chevalet, s'accroche au mur.

Un tapis se pose au sol ou s'accroche comme une tapisserie. Un bas-relief est vraiment creusé ; percé, on voit au travers.

## Palette (Arthy)
Trente-deux couleurs, dont dix dès le début. Elles se changent dans `outils/generer_art.py` (nom, teinte, niveau). Une fois que des
œuvres existent, **ajouter à la fin** sans changer l'ordre.

## Code
`scripts/commun/oeuvres.gd` (format et règles), `scripts/serveur/p23_art.gd`, `scripts/client/atelier_art.gd` (l'éditeur),
`oeuvres_visuel.gd` (images et relief), `scripts/commun/accroche.gd` (se plaquer sur un mur plein, sans dépasser sur une fenêtre).
Un exemplaire ne porte qu'un numéro ; le dessin ne voyage que vers ceux qui le regardent.
