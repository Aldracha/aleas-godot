# Attributs du personnage (GDD v0.3, §2.3.1)

Sept attributs, de **1 à 10** : Force, Agilité, Dextérité, Constitution, Charisme, Perception, Intellect.
Tout se règle dans `donnees/attributs.json` (rien n'est écrit en dur). Code : `scripts/commun/attributs.gd`.
Tests : `tests/test_attributs.gd` (96 vérifications).

## Création
- Chaque attribut part de 1 ; **18 points au total** à répartir (« 15 ou 18 à équilibrer » dans le GDD : on a pris
  18, réglable par `creation.capital_total`). On peut garder des points, pas en dépasser.
- Répartition par défaut (robots, anciens clients) : 3-3-3-3-2-2-2.
- Ces valeurs deviennent les **points de base** : les attributs ne descendront jamais en dessous.
- Le serveur vérifie la répartition ; si elle est invalide, il applique celle par défaut et prévient le joueur.

## Progression par la pratique (aucun point gratuit ensuite)
- Chaque action sollicite des attributs (`actions` dans le JSON) : abattre et casser → Force, Constitution ;
  cueillir → Perception ; fabriquer → Dextérité ; construire → Force, Constitution ; courir, danser → Agilité ;
  commercer, se présenter → Charisme ; apprendre un talent → Intellect ; cultiver → Constitution, Perception.
- Le gain est un **pourcentage vers le niveau suivant**, de plus en plus lent : `effort × taux / niveau^1,5`.
- **Effort relatif** : une action dont la difficulté est très inférieure au niveau (moins de la moitié) compte
  pour un quart.
- **Anti-farm** : au plus 0,25 niveau par attribut et par heure de jeu actif.
- **Plafond collectif** : la somme des sept niveaux ne dépasse pas **50**.

## Régression
- Après **3 h de jeu actif** sans solliciter un attribut, il perd 0,05 niveau par heure de jeu actif.
- Jamais sous les points de base. **Intellect : aucune régression. Perception : 4 fois plus lente.**
- **Temps de jeu actif** : on ne compte que si le joueur a bougé, agi ou parlé dans les 5 dernières minutes.
  Être absent ou déconnecté ne fait rien perdre.

## Effets (3 = neutre, par point d'écart)
| Attribut | Effet en jeu |
|---|---|
| Force | récolte (abattre, casser, cueillir) ±5 % |
| Agilité | vitesse de marche et de course ±1,5 % (la prédiction du client utilise le même facteur) |
| Dextérité | qualité des fabrications : ±3 niveaux de compétence au tirage |
| Constitution | faim et soif −3 %, dégâts du grand froid −5 %, récupération d'endurance +4 % |
| Charisme | prix chez Berthe ±2 % (achat et vente, affiché dans le catalogue). Jamais d'effet sur un autre joueur |
| Perception | +3 % de chance d'une baie de plus en cueillant |
| Intellect | progression des compétences +3 % |

**Valeur permanente / valeur effective** : les effets utilisent la valeur effective (bénédictions comprises, par
ex. Esprit clair de Llinden : Intellect +1). Les prérequis de talents utilisent la valeur permanente.

## Prérequis de talents
Horlogerie et orfèvrerie : Dextérité 5. Marqueterie : Dextérité 4. Médecine : Intellect 4. Ingénierie :
Intellect 5. Architecture : Intellect 4. Chirurgie : Dextérité 5 et Intellect 5. Liste réglable
(`prerequis_talents`), à compléter avec Arthy.

## Fiche et MJ
- Fiche (K) : niveau, barre de progression, points de base, valeur effective.
- `/mj attribut <nom|moi>` affiche les 7 ; `/mj attribut moi force 7 40` fixe Force 7 à 40 %.

## Points du GDD laissés en attente (à trancher ensemble)
- **Redistribution des points de base tous les 3 mois réels** : pas encore faite.
- **Compétences de 0 à 100 avec coûts individuels, désapprentissage, synergies à 4 états** : le système actuel
  (talents débloqués avec des points, niveau 0 à 100) est conservé ; on passe aux coûts individuels quand la liste
  sera chiffrée.
- **1 point de talent toutes les 48 h de jeu actif** : on garde 20 minutes pour pouvoir tester ; ce sera un réglage
  (`regles.json`, `minutes_par_point`). Le capital de départ passe à **10 points** (GDD).
- **Peuples / nations** (arche-rp.fr) : pas encore dans la création.
