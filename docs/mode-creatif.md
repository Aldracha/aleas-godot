# Mode créatif

Un éditeur pour composer la ville, ses bâtiments et ses habitants. On y vole librement, sans faim, sans ressources et sans
serveur. **Le jeu n'est pas touché** : on travaille sur une copie, dans un fichier à part.

Accueil → **Mode créatif** (ou `Aleas.exe -- --creatif`).

## Les projets

- **Copie de la capitale** : toute la ville du jeu (maisons, remparts, tours, portes, objets des rues), prête à être modifiée.
- **Terrain sans la ville** : la même vallée, avec les rues pavées seulement.
- **Carte vierge** : une carte neuve de 1 km, sans rien dessus, pour dessiner une autre région. Quatre départs : plaine,
  collines, île, montagnes. Trois climats (tempéré, froid, aride), plus ou moins de bois. Le sol (herbe, roche, sable au bord
  de l'eau) se pose tout seul selon la pente.
- **Retoucher le val** : la vraie carte du jeu, avec sa ville et ses gens. On y ajoute du relief, de l'eau, des chemins, des
  mines, et des passages vers d'autres cartes. La ville elle-même n'est pas dans le projet.
- **Mettre une carte en jeu** : menu « Projet ». Elle devient une vraie région, où l'on va à pied depuis le val :
  `docs/cartes.md`.
- Un projet = un fichier `.json`, enregistré tout seul toutes les 20 s et à la sortie. Il est rangé dans le dossier de données
  du jeu **et** dans `creations/`, à côté de `Aleas.exe` : c'est ce dossier qu'on se passe pour partager un projet.
- « Ranger dans mes modèles » garde une maison meublée, un mur ou un groupe d'objets pour les reposer dans n'importe quel projet.

## Se déplacer

| | |
|---|---|
| Bouton droit tenu | regarder |
| Z Q S D | avancer, reculer, de côté |
| E ou Espace / A | monter / descendre |
| Maj | vite ; bouton droit + molette règle la vitesse |
| V | se promener à pied (on monte les escaliers, on parle aux habitants) |
| H, Tab | cacher l'interface, le catalogue |

## Le catalogue

Chaque objet a son image 3D ; en la survolant, l'objet tourne en grand. On clique l'image, puis l'endroit : le sol, une table,
un mur. Molette ou R : tourner. Ctrl+molette : hauteur. Alt+molette : taille. Contre un mur, un meuble s'adosse tout seul.

Un objet posé se choisit d'un clic, se fait glisser, ou se pousse par les **trois flèches** (gauche-droite, haut-bas,
avant-arrière) ; **T** montre les anneaux pour le tourner et le pencher.

## Murs de maison

- On **tire** un mur, clic par clic ou bouton enfoncé. Il se remplit de panneaux de 2 m ; la longueur s'affiche pendant qu'on
  tire (« 7 m : 3 panneaux + 1 m »). Le reste est coupé dans le modèle et refermé. S'il ne manque que quelques centimètres
  (moins de 35), les panneaux s'étirent un peu, sans morceau en plus.
- Un poteau ou une chaîne de pierres se met à chaque angle.
- Trois angles puis le premier point : la maison se ferme d'équerre, avec son sol, ses étages et ce qu'on a choisi dans
  « Dessus ». Toutes les formes ont un toit.
- « Fenêtre », « Vitrine », « Porte », « Panneau plein »… : on clique ensuite les panneaux à changer. **Marche aussi sur les
  bâtiments de la ville.**
- Un mur commencé **sur le plancher d'une maison** devient une cloison de cette maison.
- Mur choisi : boules jaunes aux angles pour l'étirer ; à droite, matières, étages, sol, toit, pente, portes ouvertes.

### Toits et terrasses

Maison choisie, à droite, **« Dessus »** : toit de tuiles, de bardeaux, de chaume, terrasse, ou rien.

- **Forme du toit** : un pan par mur (toutes les formes : en L, en T, à huit côtés…), deux pans et deux pignons (rectangle), un
  seul pan. « Pignon ou pan de toit », dans « Murs de maison », change un mur à la fois.
- **Pente**, et **« Coupé à plat à »** : le toit s'arrête à cette hauteur, avec une plateforme au milieu. Utile sur une grande maison,
  où un toit entier monte très haut.
