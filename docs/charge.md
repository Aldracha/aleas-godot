# Poids, sacs et transport (lot 5)

Données : `donnees/p11_charges.json`. Code : `scripts/serveur/p11_charge.gd`. Tests : `tests/test_charge.gd`.

## Porter
- Au départ : **les mains et les poches**, 15 kg, un peu plus avec la Force.
- **Ceinture à outils** (emplacement Ceinture) : +3 kg, et quatre outils ou armes s'y accrochent, donc ne pèsent plus.
- **Sacs** (emplacement Dos, un seul à la fois) : besace +10, sac de toile +20, sac de cuir +30, hotte d'osier +45.
- **Trop chargé** : on ralentit peu à peu (jusqu'à 40 % de la vitesse au double de sa capacité), on ne court plus au-delà
  de 1,4 fois, on ne prend plus rien à 3 fois. Rien n'est perdu ni bloqué net : c'est un choix, à discuter après essai.
- La charge s'affiche sous la bourse, et chaque ligne de l'inventaire donne son poids.

## Poser
- **Poser à terre** (Tab) : fait un ballot, que n'importe qui peut ramasser ; il disparaît vide, ou au bout de 30 minutes.
- **Contenances** : coffre 120 kg (le double dans un entrepôt), réserve 600 kg. Les réserves déjà trop pleines gardent tout.

## Rouler
| | Contenance | Vitesse à vide / pleine |
|---|---|---|
| Brouette | 80 kg | 90 % / 65 % |
| Charrette à bras | 220 kg | 75 % / 45 % |

- Se montent partout (B), sans parcelle. E : prendre les poignées, charger ou décharger ; E à nouveau : lâcher.
- Elles ne montent pas les marches et restent au bord de l'eau profonde. Emmener celle d'un autre est un vol.
- Les attelages (carriole, bœuf, âne, cheval) sont dans `docs/elevage.md`.

## Blocage (29/12)
Au-delà de sa capacité on ralentit ; à partir d'**une fois et demie**, on ne peut plus avancer du tout, ni ramasser, acheter ou recevoir
quoi que ce soit. Réglages : `donnees/p11_charges.json` (`max_fois`, `vitesse_mini`, `course_jusqu_a`).
