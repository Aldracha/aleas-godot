# Palier 6 : faune, chasse, pêche, combat

**Branche** : `palier-6-faune-chasse-combat`. **Dépend de** : palier 4 (modes) et palier 5 (saisons, mort).
**Durée estimée** : 3 à 4 sessions (c'est le palier le plus délicat à équilibrer).

## Objectif

Peupler la vallée d'animaux (GDD §16 et §12), ajouter la chasse, la pêche et le travail des peaux, puis un
**combat simple et optionnel** (GDD §11), qui respecte les modes d'implication.

## Contenu

### 1. Faune (GDD §16.1 : bestiaire de base par biome)
- Pour la forêt tempérée et la plaine (les biomes de la vallée) : cerf, chevreuil, lapin, renard, sanglier, loup,
  hibou (ambiance), truite et carpe.
- Comportements (GDD §12.1) : **passif** (fuit), **neutre** (charge si on l'attaque : sanglier), **agressif**
  (attaque à vue : loup la nuit, en meute), **ambiance** (non chassable).
- **Apparition par zones d'intérêt** : les animaux n'existent qu'autour des joueurs (rayon d'environ 150 m), avec une
  densité par biome et par saison. Ça garde le serveur léger et le débit réseau maîtrisé.
- Le serveur fait autorité, avec le même mécanisme d'instantanés que pour les personnages.
- Visuel : des **animaux en blocs habillés par une texture**, dans le même esprit que les skins des personnages
  (un gabarit par silhouette : quadrupède, oiseau, poisson). Voir la branche `piste-art`.

### 2. Chasse, pêche, cuir, viande
- **Chasse** : arc et flèches (fabriqués à l'atelier) ou lance. Le talent Chasse améliore la précision et les
  dégâts ; Pistage révèle les traces sur le sol.
- **Pêche** : canne à pêche, puis un petit jeu de timing adapté au téléphone (une touche au bon moment). Le talent
  Pêche augmente les prises ; l'Aquaculture (synergie) permet les viviers.
- **Dépeçage** : peau, viande, os, plumes (couteau, talent Boucherie-Charcuterie).
- **Tannerie** : la peau devient du cuir (cadre de tannage).
- **Conservation** (palier 2) : fumage et séchage de la viande.
- **Pièges** (lapin) : posés, relevés le lendemain.

### 3. Combat (optionnel, GDD §11)
- **Sécurisé** : on ne peut pas attaquer un joueur, les animaux agressifs fuient l'Errant, et les dégâts
  d'environnement sont plafonnés.
- **Modéré** : combat contre les animaux et les brigands. Entre joueurs, **seulement par duel consenti** (demande
  puis acceptation), en **tour par tour** comme le prévoit le GDD pour les duels formels.
- **Hardcore** : combat libre entre joueurs Hardcore, avec karma et réputation qui réagissent (attaquer un innocent
  est mal vu ; la légitime défense est reconnue).
- Mécanique en temps réel, simple pour rester jouable au téléphone :
  - attaque (avec un temps de recharge), blocage au bouclier, esquive (endurance) ;
  - visée assistée pour l'arc : on vise la cible la plus proche dans un cône, et le talent réduit la dispersion.
- **Le serveur calcule tout** (portée, temps de recharge, dégâts, ligne de vue) pour empêcher la triche.
- Dégâts reçus : vie, plus une **blessure** possible (saignement, jambe touchée qui ralentit), soignée par les
  talents Médecine ou Apothicairerie (à l'avenir).

### 4. Brigands (GDD §7.2 : la régulation de l'inflation commence ici)
- Des camps de brigands (PNJ agressifs) apparaissent loin du village. Ils sont plus nombreux quand trop de monnaie
  circule : le seuil de masse monétaire est réglé par les MJ.
- En mode Sécurisé, ils ne s'en prennent jamais à un Errant.

## Fichiers de la branche

| Fichier | Rôle |
|---|---|
| `scripts/serveur/p6_faune.gd` | `Faune` : apparition par zone, comportements, butin |
| `scripts/serveur/p6_combat.gd` | `Combat` : règles par mode, attaque, blocage, duel consenti, blessures |
| `donnees/p6_faune.json`, `p6_combat.json` | Bestiaire, armes, règles |
| `tests/test_palier6.gd` | Critères d'acceptation |

**Points d'accroche** :
- `Simulation.joueurs` accueille les animaux comme entités, avec le drapeau `animal`, comme on l'a fait pour les
  villageois.
- `Simulation._action_ext` : `attaquer`, `bloquer`, `demander_duel`, `accepter_duel`, `pecher`, `poser_piege`,
  `depecer`.
- Client : modèles d'animaux, barre de vie de la cible, indicateur de blocage, petit jeu de pêche.

## Critères d'acceptation

1. Un Errant (mode Sécurisé) ne peut pas attaquer un joueur, et aucun loup ne l'attaque.
2. Un duel en mode Modéré exige l'acceptation de l'autre joueur, et se termine sans mort définitive.
3. Le serveur refuse une attaque hors de portée ou avant la fin du temps de recharge (test avec un client tricheur).
4. Le cerf fuit, le sanglier charge s'il est blessé, le loup attaque la nuit en meute.
5. Avec 20 joueurs dispersés, le nombre d'animaux reste sous le plafond fixé, et le débit sous 5 Ko/s par joueur.
6. Le circuit complet fonctionne : chasse, dépeçage, tannerie, cuir, puis vêtement (palier 2).

## Décisions à prendre

- Combat en **temps réel simple** (ma recommandation, avec le tour par tour réservé aux duels) ou **tout au tour
  par tour** ?
- **Brigands en mode Modéré** : vol du sac (avec un butin récupérable) ou seulement des blessures ?
- **Arthy** : une silhouette par famille d'animaux, ou une par espèce ?