- **Terrasse** : garde-corps en bois, muret, créneaux ou aucun. « Sans mur » ôte un morceau de garde-corps (l'arrivée d'un
  escalier), « Garde-corps » le remet.

### Des étages différents

- **« Séparer l'étage du haut »** : le dernier étage devient une maison à lui, posée sur l'autre, avec ses fenêtres et ses meubles.
  Ses murs se tirent seuls. Ce qui dépasse dessous devient une **terrasse** (ou un toit bas, au choix dans « Dessus »).
- **« Ajouter un étage à part »** : un étage de plus, au même contour, à tirer ensuite. Le toit monte avec lui.
- Tracer une maison fermée **sur une terrasse** fait aussi un étage à part.
- « Régler », en haut de la fiche, passe d'un étage à l'autre. Déplacer, copier ou supprimer la maison du bas emporte tout.
- **« Sans mur »** et **« Garde-corps »** ouvrent un panneau : préau, balcon, galerie. Une poutre et des poteaux portent le dessus.
- **Maj + clic** avec un panneau change tout le côté, à cet étage.

### Tous les morceaux du kit

Au-dessus des cartes, des boutons rangent le rayon par familles.

- **Murs, portes et fenêtres du kit** : 17 formes à cliquer sur un panneau, avec leurs réglages au-dessus des cartes. Matière (celle du
  mur, ou une autre), battant, encadrement de bois ou de pierre, volets, auvent. Écharpes, claire-voie, arcade, arche, porte en
  retrait… Elles vont aussi dans les bâtiments de la ville. Un morceau coupé ne prend que les murs sans ouverture.
- **« Étage qui avance »** : un clic sur un mur, à l'étage, et tout ce côté avance de 0,25 à 2 m ; reclique, il recule. Planchers, angles
  et toit suivent, sur toutes les formes. Les étages du dessus avancent avec lui, et peuvent avancer encore. Dessous : un arrondi avec
  ses aisseliers, ou des consoles ; au-dessus d'une porte ou d'une fenêtre, toujours des consoles.
- **« Porte et balcon »** : balustres ou croisillons ; deux balcons voisins n'en font qu'un.
- **« Angles »**, dans la fiche de la maison : poteau de bois ou chaîne de pierre, fins ou gros, ou aucun. Boule jaune choisie : cet angle seul.

### Pièces de bâtiment, une par une

Les 176 pièces du kit sont au catalogue. Dans « Pièces de bâtiment », elles **s'emboîtent** : murs bout à bout ou d'équerre, angles, planchers,
encorbellements, balcons, fenêtres et portes dans leur mur, étages. Elles se calent sur une autre pièce, sur une maison tracée ou sur un
bâtiment. **Alt** tenue, ou « Aimant » éteint : pose libre. Viser un mur avec un mur le pose par-dessus.

**« Cheminée (foyer et hotte) »**, rayon Lumières : un foyer à adosser à un mur. « Conduit de cheminée, un étage » le prolonge à chaque
niveau ; la souche du toit est au rayon Pièces.

**« Lucarne à poser sur un toit »** et les cheminées se tournent vers le bas de la pente ; la lucarne se taille à la pente du toit et prend la
couleur de ses tuiles.

## Escaliers

- **Grand escalier du kit** (4,35 m, à sa vraie taille), **escalier court** (3 m) et **escalier de meunier** (2 m) dans le même
  style, échelle, escaliers de pierre.
- Ils se posent comme un objet. Dans une maison, **le plancher de l'étage s'ouvre tout seul au-dessus** et se referme si on
  retire ou déplace l'escalier.
- Dans un bâtiment fait de cases, l'escalier se cale sur les cases : l'ouverture prend 1 case (court) ou 2 (grand).

## Mes modèles 3D

Ajouter ses propres objets, panneaux de mur, portes, clôtures et outils faits dans Blender, ou refaire un objet du jeu : voir
[modeles-3d.md](modeles-3d.md).

## Animaux

Rayon « Animaux » : toutes les bêtes du jeu, plus l'alpaga, le cheval blanc et deux chiens. Elles bougent sur place ; « Va et
vient » les fait se promener autour de leur place.

## Murs, murets et remparts

