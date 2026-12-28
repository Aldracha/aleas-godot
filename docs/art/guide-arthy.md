# Guide pour Arthy : l'art d'Aléas

Ce guide explique comment tes créations entrent dans le jeu, et ce dont chaque palier aura besoin.

> **Répartition (décidée le 21 décembre)** : Arthy s'occupe du **2D** (skins, pixel art, icônes, textures) et du
> **lore** (GDD). Les **modèles 3D** sont faits par **Cédric ou Claude**, pas par Arthy. L'**architecture** (plans des
> bâtiments, modules de construction) est le domaine de **Cédric**. La section 2 (Blender) s'adresse donc à Cédric.
Pour l'instant, tout ce qui est dans le jeu est **provisoire** : dessiné par du code (personnages) ou fait de
formes simples (arbres, bâtiments). Tes fichiers les remplacent **sans toucher au code**.

## 1. Personnages : des skins au format Minecraft

- Tu connais déjà le format : **64 × 64 px**, la disposition de Minecraft 1.8+. Le **HD fonctionne aussi** (128 ou
  256 px) tant que les proportions restent les mêmes.
- Gabarit annoté : `docs/art/gabarit-skin-annote.png`. Gabarit vierge, à utiliser comme calque de fond :
  `docs/art/gabarit-skin-64.png`.
- Ce que le jeu prend en charge aujourd'hui :
  - le corps complet (tête, corps, bras, jambes) ;
  - les **calques** capuche (ou chapeau) et veste, transparents là où ton PNG l'est (seuil de 50 %).
