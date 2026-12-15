# Palier 2 : savoir-faire (artisanat, maîtres, cultures)

**Branche** : `palier-2-artisanat`. **Dépend de** : palier 1. **Durée estimée** : 2 à 3 sessions de développement.

## Objectif

Donner un sens aux talents débloqués : on fabrique de vrais objets dans des ateliers, leur **qualité** dépend du niveau,
les outils **s'usent**, on **cultive** au lieu de seulement cueillir, et l'on apprend les **synergies** auprès de maîtres.

## Contenu

### 1. Maîtres et synergies (GDD §4.3)
- Le tableur prévoit 9 synergies (forgeage, lutherie, aquaculture…). Elles ne coûtent pas de point, mais il faut :
  posséder les deux talents, avoir **niveau 20 dans chacun**, puis réussir la **quête d'apprentissage** d'un maître.
- Les maîtres sont des PNJ fixes. Il y en a 3 au village pour commencer (les synergies d'artisanat). Les autres
  arriveront avec la cité (palier 4).
- La quête type : apporter des matériaux, payer un écot, puis une « mise à l'épreuve » (fabriquer un objet de
  qualité ≥ Bonne). Données : `donnees/p2_maitres.json`.

### 2. Atelier et recettes (bâtiment « atelier » déjà constructible)
- Postes de travail rattachés à l'atelier : établi (bois), billot de taille (pierre), métier à tisser (fibres).
- Nouvelles recettes : planches, poutres, outils (scie, pioche, faucille, couteau, marteau), meubles (lit, coffre,
  table, tabouret), sacs (capacité de port). Données : `donnees/p2_atelier.json`.
- Les meubles se posent dans les bâtiments (mode construction réutilisé, à l'intérieur d'une emprise) :
  un lit = +1 place dans une cabane, un coffre = stockage personnel.

### 3. Qualité et usure (GDD §5.4 et §10.1)
- Qualité selon le niveau du fabricant et une part de hasard : Grossière, Correcte, Bonne, Belle, Exceptionnelle.
- Effets : force des outils, durabilité, prix de vente, bonheur des villageois (meubles).
- **Durabilité** : chaque usage d'outil en retire. Un outil cassé disparaît, et on peut le réparer à l'atelier.
- **Conséquence technique** : les objets de qualité ne s'empilent plus avec les autres. L'inventaire passe de
  `{objet: quantité}` à `{objet: quantité}` + une liste d'« exemplaires » `[{objet, qualite, usure}]` pour les
  outils et les meubles. C'est le plus gros changement du palier : il est à faire en premier.
- Règles : `donnees/p2_qualite.json`.

### 4. Cultures (talents Cultures, Maraîchage, Arboriculture)
- Un nouveau bâtiment, le **champ** (parcelle de 6 × 6 m), où l'on sème des graines (achetées à Berthe ou trouvées en
  cueillant).
- La pousse suit le calendrier du serveur, en jours de jeu. Les saisons modifieront ce rythme au palier 5 : la donnée
  `saisons` est déjà prévue.
- Arrosage (seau rempli à la rivière) ou pluie (palier 5) ; récolte ; graines rendues.
- Nouveau métier de villageois : **cultivateur**. Données : `donnees/p2_cultures.json`.

### 5. Conservation des aliments (GDD : péremption)
- Les aliments frais (baies, viande au palier 6) perdent leur fraîcheur et pourrissent. Conservés en réserve, ils
  durent deux fois plus longtemps.
- Le pain et les galettes se gardent bien. Le **fumage** et le **séchage** arrivent avec la viande (palier 6).

## Architecture : fichiers de la branche

| Fichier | Rôle |
|---|---|
| `scripts/serveur/p2_artisanat.gd` | `Artisanat` : maîtres, quêtes de synergie, qualité, usure, réparation |
| `scripts/serveur/p2_agriculture.gd` | `Agriculture` : champs, semis, pousse, arrosage, récolte |
| `donnees/p2_*.json` | Maîtres, recettes d'atelier, qualité, cultures |
| `tests/test_palier2.gd` | Critères d'acceptation (à faire passer) |

**Points d'accroche dans le code existant** (à faire au moment de l'implémentation) :
- `Donnees` : charger `p2_*.json`, et fusionner les recettes d'atelier dans `recettes`.
- `Simulation._action_ext` : actions `apprendre`, `semer`, `arroser`, `recolter_champ`, `reparer`, `poser_meuble`.
- `Simulation._recolter` : usure des outils, et force selon la qualité.
- `Village` : maîtres (dialogues à choix déjà disponibles), métier cultivateur.
- `Hud` : panneau Atelier (recettes par poste) et affichage des qualités dans le sac.
- `Formes` : modèles champ (avec 4 stades de pousse), établi, lit, coffre, outils posés.

## Critères d'acceptation

1. Synergie apprise seulement avec les 2 talents au niveau 20, la quête réussie et l'écot payé.
2. Un objet fabriqué a une qualité. Sur 1 000 essais, la répartition suit `p2_qualite.json` à ±3 %.
3. Une hache s'use, casse au bout de sa durabilité, et se répare à l'atelier.
4. Un champ semé pousse en N jours de jeu, puis donne la récolte prévue (± le bonus de niveau).
5. Un villageois cultivateur sème, récolte et dépose dans la réserve sur 3 jours de jeu.
6. Des baies laissées dans le sac pourrissent plus vite que celles rangées en réserve.
7. Les sauvegardes du palier 1 se chargent toujours (migration de l'inventaire).

## Décisions à prendre

- Faut-il **un niveau minimal pour fabriquer** (ex. hache de fer : Forge 20), ou seulement une qualité plus basse
  quand on débute ? **Ma recommandation** : pas de minimum sur les recettes simples, un minimum sur les objets
  « de maître ».
- Les **meubles** se posent-ils librement à l'intérieur, ou sur des emplacements prévus ? Emplacements prévus :
  plus simple, et plus lisible sur téléphone.
- **Arthy** : quels objets dessiner en priorité (icônes de sac, modèles de meubles) ? Voir la branche `piste-art`.
