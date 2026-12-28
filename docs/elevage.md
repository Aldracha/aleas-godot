# Élevage, montures et attelages (lot 7)

Données : `donnees/p13_elevage.json`, **généré par `outils/generer_elevage.py`** (prix, durées, nourriture, produits).
Code : `scripts/serveur/p13_elevage.gd`. Tests : `tests/test_elevage.gd`. Durées en jours de jeu (1 jour = 20 minutes réelles).

## Commencer
1. Bâtir un **enclos** (8 places) ou un **poulailler** (volailles et lapins) sur sa parcelle (B).
2. Acheter une bête à **Odile l'éleveuse**, dans la capitale, près de la grange. Elle te suit (trois à la fois au plus).
3. La mener à l'enclos, puis E sur l'enclos : « Y mettre… ». Remplir la **mangeoire** (même menu).

## Les bêtes
| Bête | Prix | Places | Donne |
|---|---|---|---|
| Cheval | 400 | 3 | se monte (vitesse × 1,75), tire |
| Âne | 160 | 2 | se monte (× 1,3), tire |
| Bœuf | 260 | 3 | tire |
| Vache, chèvre | 220, 90 | 3, 1 | lait chaque jour (il faut un seau) |
| Mouton | 80 | 1 | laine tous les 8 jours (il faut un couteau) |
| Cochon | 90 | 2 | viande, grandes portées |
| Poule, canard | 14, 16 | 0,4 | œufs |
| Oie | 28 | 0,5 | plumes, donne l'alerte |
| Dindon, lapin | 30, 12 | 0,6 et 0,3 | viande, plumes ou fourrure |
| Chien | 60 | — | suit, aboie quand un loup ou un brigand approche |
| Chat | 25 | — | compagnon |

- **Nourriture** : chaque jour, une ration prise dans la mangeoire. À la belle saison, les bêtes d'herbe se débrouillent,
  mais sont mieux nourries avec du fourrage. **Aucune ne meurt de faim** : le serveur tourne jour et nuit, on ne perd pas son
  troupeau pour une nuit de sommeil. Affamée, une bête ne grandit plus, ne donne plus rien et n'a pas de petits.
- **Naissances** : une femelle et un mâle adultes, bien nourris, à moins de 12 m, avec de la place dans l'enclos.
- **Soins** (E sur la bête) : traire, tondre, ramasser, caresser, nourrir à la main, mener, renommer, abattre.
- 24 bêtes par joueur au plus (réglage `max_par_joueur`).

## Monter et atteler
- « Monter en selle » : cheval et âne adultes. C'est la bête qui se fatigue, pas toi. E ou Espace pour descendre.
- **Carriole** (500 kg) : il faut une bête de trait qui te suit ; E sur la carriole l'attelle. La **charrette à bras** va plus
  vite avec une bête devant.

## Nouveaux produits
Lait, fromage, œufs, omelette, laine (3 laines font une toile), plumes (flèches empennées : 10 au lieu de 6).