- Pas encore pris en charge : les manches et le pantalon en calque. Je les ajoute dès que tu en as besoin.
- Le rendu est **net, sans flou** (filtrage « au plus proche ») : le pixel art reste du pixel art.
- Taille dans le jeu : environ 1,84 m pour 32 px de haut. Une tête fait 8 px, soit 46 cm de côté (c'est stylisé).

### Essayer une skin sans rien installer
1. Ouvre le projet dans Godot 4.8, puis la scène `outils/art/visionneuse.tscn`, et appuie sur **F6**.
2. **Glisse ton PNG** sur la fenêtre : ton personnage apparaît aussitôt, tourne sur lui-même et passe par toutes
   les animations (repos, marche, course, coup, assis).

### Essayer une skin dans le jeu, sans Godot (nouveau)
- Lance le jeu, et **glisse ton PNG sur l'écran d'accueil** : il est copié dans le dossier des skins et choisi ;
  l'aperçu tourne à côté du menu « Apparence ».
- Ou dépose tes PNG dans le dossier **`skins`** à côté de `Aleas.exe` (ou bouton « Dossier des skins »), puis
  « Recharger ».
- En multijoueur, la skin part au serveur quand tu rejoins : **les autres joueurs la voient**, sans rien installer.
  Détails et limites (96 Kio, 64/128/256/512 px) : `docs/skins.md`.

### Mettre une skin dans le jeu pour tout le monde (skins officielles)
- Remplacer une skin provisoire : enregistrer ton PNG **sous le même nom** dans `personnages/skins/`.
  - `voyageur.png`, `voyageuse.png` : apparences du joueur au départ ;
  - `robot_0.png` à `robot_3.png` : Bûcheron, Herboriste, Pêcheur, Tisserande (accueil) et villageois ;
  - `veilleur.png` : le Veilleur.
- Ajouter une nouvelle skin : dépose le fichier dans `personnages/skins/` ; elle apparaît d'elle-même dans le choix
  d'apparence (sous son nom de fichier ; le joli nom se règle dans `donnees/skins.json`).
- Convention de nom : minuscules, sans accent ni espace, comme `marchande_berthe.png` ou `garde_cite_1.png`.

### Les calques d'apparence (nouveau, 28 décembre)
Les personnages peuvent maintenant être **composés** : corps, cheveux, barbe, marques et un calque par vêtement. C'est le
même gabarit que les skins. Liste des fichiers, couleurs à respecter et ordre d'empilement : `docs/apparence.md`.

## 2. Objets 3D (Blender) — pour Cédric (ou Claude)

- Format : **glTF 2.0 binaire (.glb)**, exporté depuis Blender (Fichier > Exporter > glTF 2.0).
- Échelle : **1 unité Blender = 1 mètre**. L'origine se place **au sol, au centre** de l'objet. L'objet regarde vers
  −Y dans Blender (c'est-à-dire l'avant), et Godot convertit tout seul.
- Style : low-poly, dans l'esprit du GDD (semi-réaliste stylisé, lumière douce).
  - **une seule texture « palette »** de 256 × 256 px partagée par beaucoup d'objets, avec des couleurs en aplats.
    C'est léger pour le web et le téléphone, et tous les objets restent harmonieux ;
  - pas de normal map pour l'instant.
- Budgets de triangles (pour que le jeu reste fluide sur téléphone) :

| Objet | Triangles max |
|---|---|
| Arbre, rocher, buisson | 600 |
| Meuble, outil posé | 400 |
| Petit bâtiment (abri, réserve) | 1 500 |
| Bâtiment (cabane, atelier) | 3 000 |
| Bâtiment de la cité | 6 000 |

- Où les déposer : `modeles/<famille>/<nom>.glb`, par exemple `modeles/batiments/cabane.glb`. Le **nom** doit
  correspondre au « type » utilisé par le jeu : `pin`, `chene`, `rocher`, `buisson_baies`, `souche`, `feu_de_camp`,
  `abri`, `reserve`, `cabane`, `atelier`, `hutte`, `etal`, `panneau`.
- Je ferai le branchement (le jeu prendra ton modèle s'il existe, sinon la forme provisoire) au premier modèle livré.

## 3. Icônes d'objets (sac, commerce)

- PNG de **64 × 64 px**, fond transparent, avec le même nom que l'objet dans `donnees/objets.json`
  (par exemple `Item_Res_Bois.png`), dans `interface/icones/`.
- Objets actuels : Bois, Pierre, Fibres végétales, Corde de fibres, Baies sauvages, Galette de baies, Pain de seigle,
  Outre d'eau, Hache de pierre, Hache de fer, Tunique du Veilleur. Les paliers suivants en ajoutent : voir les
  fichiers `donnees/p2_*.json` à `p6_*.json` dans leurs branches.

## 4. Textures du sol

- 4 textures **raccordables** (seamless) de **512 × 512 px**, PNG : `herbe`, `roche`, `terre`, `sable`, dans
  `monde/textures/`.
- Le **canal alpha** sert de « hauteur » pour le mélange entre textures : blanc pour les reliefs (cailloux, touffes),
  noir pour les creux.

## 5. Besoins par palier, par ordre de priorité

| Palier | Besoin | Priorité |
|---|---|---|
| Maintenant | Skins : 2 apparences de départ, le Veilleur, Berthe, Aldebert, les 6 villageois | ★★★ |
| Maintenant | Icônes des 11 objets actuels | ★★ |
| 2 (artisanat) | Icônes de l'établi, du lit, du coffre, de la table, des outils (les modèles 3D : Cédric/Claude) | ★★ |
| 4 (cité) | **Le lore** : cité mère, factions, divinités, Veilleurs (à partir d'Arche). C'est le plus important | ★★★ |
| 4 (cité) | Skins des gardes, des maîtres, du clergé ; blasons des factions (bâtiments : Cédric) | ★★ |
| 6 (faune) | Gabarits d'animaux « en blocs » (quadrupède, oiseau, poisson), même principe que les skins | ★★ |
| 7 (guildes) | Modèles de blasons que les joueurs pourront choisir | ★ |
| Toujours | Écran-titre, logo « Aléas » | ★ |

## 6. Si tu bloques

Dépose ce que tu as dans le dossier, même inachevé, et dis-moi ce que tu veux voir. Je branche, je te montre une
capture du jeu, et on ajuste.