Rayon « Murs et remparts » : muret, murs de moellons, de pierre taillée, de briques, enduit, mur d'enceinte, rempart,
palissade, clôture, claie, grille, haie ; et six passages, du portillon à la porte fortifiée avec herse et tours. On clique chaque angle. Un mur choisi
montre des boules (angles) et des cubes (portes) à faire glisser ; à droite, hauteur, épaisseur, créneaux, tours, chemin de
ronde. Les remparts de la capitale se modifient de la même façon.

## Routes, chemins et places

- Rayon « Routes et chemins » : rue pavée, dalles, gravier, chemin de terre, chemin de charrettes (herbe entre les roues),
  sentier, chemin boueux, piste de sable, et « Effacer : remettre l'herbe ».
- On **dessine d'un trait, bouton enfoncé**, ou point par point (clic droit ou Entrée pour finir). La route se peint sur le
  terrain pendant qu'on la trace. Revenir au premier point fait une **place**.
- Un bout s'accroche tout seul à une route voisine (Alt tenue : non). Maj : angles réguliers.
- Largeur, tracé souple ou à angles arrondis, bordure (pierres taillées, cailloux, rondins) ; la bordure s'ouvre aux croisements.
- Une route choisie montre des boules jaunes à faire glisser et des boules blanches pour ajouter un point. « Passer dessus »,
  « Passer dessous » règlent les croisements.
- **Poser un pont** : quand la route traverse l'eau, un pont se met dans l'axe, à la bonne longueur (de pierre pour une rue
  pavée ou dallée, de bois sinon).
- **Les rues, la place et les chemins du jeu sont des routes comme les autres** : on clique dessus pour les reprendre. Un projet
  commencé avant cette version les retrouve en s'ouvrant.
- Les arbres et les rochers sur le passage s'enlèvent ; ils reviennent si on annule.

## Relief

Rayon « Relief ». Bouton enfoncé, le pinceau agit sous le rond ; **Alt + molette** règle sa largeur, la barre d'options sa force
et la douceur de son bord.

| | |
|---|---|
| Monter, Creuser | le sol monte ou descend tant qu'on tient le bouton ; Ctrl fait l'inverse |
| Aplanir | à la hauteur du premier clic, ou à une hauteur fixe |
| Adoucir, Bosseler | arrondir une crête, casser un sol trop lisse |
| Pente | on appuie au départ, on tire, on lâche à l'arrivée : une rampe régulière entre les deux hauteurs |
| Comme avant | rend le sol de départ |
| Peindre | herbe, roche, terre, sable, gravier… ; « Naturel » rend le sol d'origine |

Les maisons (avec leurs meubles), les routes, les arbres, les objets et les gens montent et descendent avec le sol.

## Rivières, lacs et douves

- Rayon « Eau » : ruisseau, rivière, fleuve, étang, lac, douves. On dessine **comme un chemin**, d'un trait ou point par point.
- L'eau creuse son lit et **descend toujours** : sur une pente raide, elle fait des rapides. Tracée de bas en haut, elle coule
  quand même vers le bas. Un bout qui finit dans une autre eau la rejoint.
- Un lac et des douves se referment tout seuls et sont de niveau. Une île se sculpte dedans avec « Monter ».
- On clique l'eau pour la reprendre : points à faire glisser, largeur, profondeur, berges (douces, normales, raides), niveau.
- Une route qui traverse l'eau garde son bouton « Poser un pont ».
- Déplacer ou retirer une rivière rend le sol qu'elle avait creusé.

## Mines

- Rayon « Mines » → **Entrée de mine**, au pied d'une pente : elle se tourne toute seule vers la montagne (molette pour la
  tourner). Sur un terrain plat, une butte se lève derrière.
- La vue passe alors **sous terre**. On trace **galeries, galeries à rails, boyaux, salles et cavernes comme des murs**, angle par
  angle. Ce qui se touche communique tout seul. Ctrl + molette : descendre ou monter ; l'aide dit combien de roche il reste au-dessus.
- Étais, lanternes et rails se mettent seuls ; ils s'ôtent dans le panneau de droite. Six filons à poser sur les parois, et tous
  les objets du catalogue.
