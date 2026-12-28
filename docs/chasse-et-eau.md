# Chasse, pêche, eau et chutes (lot 6)

Données : `donnees/p12_chasse.json`. Code : `scripts/serveur/p12_chasse.gd` (arc, pièges), `p12_eau.gd` (nage, barque,
pêche, saut). Tests : `tests/test_chasse.gd`.

## Animaux
- **Modèles refaits** : `scripts/client/bete.gd`, d'après les proportions de `outils/formes_betes.py` (corps, cou, tête, museau,
  oreilles, queue, pattes en deux parties). Pour corriger une allure : changer les chiffres, relancer
  `outils/generer_faune.py`, puis regarder avec la vitrine (`--jeu betes --liste cerf,loup --allure 0|1|2`).
- Nouvelles espèces : lièvre, belette, blaireau (la nuit), rat, raton laveur (la nuit, près de l'eau).
- **Discrétion** : le gibier te repère de plus loin quand tu cours, de bien moins loin quand tu ne bouges pas.

## Arc
- Arc de chasse et arc long (établi), flèches (6 par fabrication). Arc équipé : **maintenir le clic gauche** pour bander
  (1 seconde environ), **relâcher** pour tirer. Le réticule se resserre avec la tension.
- La flèche tombe avec la distance, s'arrête dans un arbre, un mur, le sol. Elle se reprend (E), deux fois sur trois.
- Un animal qui ne t'a pas vu prend 50 % de dégâts en plus. On ne peut pas tirer sur un joueur.
- Sans arc, le clic gauche frappe ce qu'on a devant soi (comme E).

## Pièges
Collet (lapin, lièvre, belette, rat) et piège à trappe (renard, blaireau, raton, lièvre, lapin). Ils se posent hors des
parcelles. Il faut un **appât** (légumes pour l'un, viande ou poisson pour l'autre), puis **s'éloigner**.

## Eau
- **Nager** dès 1,15 m de fond, si l'on n'est pas trop chargé. Cela essouffle ; à bout de souffle, on se noie peu à peu.
  On en sort trempé : plus froid pendant 90 secondes, sauf près d'un feu.
- **Barque** (B, face à l'eau) : E pour monter, ramer avec les touches de marche, E pour débarquer près de la rive,
  Espace pour sauter à l'eau. Elle porte 150 kg. Pour l'instant, une seule personne.
- **Pêche** : canne en main, face à l'eau, E pour lancer ; quand le bouchon plonge (« Ça mord ! »), E tout de suite. Truite en
  rivière, carpe et brochet dans le lac ; ça mord mieux à l'aube et au crépuscule.

## Sauter et tomber
- **Espace** : sauter. Au bord d'un étage ou du chemin de ronde, on saute dans le vide.
- Sans mal jusqu'à 2,6 m, puis environ 11 points de vie par mètre ; au-delà de 4,5 m, on boite 3 minutes. L'eau amortit.

## Cultures
Seigle, lin, chou et navet ont leur propre plante à chaque stade : graines, levée, jeune plant, mûr (lin en fleur).
