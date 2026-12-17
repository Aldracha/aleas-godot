# Palier 5 : saisons, météo, vieillissement, dynastie et réincarnation

**Branche** : `palier-5-saisons-dynastie`. **Dépend de** : palier 4 (modes d'implication, foi et Veilleurs).

## État au 17 décembre 2026 : saisons, météo, température et âge faits (50 tests dans `tests/test_palier5.gd`)

- **Deux horloges** (ma recommandation, appliquée) : le jour et la nuit restent à 20 minutes réelles ; le calendrier
  avance en jours réels depuis la création du monde (1 saison = 14 jours, 1 an = 56 jours). Les MJ peuvent avancer
  la saison (`/mj saison hiver`). Réglable dans `donnees/p5_saisons.json`.
- **Saisons** : couleur de l'herbe et du feuillage (l'hiver blanchit la vallée), durée du jour (lever et coucher),
  repousse des ressources (les baies ne repoussent pas en hiver), cultures semées selon la saison.
- **Météo** : beau, nuageux, pluie, orage, brouillard, neige, blizzard, tirés selon la saison toutes les 3 à 8 heures
  de jeu ; pluie et neige visibles, brouillard, éclairs. La pluie arrose les champs.
- **Température ressentie** (cachée tant qu'elle ne compte pas) : saison, heure, météo, altitude, feu proche (+15),
  toit (+5), vêtements (+1 à +6 chacun). Près d'un feu (+15), un jour d'hiver devient supportable. Froid : l'énergie baisse et ne se recharge plus, la faim va plus vite. Grand froid : la vie
  baisse. Chaleur : la soif va plus vite.
- **Âge** : choisi à la création (15 à 60 ans), avance avec le calendrier. Jeune (24 ans au plus) : apprend 10 %
  plus vite. Ancien (55 ans et plus) : un peu moins d'endurance ; un villageois ancien travaille plus lentement.
  Espérance de vie tirée entre 60 et 80 ans. À la mort de vieillesse, en attendant la dynastie : le Veilleur ramène
  l'âme dans un corps de 18 ans (tout est conservé). Un villageois qui meurt est remplacé par un nouveau venu.
- **Pas encore faits** : la neige en altitude seulement (aujourd'hui toute la vallée blanchit), les effets de la météo
  selon le mode Sécurisé (les modes arrivent au palier 4), la dynastie, la réincarnation et les liens.

## Objectif

Faire vivre le temps long du GDD (§4.2, §6.5) : saisons, météo par biome, températures, personnages qui vieillissent,
et une réponse à la mort qui mêle **dynastie** (comme Medieval Dynasty) et **réincarnation** (le lore d'Aléas).

## Point à trancher d'abord : deux horloges

Le GDD dit **1 saison = 2 semaines réelles** et **1 an = 2 mois réels**. Or la journée de jeu dure aujourd'hui
20 minutes réelles : une saison durerait donc environ 1 000 journées. **Ma proposition** : séparer deux horloges.

- **Le jour et la nuit** (20 minutes réelles) rythment la survie, la routine des villageois et la pousse des cultures
  en « journées ».
- **Le calendrier** (saisons, années, âge) avance en **temps réel**, comme dans le GDD : une saison dure 2 semaines,
  une année 2 mois. Tout le monde partage la même saison, en ligne ou pas.
- Conséquence : en deux semaines réelles, on vit une seule saison, mais environ 1 000 cycles de jour et de nuit.
  C'est cohérent avec un monde persistant où chacun joue quelques heures par semaine.

L'alternative est d'allonger le jour à environ 2 heures réelles. Les nuits seraient alors plus rares, ce qui
réduirait aussi le rythme des villageois et des cultures. Je la déconseille.

## Contenu

### 1. Saisons (calendrier réel)
- Printemps, été, automne, hiver : chaque saison change la couleur du sol et du feuillage (carte de couleur
  Terrain3D), la durée du jour (lever et coucher), les cultures permises (déjà prévu au palier 2) et la repousse
  des ressources.
- L'hiver fait tomber la neige en altitude, comme dans Voies et Convois (même principe : seuil d'altitude). Les
  baies ne repoussent plus et l'on chasse davantage (palier 6).
- Données : `donnees/p5_saisons.json`.

### 2. Météo par biome (GDD §6.5)
- Une table de probabilités par saison (et plus tard par biome) : beau, nuageux, pluie, orage, brouillard, neige,
  blizzard. Le serveur tire la météo par zone toutes les 2 à 4 heures de jeu.
- Effets :
  - la pluie arrose les champs, réduit la visibilité et refroidit ;
  - l'orage peut frapper un arbre isolé (rare) ;
  - le blizzard ralentit et refroidit fortement.
- **En mode Sécurisé : effets visuels uniquement** (GDD).
- Les MJ peuvent forcer la météo pour un événement (`/mj meteo`, palier 3).

### 3. Température
- Une 5e valeur, **cachée** tant qu'elle n'est pas critique : la chaleur corporelle.
- Elle dépend de la saison, de la météo, de l'altitude, de la nuit, des vêtements (palier 2 : textile), d'un feu
  proche et d'un toit.
- Le froid fait baisser plus vite l'énergie et la faim ; le froid extrême fait perdre de la vie. La chaleur
  extrême augmente la soif.
- Le HUD affiche une icône « froid » ou « chaud » seulement quand c'est utile (pas de jauge en plus à l'écran).

### 4. Vieillissement (GDD §4.2)
- Âge choisi à la création (15 à 60 ans), qui avance avec le calendrier (1 an = 2 mois réels).
- Effets doux :
  - les jeunes apprennent un peu plus vite ;
  - les anciens ont moins d'endurance, mais leur expérience donne plus de karma et d'écoute (plus tard).
- Durée de vie : 70 ans en moyenne, plus ou moins 10 (à valider). Avec une année tous les 2 mois, un personnage créé
  à 25 ans vit environ 7 ans de jeu réel. La mort de vieillesse est donc rare, mais elle existe.

### 5. Mort, dynastie, réincarnation
- **Sécurisé** : jamais de mort définitive, le Veilleur ramène (comme aujourd'hui).
- **Modéré** : blessure grave, perte d'une partie du sac à l'endroit de la chute, puis retour par le Veilleur.
- **Hardcore** : la mort peut être définitive (combat au palier 6, vieillesse, froid extrême). Le joueur choisit alors :
  - **l'héritier** : si le personnage avait un enfant (mariage, adoption), on reprend l'héritier. Il garde le foyer,
    les bâtiments, les villageois et une partie des talents (transmission) ;
  - **la réincarnation** : on recommence par le parcours du Veilleur avec un nouveau personnage. Une part du karma
    suit l'âme, et le monde se souvient de l'ancien nom (tombe, chroniques).
- **Mariage et liens** (GDD §9.3) : une cérémonie entre deux joueurs consentants, ou avec un PNJ (simplifié). Elle
  donne un foyer partagé et ouvre la possibilité d'enfants : un PNJ enfant grandit avec le calendrier et devient
  héritier à 15 ans.

## Fichiers de la branche

| Fichier | Rôle |
|---|---|
| `scripts/commun/p5_calendrier.gd` | `Calendrier` : saison et année à partir du temps réel, partagé par le client et le serveur |
| `scripts/serveur/p5_meteo.gd` | `Meteo` : tirages par zone, effets, température ressentie |
| `scripts/serveur/p5_vie.gd` | `Vie` : âge, mort selon le mode, héritier ou réincarnation, liens |
| `donnees/p5_*.json` | Saisons, météo, vie |
| `tests/test_palier5.gd` | Critères d'acceptation |

**Points d'accroche** :
- `MondeVisuel.regler_heure` reçoit la saison (couleurs, neige, durée du jour) et la météo (particules de pluie et
  de neige, brouillard).
- `Simulation._jauges` intègre la température.
- `Simulation._mort` délègue à `Vie`.
- `Agriculture.pousser_un_jour` tient compte de la saison et de la pluie.

## Critères d'acceptation

1. La saison affichée est la même pour tous et change toutes les 2 semaines réelles. La date du serveur fait foi.
2. En hiver, la neige apparaît au-dessus de l'altitude prévue et les baies ne repoussent pas.
3. Par temps froid, sans feu ni vêtement chaud, l'énergie baisse plus vite. Avec un feu, elle ne baisse plus.
4. En mode Sécurisé, la météo n'a aucun effet sur les jauges.
5. Hardcore : à la mort, le choix est proposé entre l'héritier (s'il existe) et la réincarnation, et la tombe
   apparaît.
6. Un enfant né d'un mariage grandit avec le calendrier et devient jouable comme héritier.

## Décisions à prendre

- **Les deux horloges** (ma recommandation) ou un jour allongé ?
- **Durée de vie** et effets de l'âge : doux (ma recommandation) ou marqués ?
- **Enfants** : PNJ simples (ma recommandation au début), ou plus tard jouables par un autre joueur, en RP de famille ?