- Un message prévient si deux galeries se touchent à des hauteurs différentes, si c'est trop raide, ou si la voûte perce le sol.
- « Sous terre », dans la liste en haut, y ramène à tout moment. **V** : s'y promener ; on entre et on sort par la bouche.
- **Plusieurs niveaux** : une galerie peut passer sous une autre, ou sous une salle, sans la rejoindre, s'il reste un peu de roche
  entre les deux ; un message prévient quand elles sont trop près. Un tunnel en lacets ou en colimaçon mène de l'une à l'autre.
  Jusqu'à six niveaux.
- Ce qui passe au-dessus s'efface pendant qu'on trace en dessous. « Montrer » (au-dessus des cartes) cache les niveaux du haut.
- **Un tunnel qui monte** : clique un point, puis « Sol à », ou « Descend de » en négatif pour l'entrée. Avec une entrée de chaque
  côté, il traverse la montagne.
- **Des chemins sous terre** : terre battue, gravier, pavés, dalles ou sable, tracés sur le sol d'une galerie ou d'une caverne. Ou, plus
  vite : choisir une galerie, une salle ou une entrée, puis « Y poser un chemin ». Ils suivent la pente et gardent leur place si l'on
  change la hauteur de la galerie. Un clic choisit le chemin ; un second, la galerie en dessous.

## Bâtiments

- « Nouveau bâtiment » ouvre la table d'architecte, sans limite de ressources.
- « Aménager l'intérieur » ôte le toit et les étages du dessus. Ce qu'on y pose appartient au bâtiment et le suit partout.
- Sept bâtiments déjà meublés servent d'exemple dans « Modèles » : taverne, forge, maison, échoppe, corps de garde, chapelle,
  table dressée.

## Personnages

Rayon « Personnages » → l'atelier : corps, visage, coiffure, couleurs, vêtements, objet en main, posture, nom, métier, phrases
qu'il lance aux passants et **dialogues à choix**, qu'on essaie aussitôt. V pour se promener, E pour lui parler.

## Ce que le mode créatif ne fait pas (encore)

- Une **copie de la capitale** ne remplace pas encore la ville du jeu (gardes, marchés, parcelles et prix en dépendent). Une carte
  vierge ou des retouches du val, si : `docs/cartes.md`.
- On travaille seul sur un projet ; à deux, on se passe le fichier.
- Terrasses, étages à part, étages qui avancent et panneaux ôtés vont dans les maisons qu'on trace, pas dans les bâtiments tout faits.

## Pour le code

- `scenes/creatif.tscn`, `scripts/client/creatif/` : `creation.gd` (le projet, ses éléments, l'historique, les fichiers),
  `creatif.gd` (gestes et outils), `vue_creation.gd` (ce qu'on voit et ce qu'on touche), `formes_murs.gd` (murs et remparts),
  `formes_maison.gd` (murs de maison), `toits.gd` (où les pans se rencontrent), `formes_toit.gd` (toits, terrasses, garde-corps), `panneaux_kit.gd` (formes de mur, balcons, angles), `encorbellement.gd` (étages qui avancent), `aimant.gd` (pièces qui s'emboîtent, lucarnes), `routes.gd` (tracé des routes), `sol_creation.gd` (les peint sur le terrain), `relief_creation.gd` (le sol : ce qu'on sculpte, puis ce que l'eau creuse), `eaux.gd` (niveau et lit des rivières), `mines.gd` et `vue_mines.gd` (galeries), `outils_terrain.gd` (pinceaux, tracés d'eau et de mines), `carte_neuve.gd` (cartes vierges), `formes_creation.gd` (objets), `interface_creatif.gd`, `vignettes.gd`, `atelier_pnj.gd`.
- `outils/generer_creation.py` écrit le catalogue (`donnees/p26_creation.json`) ; `outils/vitrine/modeles.tscn` écrit les
  modèles fournis (`donnees/p27_modeles.json`).
- `outils/textures_routes.py` fait les sols de dalles, de gravier et de boue (`monde/textures/`).
- Essais : `tests/test_creatif.tscn`, `tests/test_terrain.tscn`, `tests/test_toits.tscn`, `tests/test_morceaux.tscn`. Captures : `outils/vitrine/creatif.tscn -- --suite "…"`, `outils/vitrine/murs.tscn`.
