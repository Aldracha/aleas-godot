# Apparence des personnages (lot 4)

À l'accueil, deux façons de se faire une tête :

- **Composer mon personnage** : un corps en sous-vêtements et des calques empilés. Les vêtements portés se voient, les
  cheveux grisonnent, la silhouette suit l'alimentation.
- **Skin complète** : une image d'un seul bloc (celles du jeu, ou la tienne ; `docs/skins.md`). Rien ne la change.
  *Provisoirement gardée : c'est à Cédric et Arthy de dire si elle reste.*

## Ce qu'on choisit à la création

| Trait | Choix | Change ensuite ? |
|---|---|---|
| Corps | masculin, féminin | non |
| Taille | 1,25 m à 2,10 m | **non, fixe** |
| Morphologie | maigre, normale, forte | oui, selon l'alimentation |
| Peau, yeux, visage | 9, 7, 5 | non |
| Cheveux | 12 coiffures (et chauve), 8 couleurs | chez la barbière ; grisonnent avec l'âge |
| Barbe (hommes) | 6 (et rasé) | chez la barbière |
| Sourcils | 4 (et aucun) | chez la barbière |
| Marques | 7, deux au plus : cicatrices, taches de rousseur, tatouages, brûlure, grain de beauté | non |

La taille ne change que l'apparence et la hauteur des yeux : ni la vitesse, ni la force, ni les portes.

Un personnage déjà enregistré dans une partie **garde son apparence** : ce que propose l'accueil ne sert qu'à la première
arrivée. Un ancien personnage (skin complète) peut passer à une apparence composée en choisissant « Composer mon
personnage » à sa prochaine connexion.

## Ce qui évolue

- **Vêtements portés** : tunique, tunique de Veilleur, gambison, braies, sabots, chaperon, ceinture ; sur le dos, besace,
  sac de toile, sac de cuir, hotte.
- **Morphologie** (temps connecté) : ventre plein en permanence (faim au-dessus de 80), on devient fort en une dizaine de
  jours de jeu (environ 3 h de partie) ; faim sous 25, on maigrit plus vite ; entre les deux, on revient lentement à la
  normale. Aucun effet sur les attributs pour l'instant.
- **Âge** : premiers cheveux gris vers 42 ans, poivre et sel vers 52, blancs vers 62 (à cinq ans près selon le
  personnage). Près d'un homme sur deux se dégarnit, à partir de 36 ans environ.
- **La barbière** : Perrine, sur la grand-place de la capitale (poteau à bandes rouges et blanches). Coupe 6 bronze,
  couleur 15, barbe 4, sourcils 2. Une teinture change la couleur de fond ; les cheveux blancs reviennent quand même.

Mode MJ (test) : `/mj miroir [nom]` rouvre toute l'apparence, une fois ; `/mj corpulence <nom|moi> <-100 à 100>` ;
`/mj age <nom|moi> <années>`.

## Pour Arthy : les calques

Dossier `personnages/calques/`, **même gabarit 64 × 64 que les skins** (`docs/art/gabarit-skin-64.png`), ou 128 / 256 px.
Les 49 fichiers actuels sont provisoires, faits par le script `outils/generer_calques.py`. Pour en remplacer un, enregistrer
le sien **sous le même nom** : le script ne l'écrasera pas.

| Fichiers | Couleur | Contenu |
|---|---|---|
| `corps_m`, `corps_f` | **en gris clair**, teinté par la couleur de peau | corps nu, ombres, nez, bouche |
| `visage_1` à `4` | telle quelle, translucide | nuances posées sur la peau |
| `yeux`, `iris` | blanc tel quel ; iris **en gris**, teinté | |
| `sourcils_1` à `4`, `cheveux_1` à `12`, `barbe_1` à `6` | **en gris**, teintés par la couleur des cheveux | les volumes vont sur les calques capuche et veste |
| `calvitie_1` à `3` | n'importe laquelle | gomme : les cheveux disparaissent là où elle est opaque |
| `marque_1` à `7` | telle quelle | cicatrices, tatouages |
| `sous_vetements_m`, `sous_vetements_f` | telle quelle | |
| `vet_<objet>` | telle quelle | un fichier par vêtement, au nom de l'objet en minuscules : `vet_item_vet_tuniquetoile` |

Ordre d'empilement : corps, visage, yeux, marques, sous-vêtements, braies, sabots, tunique, ceinture, sourcils, barbe, cheveux,
chaperon.

Ajouter une coiffure : déposer `cheveux_13.png`, puis ajouter son nom **à la fin** de la liste « coiffures » de
`donnees/p14_apparence.json` (les personnages enregistrés retiennent un numéro : ne jamais insérer au milieu).

Voir le résultat sans jouer :
`godot --rendering-method gl_compatibility res://outils/vitrine/vitrine.tscn -- --sortie f.png --jeu apparences` (ou `tenues`).

## Technique

- L'apparence est un **code de 25 signes** (`app_m1032…`) qui circule à la place du nom de la skin : les autres joueurs
  recomposent l'image chez eux, rien de plus à envoyer. `scripts/commun/apparence.gd` : écrire, lire, valider, composer.
- Le serveur ne croit que les traits choisis à la création ; vêtements, âge, corpulence et taille enregistrée viennent de
  lui (`scripts/serveur/p14_apparence.gd`). Un code malformé donne un corps ordinaire.
- Client : `Personnage.changer_skin()` remplace l'image, la largeur des membres, la taille et le sac sans refaire le
  personnage ; `scripts/client/editeur_apparence.gd` sert à l'accueil, chez la barbière et à `/mj miroir`.
- Réglages : `donnees/p14_apparence.json`. Tests : `tests/test_apparence` (67).

## Pas encore fait

- Villageois, gardes et robots portent encore des skins complètes (les PNJ viendront plus tard).
- Cheveux et barbe ne poussent pas tout seuls.
- Le métier de barbier pour les joueurs.
