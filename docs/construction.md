# Construction

Phases A, B et C faites le 21 décembre 2026 : plans tout faits et dessinés, chantiers, ouvriers PNJ, murs et
étages, agrandissements, chemin des villageois autour des murs.
Tests : `tests/test_construction.gd` (121 vérifications) et les parties « Construction » et « Éditeur de plans » de
`tests/test_client.gd`.

## Décisions (Cédric et Arthy, 21 décembre)
- **Pas de blocs à la Minecraft** : des **modules** (pans de mur, planchers, toits, pignons, escaliers…).
- **Grille de 2 m**, **3 m par étage**.
- **Plan** : on le pose en transparence, on apporte les matériaux, et les **ouvriers PNJ** travaillent.
  En phase C, l'atelier d'architecte produira des plans au même format ; en attendant, des plans tout faits.
- **Durées en jours de jeu**, mais longues : plusieurs jours réels selon la taille du bâtiment.
- **Les ouvriers travaillent hors connexion** : le serveur tourne en continu.
- **Sans compétence** : terre battue, chaume, clayonnage, échelle.
- **Modèles 3D : Cédric ou Claude** (pas Arthy). **Architecture : Cédric.**

## Les modules (`donnees/construction.json`, produit par `outils/generer_plans.py`)

| Famille | Modules | Compétence | Matériaux (par module) |
|---|---|---|---|
| Sols | terre battue · plancher · plancher à trappe | — · Menuiserie | — · 4 planches + 1 poutre |
| Murs (plein, fenêtre, porte) | clayonnage (plein, porte) · bois · pierre | — · Travail du bois · Taille de pierre | 4 bois + 3 fibres · 2 poutres + 3-4 planches · 10-14 pierres + 1-2 poutres |
| Accès à l'étage | escalier · échelle | Menuiserie · — | 6 planches + 2 poutres · 3 bois + 1 corde |
| Pignons | clayonnage · bois | — · Travail du bois | |
| Toits | chaume · tuiles | — · Assemblage de charpente | 1 poutre + 6 seigle + 2 fibres · 1 poutre + 1 planche + 10 tuiles |

Les **tuiles** se vendent chez Berthe (2 bronze), le **seigle** du chaume se cultive.

## Les plans tout faits

| Plan | Taille | Modules | Travail (avec le réglage actuel) | Un ouvrier seul |
|---|---|---|---|---|
| Remise en clayonnage | 4 x 4 m | 20 | 73 h | ~2 h réelles |
| Cabane en chaume (2 lits) | 6 x 4 m | 26 | 153 h | ~4 h réelles |
| Grenier à échelle (2 niveaux) | 4 x 4 m | 32 | ~210 h | ~6 h réelles |
| Maison à étage (4 lits) | 6 x 6 m | 56 | ~440 h | ~12 h réelles |

Un ouvrier travaille de 6 h à 18 h (heures de jeu), et un jour de jeu dure 20 minutes. Plusieurs ouvriers vont
plus vite. Tout se règle dans `reglages` : `facteur_duree` (0,7 depuis le 28/12 ; il était à 4, jugé trop long en test), les horaires, la fatigue des joueurs.

## Comment ça se passe en jeu
1. **B > Plans > Poser…** (sur sa parcelle, voir `parcelles.md`) : le fantôme du bâtiment apparaît, vert ou rouge. La molette le tourne par crans de 15°,
   E pose. Refus expliqués : village, pente (1,6 m de dénivelé au plus), humidité, arbre à abattre, autre construction.
2. **E sur le chantier** : avancement, étape en cours, matériaux qui manquent ; « Déposer des matériaux ».
3. **Étapes** : à chaque étage les sols, puis les murs, puis l'accès à l'étage ; on passe à l'étage suivant ;
   pignons et toit en dernier. Un module prend ses matériaux quand on le commence.
4. **« Travailler »** : on travaille en continu jusqu'à ce qu'on bouge ou qu'on soit épuisé. Une compétence élevée
   va plus vite (niveau 80 : trois fois plus vite). Sans la compétence d'une étape, le jeu dit laquelle il faut.
5. **Ouvriers** : recruter un villageois et lui donner un métier :
   - **Manœuvre** : terre, chaume, clayonnage, échelle ;
   - **Charpentier** : tout le bois et les toits de tuiles ;
   - **Maçon** : la pierre.
   Ils travaillent le jour sur les chantiers de leur maître, même s'il n'est pas connecté. Une fois par jour de jeu,
   le maître connecté est prévenu s'ils attendent des matériaux ou une compétence.
6. **Bâtiment fini** :
   - les murs arrêtent les joueurs, la porte laisse passer ;
   - on marche sur le sol fini ; **un escalier se monte et se descend en marchant** (sans touche) ; E près d'une échelle pour monter ou descendre ;
   - à l'étage, on ne marche que sur les planchers ;
   - en vue de dessus, l'étage du dessus et le toit s'effacent quand on est dedans ;
   - c'est un abri contre le froid ;
   - les lits du plan logent des villageois ;
   - on peut y poser ses meubles.
   Le propriétaire peut abandonner un chantier : il récupère les matériaux qui n'ont pas servi.

**MJ** : `/mj chantier` (état), `/mj chantier avancer 50`, `/mj chantier materiaux`, `/mj chantier finir`.

