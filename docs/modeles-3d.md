# Ajouter ou modifier un modèle 3D

Mode créatif, rayon **« Mes modèles 3D »**. Un modèle = un fichier `.glb` (Blender) et ses réglages `.json`, dans le dossier
`mes_modeles`, à côté de `Aleas.exe` (dans les données du jeu sur navigateur).

## Le trajet

1. **« Ajouter un modèle 3D »** : un fichier à soi (`.glb`, `.gltf`, `.fbx`, ou glissé sur la fenêtre), ou une **base neuve** aux
   bonnes dimensions. Pour partir d'un objet du jeu : le poser, cliquer dessus, « Refaire ce modèle dans Blender… ». Pour un mur :
   cliquer un mur de maison, « Nouveau mur d'après celui-ci… » (panneau plein, fenêtre et porte, déjà reliés).
2. Dans Blender : Importer glTF 2.0, retoucher, **Exporter glTF 2.0 (.glb) sur le même fichier**. Cocher « Appliquer les
   modificateurs » (Données > Maillage) si on en a.
3. Revenir dans le jeu : le modèle est relu tout seul, même là où il est posé. Sa fiche dit ce qui est à revoir.

## Repères dans Blender

1 unité = 1 m, Z en haut, l'avant regarde vers **-Y**.

| Type | Dimensions | Origine |
|---|---|---|
| Objet à poser | libres | au sol, au milieu |
| Accroché au mur | dos à plat sur Y = 0 | au milieu du dos |
| Suspendu | tout en dessous de l'origine | au point d'accroche |
| Tenu en main | manche debout, tranchant vers -Y | là où la main serre |
| Panneau de mur | X de -1 à 1, Z de 0 à 3, Y de -0,09 (rue) à +0,31 (pièce) | au sol, au milieu |
| Porte | pareil, plus un objet `battant` | battant : sur les gonds |
| Clôture, muret | un tronçon (2 m conseillés), pieds enfoncés de 0,20 m | au niveau du sol, au milieu |

## Les noms que le jeu comprend

- **Matières** `aleas_<matière>` : bois, planches, meuble, moellons, appareil, pierre_taillee, brique, enduit, tuiles, chaume, fer,
  metal, toile, poterie, uni. Avec `_auto` à la fin, le jeu déplie lui-même, à l'échelle. Une couleur de base sans image teinte la
  matière. « Matières du jeu pour Blender » écrit un fichier qui les contient toutes.
- **Objets** : `battant…` s'ouvre autour de son origine ; un vide `flamme…` s'allume la nuit ; `repere…` est ignoré.

## Partager

Envoyer les deux fichiers (`.glb`, `.json`), à déposer dans `mes_modeles`. Pour les livrer à tout le monde : `modeles/ajouts/` dans le
dépôt. Il est public : seulement des modèles de l'équipe ou libres (CC0).

## Ce que l'outil ne fait pas

- Un modèle ajouté vit dans le **mode créatif**. Pour le fabriquer, le porter ou le bâtir en jeu, il faut aussi ses règles côté serveur
  (objet, poids, prix, recette ; ou module de construction et matériaux).
- Les panneaux vont dans les murs qu'on trace, pas dans les bâtiments tout faits.
- Arbres, plantes et animaux ne se copient pas : partir des fichiers de Quaternius.

## Fichiers

`scripts/client/creatif/mes_modeles.gd` (lecture, copie, contrôle), `atelier_modele.gd` (la fiche), `Kits.Assemblage.ajout` et `autres`
(matières des joueurs dans un assemblage), `tests/test_ajouts.tscn`, `tests/modeles/` (deux fichiers enregistrés par Blender 5.3).
