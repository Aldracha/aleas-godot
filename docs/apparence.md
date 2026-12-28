# Apparence des personnages (lot 4)

À l'accueil, on compose son personnage : un corps en sous-vêtements (peint par Arthy, 256 px) et des calques empilés. Les
vêtements portés se voient, les cheveux grisonnent, la silhouette suit l'alimentation. Les **skins complètes ont été
retirées** le 28/12 (décision de Cédric et Arthy) : joueurs, PNJ, robots, brigands et gardes sont tous composés.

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

L'aperçu montre une **toise** graduée et une silhouette de 1,75 m, pour juger de la taille.

Un personnage déjà enregistré dans une partie **garde son apparence** : ce que propose l'accueil ne sert qu'à la première
arrivée. Un ancien personnage en skin complète reçoit une apparence composée à sa prochaine connexion.

## Corps modelé ou en blocs

Par défaut, les personnages ont de **vrais volumes** (`scripts/client/modele_corps.gd`) : torse, bras et jambes arrondis,
cou, jupe ou bas de tunique qui suit la marche. Le modèle garde le **dépliage du gabarit** : les calques servent tels quels
aux deux. L'interrupteur « Corps en volume », à l'accueil, revient aux blocs pour comparer. Au-delà de 25 m, une version
allégée prend le relais.

## Ce qui évolue

- **Vêtements portés** : tunique, tunique de Veilleur, gambison, robe, pourpoint, tablier, braies, sabots, bottes, chaperon,
  coiffe, capuche, ceinture ; sur le dos, besace, sac de toile, sac de cuir, hotte. `donnees/p15_vetements.json` pour les
  nouveaux ; les tissus ont des teintures (`teintures` dans `donnees/p14_apparence.json`).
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

Dossier `personnages/calques/`, gabarit des skins Minecraft en **256 × 256 px** (64 et 128 marchent aussi). Tes deux corps
(`personnages/sources/corps_m_arthy.png`, `corps_f_arthy.png`) sont dans le jeu : `outils/importer_corps.py` en fait les
calques teintables `corps_m` et `corps_f`. Les 60 autres calques sont provisoires, faits par `outils/generer_calques.py`.
Pour en remplacer un, enregistrer le sien **sous le même nom** : le script ne l'écrasera pas.

| Fichiers | Couleur | Contenu |
|---|---|---|
| `corps_m`, `corps_f` | **en gris clair**, teinté par la couleur de peau | corps nu, ombres, nez, bouche |
| `visage_1` à `4` | telle quelle, translucide | nuances posées sur la peau |
| `yeux`, `iris`, `traits_f`, `regard_m`, `regard_f` | tels quels ; iris **en gris**, teinté | yeux, cils, nez et bouche |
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

- L'apparence est un **code de 27 signes** (`app_m1032…`) qui circule à la place du nom de la skin : les autres joueurs
  recomposent l'image chez eux, rien de plus à envoyer. `scripts/commun/apparence.gd` : écrire, lire, valider, composer.
- Le serveur ne croit que les traits choisis à la création ; vêtements, âge, corpulence et taille enregistrée viennent de
  lui (`scripts/serveur/p14_apparence.gd`). Un code malformé donne un corps ordinaire.
- Client : `Personnage.changer_skin()` remplace l'image, la largeur des membres, la taille et le sac sans refaire le
  personnage ; `scripts/client/editeur_apparence.gd` sert à l'accueil, chez la barbière et à `/mj miroir`.
- Réglages : `donnees/p14_apparence.json`. Tests : `tests/test_apparence` (69).

## Pas encore fait

- Cheveux et barbe ne poussent pas tout seuls.
- Le métier de barbier pour les joueurs.
