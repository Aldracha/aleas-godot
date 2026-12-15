# Palier 4 : la cité, les factions, la foi, les modes d'implication

**Branche** : `palier-4-cite-factions-foi`. **Dépend de** : palier 2 (maîtres) et palier 3 (en ligne, MJ).
**Durée estimée** : 3 sessions, plus **l'écriture du lore par Arthy**, qui est le vrai chemin critique.

## Objectif

Terminer le parcours d'arrivée du GDD (§3) : le village-base où l'on apprend, puis **la lettre**, puis **la cité**, où le
jeu de rôle prend toute la place. On y ajoute la **foi**, les **factions** et les **modes d'implication** (§2.3) qui
règlent ce que chacun accepte de risquer.

## Contenu

### 1. Modes d'implication (GDD §2.3) : à faire en premier, tout le reste en dépend
- **Sécurisé** (Errant) : pas de mort définitive, pas de maladies ni de météo néfaste, pas de RP criminel, foi et
  politique fermées, progression plus lente.
- **Modéré** (Initié) : risques modérés, criminalité légère (vol, contrebande), foi ouverte, progression normale.
- **Hardcore** (Marqué) : tout est ouvert, avec la mort définitive possible (voir palier 5), le karma complet et une
  progression plus rapide.
- On choisit à la création. On peut changer une fois gratuitement, puis tous les N jours de jeu.
- Le mode est **visible des autres** (un signe discret près du nom) pour que chacun sache à quoi s'attendre en RP.
- Règles : `donnees/p4_modes.json`. **Les règles détaillées des modes Modéré et Hardcore sont à fixer à deux
  (GDD).** J'ai mis une proposition dans les données.

### 2. La lettre (GDD §3.1, étape 5)
- Le joueur écrit librement, depuis le village, une lettre à la cité : qui il pense être, ce qu'il veut y faire.
- Conditions proposées : réputation de 30 au village (« Respecté »), karma d'au moins −10, 3 talents au niveau 10,
  et une lettre d'au moins 300 caractères.
- **Acceptation automatique**, mais la lettre est **lue par les MJ** dans la console (palier 3). Ils peuvent ajouter
  une réponse personnalisée, et refuser en cas d'abus. La réponse arrive par courrier, à la manière d'un « sceau »
  de la cité.
- Une fois accepté : un **laissez-passer** (objet) ouvre la porte de la cité. Le village-base reste une zone sûre
  où l'on peut revenir.

### 3. La cité mère
- **Recommandation** : agrandir le monde à **1024 × 1024 m** et placer la cité au nord, derrière un col. Le GDD
  refuse la téléportation : le voyage doit exister. Terrain3D gère cette taille. Je mesurerai la fluidité avant
  de valider (le web et le téléphone restent le point sensible).
- Quartiers prévus : place du marché, temple des Veilleurs, caserne, guildes, port fluvial. Les PNJ de gestion
  (routes, services) arriveront au palier 7.
- La ville est gérée par des PNJ (roi ou gouverneur) et **n'est pas prenable** (GDD §6.1). Les villes secondaires
  et les colonies arrivent au palier 7.
- Plan des quartiers et rôles des PNJ : `donnees/p4_cite.json`.

### 4. Factions et réputation par faction (GDD §9.1)
- La réputation unique du palier 1 devient **une réputation par faction** : Village du Gué, Cité mère, Ordre des
  Veilleurs, Guilde marchande et Hors-la-loi (les noms sont provisoires, à remplacer par le lore d'Arche).
- Effets : prix, accès à des quartiers, à des quêtes et à des maîtres, réaction des gardes.
- Certaines factions s'opposent : aider les hors-la-loi fait baisser la réputation de la cité.

### 5. Foi, Veilleurs, divinités (GDD §9.2), en modes Modéré et Hardcore
- Autels et sanctuaires (lieux sacrés des biomes), prière, offrandes, bénédictions légères et temporaires.
- On peut suivre une voie (une divinité ou un ordre) ou devenir hérétique. Chaque acte religieux a des effets
  systémiques sur le karma, la réputation de l'Ordre et la réaction des Veilleurs.
- **Tout le contenu (divinités, préceptes, rites) vient du lore d'Arche** : `donnees/p4_foi.json` ne contient
  qu'une structure vide à remplir.

## Fichiers de la branche

| Fichier | Rôle |
|---|---|
| `scripts/serveur/p4_modes.gd` | `ModesJeu` : règles par mode, changement de mode, droits (« ce mode permet-il de voler ? ») |
| `scripts/serveur/p4_factions.gd` | `Factions` : réputation par faction, oppositions, lettre et laissez-passer |
| `scripts/serveur/p4_foi.gd` | `Foi` : prière, offrandes, bénédictions, voies |
| `donnees/p4_*.json` | Modes, factions, cité, foi |
| `tests/test_palier4.gd` | Critères d'acceptation |

**Points d'accroche** :
- `Simulation.nouveau_personnage` : ajouter `mode`, `reputations` (un dictionnaire), `foi` et `lettre`.
- `modifier_reputation(j, delta)` devient `modifier_reputation(j, faction, delta)`.
- Le vol (`_transferer_reserve`) n'est permis que si `ModesJeu.permet(j, "crime")`.
- `generer_vallee.py` passe à 1024 m, avec la cité, le col et la route.
- Accueil : le choix du mode à la création.

## Critères d'acceptation

1. Un joueur en mode Sécurisé ne peut ni voler ni prier. Le refus explique pourquoi.
2. Le changement de mode est gratuit une fois, puis limité dans le temps.
3. Une lettre conforme donne le laissez-passer. La porte de la cité refuse ceux qui n'en ont pas.
4. Livrer à la cité fait monter la réputation de la Cité. Aider les hors-la-loi la fait baisser.
5. Une offrande à l'autel donne une bénédiction temporaire (effet visible, puis qui s'éteint).
6. Le monde de 1024 m tient 60 i/s sur le PC de Cédric. Le téléphone reste à mesurer.

## Décisions à prendre

- **Arthy** : noms et lore de la cité, des factions, des divinités et des Veilleurs, à partir du lore d'Arche
  (arche-rp.fr), en cours de réécriture.
- **Taille du monde** : 1024 m, ou une deuxième « région » chargée à part (moins lourd, mais il faut une
  transition) ?
- **Lettre** : acceptation automatique et lecture par les MJ (ma recommandation), ou validation manuelle avant
  d'entrer ?
