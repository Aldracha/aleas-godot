# Guide pour Arthy : l'art d'Aléas

Ce guide explique comment tes créations entrent dans le jeu, et ce dont chaque palier aura besoin.

> **Répartition (décidée le 21 décembre)** : Arthy s'occupe du **2D** (skins, pixel art, icônes, textures) et du
> **lore** (GDD). Les **modèles 3D** sont faits par **Cédric ou Claude**, pas par Arthy. L'**architecture** (plans des
> bâtiments, modules de construction) est le domaine de **Cédric**. La section 2 (Blender) s'adresse donc à Cédric.
Pour l'instant, tout ce qui est dans le jeu est **provisoire** : dessiné par du code (personnages) ou fait de
formes simples (arbres, bâtiments). Tes fichiers les remplacent **sans toucher au code**.

## 1. Personnages : un corps et des calques

Les skins complètes, c'est fini (décidé avec Cédric le 28 décembre). Un personnage est un **corps** — le tien — sur lequel le
jeu empile des **calques** : traits du visage, cheveux, barbe, marques, et un calque par vêtement.

- Gabarit : la disposition Minecraft 1.8+, en **256 × 256 px**. Annoté : `docs/art/gabarit-skin-annote.png`.
- Tes deux corps sont dans le jeu, rendus **teintables** (la couleur de peau est choisie par le joueur). Pour les modifier :
  remplacer `personnages/sources/corps_m_arthy.png` ou `corps_f_arthy.png`, puis lancer `python3 outils/importer_corps.py`.
- **Le reste est provisoire et t'attend** : 60 calques dans `personnages/calques/`. En remplacer un = enregistrer le tien sous
  le **même nom**. Liste, couleurs à respecter, ordre d'empilement : `docs/apparence.md`.
- Le corps a maintenant de **vrais volumes**, mais le dépliage n'a pas changé : tu peins sur le même gabarit, le modèle s'en
  habille. Les bords des blocs tombent sur les côtés du corps : évite d'y mettre un détail important.
- Rendu **net, sans flou** : le pixel art reste du pixel art.
- Voir le résultat sans jouer : `godot --rendering-method gl_compatibility res://outils/vitrine/vitrine.tscn -- --sortie f.png --jeu apparences`
  (ou `tenues`, `volumes`, `gros_plan`).

Par ordre d'effet dans le jeu : cheveux, visages, puis tunique, robe, pourpoint, braies et bottes.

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

### Modèles achetés (Fab et autres)
- **Jamais dans ce dépôt** : il est public, et la licence Fab interdit de redistribuer les fichiers seuls. Les dossiers `_fab/`
  et `modeles_prives/` sont ignorés par Git.
- « Disponible pour Unreal » est un format, pas une interdiction : avec la licence **Standard**, on peut exporter d'Unreal en FBX
  et utiliser le modèle dans Godot. Avec la mention **UE-Only**, non.
- « Allow use with AI : No » (`isAiForbidden` dans le fichier `metadata`) : Claude ne les ouvre pas et n'en regarde pas les images.
- Un `.unitypackage` s'ouvre sans Unity : `python outils/ouvrir_unitypackage.py paquet.unitypackage dossier` (`--liste` pour
  voir d'abord ce qu'il contient).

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
| Maintenant | Calques : 12 coiffures, 6 barbes, visages, vêtements de départ | ★★★ |
| Maintenant | Icônes des 11 objets actuels | ★★ |
| 2 (artisanat) | Icônes de l'établi, du lit, du coffre, de la table, des outils (les modèles 3D : Cédric/Claude) | ★★ |
| 4 (cité) | **Le lore** : cité mère, factions, divinités, Veilleurs (à partir d'Arche). C'est le plus important | ★★★ |
| 4 (cité) | Calques de tenue des gardes, des maîtres, du clergé ; blasons des factions (bâtiments : Cédric) | ★★ |
| 6 (faune) | Gabarits d'animaux « en blocs » (quadrupède, oiseau, poisson), même principe que les skins | ★★ |
| 7 (guildes) | Modèles de blasons que les joueurs pourront choisir | ★ |
| Toujours | Écran-titre, logo « Aléas » | ★ |

## 6. Si tu bloques

Dépose ce que tu as dans le dossier, même inachevé, et dis-moi ce que tu veux voir. Je branche, je te montre une
capture du jeu, et on ajuste.
