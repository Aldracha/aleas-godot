# La capitale fortifiée (branche `annexe-noel`, nuit du 24 au 25 décembre 2026)

> **Depuis le 29/12, la ville du jeu est celle de la carte « val »** (`docs/carte-val.md`) : deux portes, 76 bâtiments le long de vraies rues.
> Cette page décrit l'ancienne, encore utilisée par les tests, et les règles des remparts, qui n'ont pas changé.

Le village de quelques huttes est devenu une **petite ville médiévale fortifiée**, au même endroit (centre 205, 250).

## Ce qu'il y a

- **Enceinte** à 12 côtés, de 44 m de rayon : murs de pierre appareillée (2,4 m d'épaisseur, de 5 à 6 m de haut selon le
  terrain), **une tour à chaque angle**, **deux tours coiffées d'un toit** de part et d'autre de la **porte** (à l'est,
  vers le gué), avec voûte, herse relevée et bannières rouges à la tour blanche.
- **Chemin de ronde** crénelé, à 10,66 m : on y monte par **deux escaliers de pierre** adossés au mur, côté ville
  (au sud-ouest et au nord-ouest). On marche sur le mur et sur le haut des tours ; le parapet et le bord intérieur
  retiennent (pas de chute).
- **28 bâtiments** posés par le serveur : maisons à colombage, maisons de briques, maisons bourgeoises (pierre de taille
  et colombage), deux tavernes (« Au Sanglier d'Or », « La Chope Fêlée »), une chapelle, trois corps de garde, des
  échoppes et des granges. Ils sont **bâtis avec les mêmes modules que ceux des joueurs** (on peut y entrer par la
  porte, monter à l'étage par l'escalier). Ils n'appartiennent à personne et ne se modifient pas.
- **Place pavée** autour du feu et **rue pavée** jusqu'à la porte. Le Veilleur, Berthe, l'intendant, les maîtres, la
  table d'architecte et l'autel n'ont pas bougé.
- **Gardes** (6) : deux à la porte, deux en ronde sur le chemin de ronde (d'une tour à l'autre), deux dans les rues. On
  peut leur parler (E). Tant qu'on ne s'est pas présenté, on voit « Garde de la ville ». Ils courent sus aux brigands
  qui approchent de la ville.

## Règles

- Les remparts arrêtent (comme les murs des bâtiments) ; seule la porte laisse passer. Les villageois et les robots
  passent par la porte (leur chemin en tient compte).
- Pas de construction de joueur à moins de 10 m des remparts (4 m pour un feu, un abri, un champ).
- Les arbres et rochers qui gênaient (murs, maisons, escaliers, abords de la porte) ont été retirés du monde, à
  l'identique sur le serveur et sur le client.
- Les bâtiments de la ville **ne sont pas sauvegardés** : le serveur les repose à chaque démarrage (on peut donc
  modifier la ville en régénérant le fichier, sans toucher aux sauvegardes).

## Modifier la ville

Tout part de `outils/generer_capitale.py`, qui écrit `donnees/capitale.json` :
- rayon, nombre de côtés, épaisseur, hauteur (le sommet du chemin de ronde est calculé : point le plus haut du pied du
  mur + 5 m), largeur de la porte, angle des escaliers ;
- les bâtiments : deux couronnes autour de la place, placées et **vérifiées automatiquement** (dans l'enceinte, rues de
  3 m entre deux maisons, loin des PNJ, de l'autel, des escaliers et de la rue de la porte, terrain pas trop en pente) ;
  la chapelle et un corps de garde sont placés à la main (`speciaux`) ;
- les gardes (noms, postes) et leurs rondes.

Les plans des bâtiments de ville sont dans `outils/generer_plans.py` (`plans_ville()`), avec l'attribut `"ville": true`
(ils n'apparaissent pas dans la liste des plans des joueurs).

Code : `scripts/commun/capitale.gd` (géométrie commune serveur/client : murs, chemin de ronde, escaliers, porte, arbres
retirés, bâtiments), `scripts/client/formes_capitale.gd` (modèles : appareillage, créneaux, tours, porte, place),
`scripts/serveur/p7_gardes.gd` (gardes). Tests : `tests/test_capitale.gd`.

## À voir avec Arthy (lore)

Le nom de la ville, son blason (pour l'instant : rouge à la tour blanche), les noms des gardes et des tavernes, et ce
qu'on raconte dans les tavernes.
