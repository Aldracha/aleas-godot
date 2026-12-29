# Parcelles et propriété

Conception : « Aléas — Parcelles et propriété » (28/12/2026), puis bornage libre décidé le 29/12 (lot 3).
Tests : `tests/test_parcelles.gd`, `tests/test_bornage.gd`. Données : `donnees/p10_parcelles.json` (prix, tailles, taxes),
`donnees/p19_bornage.json` (permis et délais), et `monde/val_lieux.json` pour les parcelles de la carte (généré par
`outils/generer_val.py`).

## En jeu
- **On ne bâtit que sur sa parcelle** : achetée, louée, reçue, ou sur laquelle on a le droit de bâtir. Exceptions : un feu, une
  torche sur pied, un piège ou un abri de fortune sur un terrain qui n'est à personne ; l'abri s'effondre au bout de 3 jours
  réels, sauf si on le consolide (E, 3 bois).
- **P** montre les limites : vert à toi, bleu quand tu y as des droits, jaune à vendre, rouge à quelqu'un, gris à la ville,
  orange en attente du prévôt. La carte (M) a les mêmes couleurs. Hors des murs, rien ne se voit sans P.
- **Acheter ou louer** : devant le panneau, au registre, ou au **greffier**, Maître Anselme, près de la place.

## Borner un terrain (zonage libre)
Une parcelle est un **polygone** : autant de bornes qu'on veut, où l'on veut.
1. Il faut une **chaîne d'arpenteur** (architecte), ou un **permis de bornage**.
2. **Inventaire > Borner un terrain**, puis on marche : **E ou clic** plante une borne, **Retour arrière** ôte la dernière,
   **Échap** abandonne. Une borne s'accroche à celle du voisin ou à sa limite. On ferme en revenant à la première.
3. Le tracé est blanc quand il est permis, rouge sinon ; le bandeau dit pourquoi (trop petit, sur une route, dans l'eau, chez
   quelqu'un…).
4. La demande part au **prévôt** : il reçoit une lettre et une alerte, et répond dans l'onglet « Demandes » du registre. Un MJ
   peut répondre aussi.
5. En attendant, le terrain est **provisoire** : feu, abri, coffre et champs y sont permis, pas de chantier.
6. Accepté, il est **réservé 7 jours** au demandeur, qui l'achète ou le loue.

**Le greffier remplace le prévôt absent** : si le prévôt ne s'est pas connecté depuis **3 jours**, il vend des permis de
bornage (2 argent, une fois) à qui n'est pas architecte. Le prévôt ou un MJ doit toujours valider.

Le prévôt et l'architecte ont aussi le plan vu de dessus (**Arpenter sur le plan**) : redessiner, diviser, réunir, effacer.

## Argent
| Quoi | Réglage (`reglages`) | Valeur de départ |
|---|---|---|
| Prix du terrain | `ville`, `faubourg`, `campagne` → `prix_m2` | 8, 3 et 1 bronze le m² |
| Rive ou forte pente | `bonus_eau`, `malus_pente` | +25 %, −25 % |
| Bâtiment de ville | `facteur_batiment` | prix des matériaux × 1,5 |
| Loyer, par saison (14 jours réels) | `loyer` | 5 % du prix |
| Impôt, par saison | `impot` + `usages.*.taxe_m2` | 1 % du prix, plus la taxe d'usage |
| Saisie | `saisons_impayees_max` | à la fin de la 2e saison impayée (28 jours) |
| Vente entre joueurs | `taxe_vente` | 5 % à la ville |
| Rachat par la ville | `rachat_ville` | 50 % du prix, si la caisse le permet |

Loyers et impôts sont pris dans la bourse au changement de saison, même si le joueur est absent. Premier impayé : une lettre. Au
deuxième, la ville reprend la parcelle **et le bâtiment** ; le contenu des coffres attend en consigne chez le greffier.

## Bâtiments
- **Les maisons de la capitale s'achètent**, sauf les bâtiments publics et 5 % gardés pour les PNJ (`part_pnj`).
- **Usage de chaque étage**, choisi par le propriétaire au menu de la porte :

| Usage | Taille minimale | Taxe par m² et par saison | Effet |
|---|---|---|---|
| Habitation | 9 m² | 0,10 | loger des villageois |
| Échoppe | 8 m² | 0,30 | y poser un comptoir |
| Atelier | 12 m² | 0,20 | meilleure qualité des objets fabriqués |
| Entrepôt | 8 m² | 0,15 | coffres deux fois plus grands |

- **Comptoir** (établi) : on y met sa marchandise avec son prix ; elle se vend même quand on n'est pas là.
- **Étages à louer** : le propriétaire fixe le loyer ; congé à la fin de la saison payée.
- **Boîte aux lettres** : chaque logement de la ville a la sienne au mur, au nom du propriétaire ou du locataire
  (`docs/courrier.md`). Portes et clés : `docs/portes.md`.

## Prévôt et MJ
- `/mj prevot <nom>` confie la charge à un joueur (`/mj prevot aucun` la retire). Il reçoit la chaîne d'arpenteur et son registre.
- Prix d'un terrain libre : de −20 % à +50 % pour un joueur prévôt ; libre pour un MJ.
- `/mj parcelle`, `/mj parcelle donner <id> <nom>`, `/mj parcelle liberer <id>`, `/mj impots` (rôle test).

## Code
`scripts/commun/cadastre.gd` (règles et géométrie partagées), `scripts/serveur/p10_prevot.gd`, `p10_logis.gd`, `p19_bornage.gd`,
`scripts/client/parcelles_visuel.gd`, `panneaux_cadastre.gd`, `arpenteur.gd`. Les bâtiments de la ville gardent leur propriétaire
sous une clé stable (`V01`, `V02`…), donc **ne pas changer l'ordre** des bâtiments dans `generer_val.py` une fois la carte en service.
