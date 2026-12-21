# Construction

Phase A faite le 21 décembre 2026 : plans tout faits, chantiers, ouvriers PNJ, murs et étages.
Tests : `tests/test_construction.gd` (78 vérifications) et la partie « Construction » de `tests/test_client.gd`.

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
| Remise en clayonnage | 4 x 4 m | 20 | 416 h | ~12 h réelles |
| Cabane en chaume (2 lits) | 6 x 4 m | 26 | 872 h | ~1 jour réel |
| Grenier à échelle (2 niveaux) | 4 x 4 m | 32 | ~1200 h | ~1,4 jour réel |
| Maison à étage (4 lits) | 6 x 6 m | 56 | ~2500 h | ~3 jours réels |

Un ouvrier travaille de 6 h à 18 h (heures de jeu), et un jour de jeu dure 20 minutes. Plusieurs ouvriers vont
plus vite. Tout se règle dans `reglages` : `facteur_duree` (4 aujourd'hui), les horaires, la fatigue des joueurs.

## Comment ça se passe en jeu
1. **Tab > Plans > Poser…** : le fantôme du bâtiment apparaît, vert ou rouge. La molette tourne d'un quart de tour,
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
   - on marche sur le sol fini ; E près de l'escalier ou de l'échelle pour monter ou descendre ;
   - à l'étage, on ne marche que sur les planchers ;
   - en vue de dessus, l'étage du dessus et le toit s'effacent quand on est dedans ;
   - c'est un abri contre le froid ;
   - les lits du plan logent des villageois ;
   - on peut y poser ses meubles.
   Le propriétaire peut abandonner un chantier : il récupère les matériaux qui n'ont pas servi.

**MJ** : `/mj chantier` (état), `/mj chantier avancer 50`, `/mj chantier materiaux`, `/mj chantier finir`.

## Limites connues (à traiter ensuite)
- **Les villageois passent à travers les murs** : il leur manque la recherche de chemin. Les murs n'arrêtent que les
  joueurs.
- **Pas d'objet « Plan »** : les plans sont pour l'instant connus de tous. L'objet Plan viendra avec l'atelier
  d'architecte (phase C).
- **Pas de démolition**, pas de réparation des bâtiments.
- **Modèles provisoires**, dessinés par le code (`scripts/client/formes_batiments.gd`). Un modèle Blender du même
  nom pourra les remplacer.
- **Les sols suivent le point le plus haut du terrain** : sur une pente, le soubassement de pierre se voit.

## Ensuite
- **B. Agrandissements façon Palia** : ajouter des modules à un bâtiment fini (une pièce, un étage).
- **C. Atelier d'architecte** : l'éditeur « créatif » qui assemble les modules sur la grille et produit l'objet Plan.
