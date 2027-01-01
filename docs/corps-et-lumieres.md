# Dépouilles, cimetière, lumières (lot 1 du 29/12)

Données : `donnees/p16_corps.json`, `donnees/p17_lumieres.json`. Tests : `tests/test_corps.gd`.

## Les morts
- Une bête ou un brigand tué **reste sur place** : 2 heures réelles pour une bête, **24 heures** pour un humain.
- **E sur une bête** : la dépecer (couteau ; sans couteau, moitié moins). Il reste un tas d'os.
- **E sur un humain** : le fouiller, ou l'enterrer sur place avec une pelle.
- **Fossoyeur** : on porte un corps jusqu'au **cimetière** (sur la carte) et on l'y enterre. Cela rapporte 10 bronze, du
  karma et de la réputation. La tombe porte son nom et reste 30 jours.

## Les lumières
- **Torche en main** (main gauche, **L** pour l'allumer ou l'éteindre) : 20 minutes ; la pluie et l'eau l'éteignent.
- **Lumières posées** : torche sur pied, lanterne, brasero, chandelier, bougeoir, lanterne murale. Elles s'allument seules
  à la tombée du jour, tant qu'il leur reste des nuits ; E pour les recharger.
- **Four à pain et fourneau** : ils brûlent du bois et servent à cuire.
- **Combien éclairent vraiment** (`scripts/client/flammes.gd`) : jusqu'à 40 à la fois sur ordinateur, 10 sur navigateur, parmi
  celles dont la clarté touche l'écran, les plus proches d'abord. S'il y en a davantage, les flammes voisines se partagent une
  lumière plus forte, et les plus lointaines gardent un halo au sol (`halos.gd`). Sous 45 images par seconde, le jeu en allume moins ;
  si cela n'aide pas, il les remet. **F3** montre le compte, dans le jeu et dans le mode créatif.
- Le moteur a ses propres limites, dans `project.godot` (`rendering/limits/opengl`) : 48 lumières par objet, 64 par image. Avant le
  31/12, il s'arrêtait à 8 par objet, donc 8 pour tout un plancher.
- **Ombres** (1er janvier) : en rendu avancé, les flammes les plus proches portent des ombres (4 en « Beau », 9 en « Très beau »), voir
  `docs/graphismes.md`.