## Phase C : la table d'architecte et l'objet Plan
- La **table d'architecte** est au village, près des maîtres. Avec E, on ouvre l'**éditeur** :
  - vue de dessus, un étage à la fois (rez-de-chaussée, étages 1 et 2), 8 x 8 cases au plus ;
  - clic gauche pour poser le module choisi : un sol au milieu d'une case, un mur sur un côté ; clic droit pour
    effacer ; R pour tourner un escalier ou une échelle ;
  - **toits automatiques**, un par partie du bâtiment (voir « Éditeur du 29/12 ») ;
  - aperçu 3D, bilan des matériaux et des heures, liste des erreurs.
- **Règles** (`Batiments.erreurs_plan`, communes à l'éditeur et au serveur) :
  - un mur borde un sol ; un plancher a quelque chose en dessous ;
  - un escalier laisse le vide au-dessus ; une échelle monte par une trappe ;
  - un toit couvre des sols ; deux modules ne se superposent pas ;
  - il faut au moins une porte au rez-de-chaussée.
- **Talent** : sans **Architecture**, un plan reste simple (un niveau, 6 cases au plus). Architecture demande
  Intellect 4 (GDD v0.3).
- **Coût** : 1 toile par plan. Le plan devient un **objet** du sac. Il se pose (B > Plans), se donne et s'échange ;
  on peut le poser plusieurs fois.

## Phase B : agrandir ou modifier un bâtiment
- E sur un de ses bâtiments finis > « Agrandir ou modifier… » ouvre le même éditeur sur le bâtiment.
  - « + ouest / est / nord / sud » ajoute une rangée de cases ; on pose de nouvelles pièces, un étage, une porte à la
    place d'un mur…
  - Ce qui est déjà bâti et reste dans le plan est **gardé**, y compris les pans de toit et les pignons qui ne
    changent pas. Ce qu'on retire est **démoli** (matériaux perdus).
  - Le bâtiment repasse en chantier pour le neuf.
- Refus si le terrain monte au-dessus du sol fini (l'extension serait enterrée), s'il descend trop, s'il est humide,
  ou si une autre construction ou un arbre gêne.

## Chemin des villageois
Les murs arrêtent aussi les villageois. Quand un bâtiment barre la ligne droite, ils calculent un chemin qui le
contourne et passe par les portes (`Batiments.chemin` : recherche A* de Godot sur une grille de 25 cm, refaite
toutes les 4 secondes au plus).

## Limites connues (à traiter ensuite)
- **Pas de démolition complète** ni de réparation (on démolit des modules en modifiant le plan).
- **Pas de toit à quatre pans** (en croupe).
- **Plans dessinés** : sur la version web, le dessin fonctionne aussi, mais la grille est petite sur téléphone.
- **Modèles provisoires**, dessinés par le code (`scripts/client/formes_batiments.gd`). Un modèle Blender du même
  nom pourra les remplacer.
- **Les sols suivent le point le plus haut du terrain** : sur une pente, le soubassement de pierre se voit.

## Ensuite
- **B. Agrandissements façon Palia** : ajouter des modules à un bâtiment fini (une pièce, un étage).
- **C. Atelier d'architecte** : l'éditeur « créatif » qui assemble les modules sur la grille et produit l'objet Plan.


## Nuit de Noël (branche `annexe-noel`)

- **Escaliers praticables** : un escalier bâti est une rampe (scripts/commun/batiments.gd, `rampes`) ; on y entre par
  la première marche, on monte en marchant et on arrive à l'étage du dessus ; on redescend par le haut. On ne monte
  pas par le côté. Règle de l'éditeur : il faut un sol devant la première marche. Les escaliers des remparts de la
  capitale utilisent le même mécanisme. Depuis le 30/12, l'escalier d'une maison fait **3 m de long** (au lieu de 2) : il
  part 1 m avant sa case, avec un sol sous les marches et deux mains courantes ; laisser cette place libre.
- **Nouveaux matériaux** (palette de l'éditeur, une ligne par matière : plein, fenêtre, porte) : colombage (pans de
  bois et torchis, croix de Saint-André), brique, pierre de taille, rondins ; pignons assortis ; **toit de bardeaux** ;
  sols **pavé** et **dallé**. Nouvel objet : brique (Berthe en vend). Le toit automatique de l'éditeur prend le pignon
  de la matière des murs du dernier étage.
- **Vitrine d'assets** : `godot --rendering-method gl_compatibility res://outils/vitrine/vitrine.tscn -- --jeu murs
  --sortie murs.png` (ou `--jeu sols`) rend les modèles seuls, pour les contrôler.

## Éditeur du 29/12 (lot 4)

- **Ouvertures** : vitrine, comptoir à volet et auvent, grande baie, pour les sept matières.
- **Demi-cases** : un sol coupé en diagonale, avec son mur en biais.
- **Terrasses et halles** : portique, portique à garde-corps, garde-corps.
- **Cloison** de 10 cm. **« Murs tout autour »** ferme la pièce d'un clic.
- **Plusieurs toits** : chaque partie du bâtiment (corps principal, aile basse) a le sien ; on règle sa matière, sa forme (deux pans, un
  pan, sans toit), son sens et sa **pente au curseur** : chaume 40° au moins, tuile 25°, bardeaux 20°, 55° au plus. Les versants se
  raccordent entre eux.
- Tests : `tests/test_architecte.gd`.
