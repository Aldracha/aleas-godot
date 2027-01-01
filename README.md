# Aléas — prototype Godot (phase 0)

Survie, gestion et jeu de rôle **multijoueur**, dans l'univers d'Arche.
Projet de Cédric (développement) et Arthy (art, lore). Version simplifiée d'Aléas 3.0 :
on quitte Unreal pour Godot, en gardant le multijoueur.

Ce dépôt contient la **phase 0** : quatre tests techniques pour vérifier les choix avant de construire le jeu.
Tests : [`docs/tests.md`](docs/tests.md). Héberger sur son PC : [`docs/heberger-sur-mon-pc.md`](docs/heberger-sur-mon-pc.md). Feuille de route et branches : [`docs/feuille-de-route.md`](docs/feuille-de-route.md). Bilans : [`docs/phase0.md`](docs/phase0.md) (tests techniques) et [`docs/palier1.md`](docs/palier1.md) (talents, construction, villageois, économie).

## Jouer

- **Dans le navigateur** (mode local avec robots) : la version web est publiée sur la branche `gh-pages`.
- **Sur PC**, ouvrir le projet dans **Godot 4.8** (version standard, pas .NET), puis F5.
  Sur PC, l'accueil propose aussi « Héberger une partie » (port 9080) : un autre PC du réseau local
  peut alors « Rejoindre » avec `ws://ADRESSE-DU-PC:9080`.

Commandes : ZQSD / flèches pour marcher, Maj pour courir, E pour interagir, Tab pour l'inventaire, F pour l'artisanat (arbre de création), B pour bâtir, K pour le personnage et les talents,
C pour s'asseoir, G pour les émotes, vue à la première personne, la souris tourne la tête (Alt pour libérer le curseur ; V, 3e personne, pour le MJ), Entrée pour parler (`/ch` chuchoter, `/c` crier, `/me` action, `/hrp` hors jeu,
`/saluer`, `/danser`…), F10 pour le mode MJ (`docs/mode-mj.md`), clic droit glissé ou A/R pour tourner la caméra,
molette pour le zoom, F3 pour les performances. La fiche personnage (K) montre les 7 attributs (`docs/attributs.md`), l'équipement, l'âge,
la température, les réputations et la foi. L'accueil sert aussi à créer son personnage : apparence (avec aperçu),
âge, répartition des attributs. Sons de synthèse, réglables dans le menu (`docs/sons.md`).
Construction : B > Plans > Poser…, puis E sur le chantier (`docs/construction.md`).
Parcelles : P, ou la carte ; on ne bâtit que chez soi (`docs/parcelles.md`). Espace pour sauter, clic gauche pour frapper ou bander l'arc
(`docs/chasse-et-eau.md`). Apparence composée, vêtements visibles, barbière (`docs/apparence.md`). Poids et sacs (`docs/charge.md`),
élevage et montures (`docs/elevage.md`).
Capitale fortifiée et gardes (`docs/capitale.md`), faune, créatures, brigands, chasse (`docs/faune.md`),
lettres, boîtes aux lettres et cartes, touche M (`docs/courrier.md`).
Nuit du 29/12 : portes et clés (`docs/portes.md`), dépouilles et torches (`docs/corps-et-lumieres.md`), grottes et métaux
(`docs/mines.md`), tableaux et tapis (`docs/art.md`), mobilier (`docs/meubles.md`), nouvelle carte (`docs/carte-val.md`), corps, visages et habits des personnages (`docs/corps-aleas.md`), **mode créatif** (`docs/mode-creatif.md`), plusieurs cartes reliées par des chemins (`docs/cartes.md`), **crochetage** (`docs/crochetage.md`), **atelier de couture** (`docs/couture.md`).
Depuis le 1er janvier, le PC utilise le rendu avancé de Godot, avec trois niveaux de graphismes et de l'herbe (`docs/graphismes.md`).
Sur téléphone : manette virtuelle à gauche, boutons à droite, glisser à droite de l'écran pour tourner la caméra.

## Organisation

| Dossier | Contenu |
|---|---|
| `donnees/` | Règles, objets, ressources, recettes en JSON (à remplir depuis les tableurs) |
| `monde/` | Les cartes : « val » (`outils/generer_val.py`), et l'ancienne vallée (`outils/generer_vallee.py`) |
| `personnages/corps_universel/` | Corps, visages, coiffures et tenues ; packs de Quaternius, CC0 (`docs/corps-universel.md`) |
| `personnages/corps/` | Le premier corps (29/12, midi) ; base MakeHuman, CC0 (`docs/corps-aleas.md`) |
| `personnages/calques/` | Corps d'Arthy et calques des personnages composés, 256 px (`docs/apparence.md`) |
| `sons/` | Sons fabriqués par `outils/generer_sons.py` (`docs/sons.md`) |
| `scripts/commun/` | Code partagé client et serveur : données, monde, règles de déplacement, réseau, robots |
| `scripts/serveur/` | Simulation qui fait autorité, vérification des jetons de compte Nakama |
| `scripts/client/` | Affichage : relief Terrain3D, personnages, interface, caméra |
| `rendu/` | Nuanceurs du ciel, de l'eau, de l'herbe et des particules (`docs/graphismes.md`) |
| `tests/` | Tests de la phase 0 (relief, réseau, comptes) |
| `modeles/kits/` | Pièces et matières de la ville ; kits de Quaternius, CC0 (`docs/kits.md`) |
| `addons/terrain_3d/` | Terrain3D 1.1 (licence MIT) |

**Règle de travail** : Claude écrit les scripts ; Cédric et Arthy montent les scènes dans l'éditeur.
On évite de modifier les mêmes fichiers `.tscn` à plusieurs.

## Lancer les modes sans affichage

```bash
godot --headless -- --serveur [--port 9080] [--nakama-cle CLE]   # serveur dédié
godot --headless -- --robot --nom Aubin --adresse ws://hote:9080    # client robot
godot --headless -- --simulation --robots 8 --duree 300             # robots seuls, sans réseau
godot --headless res://tests/test_relief.tscn                       # test 1 : relief serveur = relief affiché
bash tests/test_reseau.sh 60                                         # test 2 : serveur + 8 clients (dont un tricheur)
bash tests/test_comptes.sh                                           # test 3 : comptes Nakama (Nakama requis)
```

## Régénérer la carte, les calques et les sons

```bash
python3 outils/generer_val.py            # la carte, sa ville, ses grottes
python3 outils/generer_calques.py
python3 outils/generer_sons.py
```
