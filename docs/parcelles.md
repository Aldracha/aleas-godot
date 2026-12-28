# Parcelles et propriété (lot 8)

Document de conception : « Aléas — Parcelles et propriété » (décisions de Cédric et Arthy, 28/12/2026).
Tests : `tests/test_parcelles.gd`. Données : `donnees/p10_parcelles.json`, **généré par `outils/generer_parcelles.py`**
(y changer les prix, les tailles et les taxes, puis relancer le script ; `--image f.png` dessine les lots).

## En jeu
- **On ne bâtit que sur sa parcelle** : achetée, louée, reçue, ou sur laquelle on a le droit de bâtir. Exceptions : un feu
  de camp, et un abri de fortune, sur un terrain qui n'est à personne ; cet abri s'effondre au bout de 3 jours réels, sauf si
  on le consolide (E, 3 bois).
- **Trouver un terrain** : les panneaux « À vendre » en ville (hors des murs, bornes et panneaux ne se voient qu'avec **P**), le prévôt (Maître Anselme, près de la place), ou le
  **registre** posé sur son lutrin à côté de lui, qu'on consulte mais qu'on ne peut pas prendre.
- **P** montre les limites : vert à toi, bleu quand tu y as des droits, jaune à vendre, rouge à quelqu'un, gris à la ville.
  Les cartes (M) ont les mêmes couleurs.
- **Acheter ou louer** : au prévôt, ou devant le panneau. E sur une borne ou à la porte de son bâtiment : sa parcelle.

## Argent
| Quoi | Réglage (`reglages`) | Valeur de départ |
|---|---|---|
| Prix du terrain | `ville`, `faubourg`, `campagne` → `prix_m2` | 8, 3 et 1 bronze le m² |
| Rive ou forte pente | `bonus_eau`, `malus_pente` | +25 %, −25 % |
| Bâtiment de ville | `facteur_batiment` | prix des matériaux × 1,5 |
| Loyer, par saison (14 jours réels) | `loyer` | 5 % du prix |
| Impôt, par saison | `impot` + `usages.*.taxe_m2` | 1 % du prix, plus la taxe d'usage |
| Saisie | `saisons_impayees_max` | à la 2e saison impayée |
| Vente entre joueurs | `taxe_vente` | 5 % à la ville |
| Rachat par la ville | `rachat_ville` | 50 % du prix, si la caisse le permet |

Loyers et impôts sont pris dans la bourse au changement de saison, même si le joueur est absent. Premier impayé : une lettre
du prévôt. Au deuxième : la ville reprend la parcelle **et le bâtiment** ; le contenu des coffres attend en consigne.

## Bâtiments
- **Les maisons de la capitale s'achètent**, sauf les tavernes, la chapelle, les postes de garde, la maison du prévôt et
  **5 % gardés pour les PNJ** (`part_pnj`, 2 maisons sur 28).
- **Usage de chaque étage**, choisi par le propriétaire au menu de la porte (E) :

| Usage | Taille minimale | Taxe par m² et par saison | Effet |
|---|---|---|---|
| Habitation | 9 m² | 0,10 | loger des villageois |
| Échoppe | 8 m² | 0,30 | y poser un comptoir ; une enseigne apparaît |
| Atelier | 12 m² | 0,20 | meilleure qualité des objets fabriqués |
| Entrepôt | 8 m² | 0,15 | coffres deux fois plus grands |

- **Comptoir** (établi) : on y met sa marchandise avec son prix ; elle se vend même quand on n'est pas là.
- **Clés** : chaque étage se ferme à clé ; on peut donner une clé. On peut toujours sortir.
- **Étages à louer** : le propriétaire fixe le loyer, l'occupant est maître de sa porte ; congé à la fin de la saison payée.
- Un établi, un billot ou un métier à tisser se pose aussi **dans** son bâtiment.

## Prévôt et MJ
- `/mj prevot <nom>` confie la charge à un joueur (`/mj prevot aucun` la retire). Il reçoit la **chaîne d'arpenteur** et son
  **registre personnel** (dettes, caisse, et ses notes). L'élection viendra plus tard.
- **Arpenter** (inventaire, chaîne d'arpenteur) : tracer, redessiner, diviser, réunir, effacer. Une parcelle vendue ne se
  redessine qu'avec l'accord de son propriétaire, qui doit être connecté.
- Prix d'un terrain libre : de −20 % à +50 % pour un joueur prévôt ; libre pour un MJ.
- `/mj parcelle`, `/mj parcelle donner <id> <nom>`, `/mj parcelle liberer <id>`, et `/mj impots` (rôle test) pour passer une
  saison d'impôts sans attendre.

## Constructions d'avant
Au premier démarrage, chaque construction d'un joueur reçoit une **parcelle gratuite** (son emprise plus 4 m, réunie avec
ses voisines). Un conflit est noté au journal du registre : un MJ tranche avec `/mj parcelle donner`.

## Code
`scripts/commun/cadastre.gd` (règles partagées), `scripts/serveur/p10_prevot.gd`, `scripts/serveur/p10_logis.gd`,
`scripts/client/parcelles_visuel.gd`, `panneaux_cadastre.gd`, `arpenteur.gd`. Sauvegarde : clé `cadastre` ; les bâtiments de la
ville gardent leur propriétaire sous une clé stable (`V01` à `V28`), donc **ne pas changer l'ordre** des bâtiments dans
`generer_capitale.py`.
