# Retours de test du 28 décembre 2026 — lot 1 (corrections et réglages)

Plan complet des retours (lots 1 à 8) : document du Project « aleas-retours-tests-28-12 ». Tests : `tests/test_retours.gd`.

## Caméra et souris
- **Première personne imposée** aux joueurs (le serveur l'impose par défaut ; `--vue-libre` rend la 3e personne à tous).
  Le MJ (rôle « mj ») garde V pour la 3e personne.
- **La souris tourne la tête sans clic**, comme dans un FPS. Elle est libérée dès qu'un menu, le chat, un dialogue, la
  carte ou la roue des émotes est ouvert, et tant qu'on tient **Alt**.
- **La molette ne zoome plus quand un menu est ouvert** : elle ne sert qu'au menu.
- Les yeux suivent la posture : plus bas assis, à la tête allongé.

## Bâtiments et meubles
- L'invite « [E] » d'un bâtiment n'apparaît plus partout à l'intérieur : seulement **à la porte**, de ses propres
  bâtiments et de ceux de la ville. Les meubles passent avant (coffre ouvrable à 2 m).
- **Meubles à l'étage** : ils se posent sur le plancher de l'étage où l'on est (et se cachent avec l'étage en 3e personne).
  Une boîte aux lettres reste dehors, au rez-de-chaussée.
- **Lit** : on s'allonge dedans, la tête sur l'oreiller.
- **Meubles fixés** : pendant 3 minutes après la pose (`village.meuble_reglage_s`), on reprend un meuble librement pour
  l'ajuster. Ensuite, le démonter l'**abîme** : il faut le réparer (sac, « Réparer », au poste de sa recette, pour une
  part des matériaux) avant de le reposer.

## Monde
- **Chemin de ronde** : le parapet des tours est ouvert là où arrive le mur ; le parapet du mur s'arrête aux tours.
- **Feux de camp** : les robots de démonstration en posaient un dès qu'il n'y en avait pas à 40 m (d'où les feux
  partout). Chaque robot n'en pose plus qu'un. Et les feux brûlent un temps (`regles.feu`) : 20 minutes au départ,
  +10 minutes par bois (E sur le feu, au plus 1 h d'avance) ; éteint, il ne chauffe plus et ne sert plus à cuisiner ;
  on le rallume avec 2 bois, ou on le disperse ; les cendres disparaissent au bout de 30 minutes. Les feux déjà posés
  dans les sauvegardes s'éteignent d'eux-mêmes.
- **Chantiers** : durées divisées par environ 6 (`facteur_duree` 4 → 0,7) : remise ~2 h réelles, cabane ~4 h, grenier
  ~6 h, maison à étage ~12 h, pour un ouvrier seul.

## Mode MJ
- **Tab** complète les commandes et leurs arguments (chat et panneau F10).
- **`/mj attaque [nombre]`** : une bande de brigands attaque la capitale par la porte ; `/mj attaque fin` pour l'arrêter.

## Émotes
- Saluer et danser ne passent plus à travers la tête (bras écartés vers l'extérieur) ; en dansant, les jambes se lèvent
  à tour de rôle et le corps sautille, au lieu de glisser. Le reste (genoux, coudes, transitions, postures) est le lot 2.
