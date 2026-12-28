# Animations : squelette, postures, gestes (lot 2)

Tout est calculé par le code, sans fichier d'animation : une pose est un tableau de 11 angles, et le personnage glisse
d'une pose à l'autre. Tests : `tests/test_animations.gd`. Planches : `outils/vitrine` avec `--jeu poses`, `gestes` ou `details`.

## Où c'est
| Fichier | Rôle |
|---|---|
| `scripts/commun/gestes.gd` | Liste des états et des gestes, durées, codage réseau (partagé client et serveur) |
| `scripts/client/poses.gd` | La pose de chaque état et de chaque geste : c'est ici qu'on corrige une allure |
| `scripts/client/accessoires.gd` | Ce qui apparaît pendant un geste : bloc de pierre, bûche, rabot, seau, gouttes, graines… |
| `scripts/client/personnage.gd` | Le corps (bras et jambes en deux parties), le passage d'une pose à l'autre |

## Postures
- **S'allonger passe toujours par assis**, et se relever aussi : debout → assis → allongé → assis → debout.
- On ne marche pas assis ou allongé : une touche de déplacement demande d'abord à se relever.
- **Bras croisés et mains jointes se gardent en marchant** (haut du corps séparé des jambes).
- **Fuite** : courir dans les 8 secondes après avoir été attaqué donne une course affolée, bras levés.
- Prier met à genoux, mains jointes.

## Gestes de travail
Hache, pioche, taille de pierre (burin et maillet), scie, rabot, marteau, arrosage, semis, récolte à la faucille,
tissage, cuisine, creuser, boire, manger, ramasser, caresser, traire, tirer à l'arc. Chaque geste vient de la recette, du
module de chantier ou de la ressource (`Gestes.de_recette`, `de_module`, `de_ressource`).

## Ajouter un geste
1. L'ajouter **à la fin** de `Gestes.LISTE` (l'ordre est envoyé sur le réseau) et dans `DUREES`.
2. Écrire sa pose dans `Poses`, et son accessoire éventuel dans `Accessoires`.
3. Le regarder : `--jeu gestes` dans la vitrine.
