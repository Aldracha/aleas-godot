# Graphismes (1er janvier)

Sur PC, le jeu utilise maintenant le **rendu avancé de Godot (Forward+)**. Dans un navigateur, sur un téléphone, ou sur une carte
trop ancienne, il reste au **rendu compatible** : ce qui n'y existe pas est sauté, et le jeu ressemble à ce qu'il était.

Réglage : menu Échap, accueil, ou « Aide » du mode créatif. Il est gardé dans `user://reglages.cfg` (`affichage/graphismes`,
`affichage/herbe`). Pour un essai : `Aleas.exe -- --graphismes=0` (ou 1, 2). Code : `scripts/client/rendu.gd`.

| | Léger | Beau (d'origine) | Très beau |
|---|---|---|---|
| Ombres du soleil | une seule carte, nettes | 4 cartes, douces, 110 m | 4 cartes, plus douces, 190 m |
| Ombres des flammes | non | les 4 plus proches | les 9 plus proches |
| Occlusion ambiante (creux sombres) | non | oui | oui, plus fine, avec les couleurs renvoyées (SSIL) |
| Lumière volumétrique (brume, rayons) | non | 64 m | 90 m |
| Reflet du paysage dans l'eau | le ciel seulement | 45 % de la taille de l'écran | 70 % |
| Reflets sur le sol mouillé | non | le ciel | le ciel et le décor (SSR) |
| Herbe | 20 m, peu | 42 m, 5 touffes/m² | 66 m, 6,5 touffes/m² |
| Fumées, feuilles, poussières, lucioles | 3 cheminées | oui | oui, 12 cheminées |

**Si le jeu ne s'ouvre pas** : `Jouer-rendu-simple.bat` force le rendu compatible. Godot y passe aussi tout seul quand la carte n'a pas
Vulkan.

## Ce qui fait quoi
- **Ciel HDR** (`rendu/ciel.gdshader`) : pas une photo fixe, un ciel calculé. Il éclaire le monde et s'y reflète comme une image HDRI, mais il
  suit l'heure, la saison et la météo : soleil, lune, étoiles, nuages qui passent, ciel gris sous la pluie.
- **Relief et rugosité du sol** : `outils/generer_reliefs.py` tire de chaque image de sol une carte de reliefs (RVB) et de rugosité
  (transparence), et une image de **bruit** (`monde/textures/bruit.png`) que tous les dessins partagent. Absents de la version web (poids).
- **Dessin du sol** (`scripts/client/sol_rendu.gd`) : part du programme de Terrain3D et y ajoute le bruit, la pluie (sol foncé, flaques,
  ronds des gouttes) et des lectures qui ne sortent jamais des tableaux. **Sans ce dernier point, le jeu tombait au bord de la carte en
  rendu avancé.** À revérifier si l'on change de version de Terrain3D : s'il ne reconnaît pas le programme, il n'y touche pas.
- **Murs et toits** (`modeles/kits/kits.gdshader`) : taches et usure en bruit, creux assombris, toits luisants sous la pluie, toiles
  translucides. **Arbres et roches** (`modeles/nature/nature.gdshader`) : relief de l'écorce et de la pierre lu dans l'image, feuilles
  translucides à contre-jour. **Corps** : la peau rougit devant le soleil.
- **Eau** (`rendu/eau.gdshader`, `scripts/client/reflet.gd`) : une deuxième caméra, en miroir sous la surface, prend l'image que l'eau
  affiche à l'envers. Elle redessine le paysage : elle ne travaille que si de l'eau est à l'écran, à moins de 150 m. Le miroir ne voit ni
  l'eau ni l'herbe (couche 18), et le lit de la rivière y est remonté à la surface.
- **Herbe** (`scripts/client/herbe.gd`, `rendu/herbe.gdshader`) : la touffe du pack nature, posée toute seule où le sol est en herbe, par
  carrés de 8 m autour de la caméra. À plus de 10 m, la même en 27 triangles au lieu de 155. Ni sur les chemins, ni dans l'eau, ni sous les
  bâtiments et les objets posés. Elle suit le vent et la saison, et se couche sous les pas.
- **Particules** (`scripts/client/ambiance.gd`) : fumée des cheminées (plus l'hiver et aux heures des repas), feuilles sous les feuillus,
  poussières dans le soleil (elles s'éteignent à l'ombre), lucioles des nuits de printemps et d'été, gouttes qui éclatent, feux.
- **Flammes** (`flammes.gd`) : les plus proches portent des ombres, leur lumière ne traverse plus les murs. Sauf la torche tenue en main.

## Le ciel et la brume
Le moteur sait voiler le ciel, mais partout pareil. Le ciel du jeu se voile donc lui-même (`brume`, dans `rendu/ciel.gdshader`) : on
traverse plus de brume en regardant l'horizon qu'en levant la tête, et sa couleur est celle qui noie les lointains. La brume éclairée
par les lanternes s'étend au ciel la nuit et par temps couvert (`volumetric_fog_sky_affect`), sans quoi les toits se découpent.

## Les feux
`Flamme` porte la lumière et la flamme. `Flamme.creer` : une langue (torche, lanterne, bougie). `Flamme.foyer` : quatre langues et des
étincelles (feu de camp, brasero, four, cheminée). `MondeVisuel.flamme_posee` connaît la taille de chacun.

## Couches d'affichage
- 18 (`Reflet.COUCHE_CACHEE`) : ce que le miroir de l'eau ne montre pas (eau, herbe, éclaboussures).
- 19 (`Flamme.COUCHE`) : lanternes, braseros, foyers ; ils n'arrêtent pas la lumière de leur propre flamme.

## Voir sans carte graphique
`Aleas` accepte `--capture dossier --vues "..."` ; on peut y mettre `OEIL:x:z:hauteur:lacet:tangage` (caméra libre), `SAISON:hiver`,
`METEO:pluie`, `NU` (sans interface), `SANS:Classe`, `CACHE:terrain`. Sous Linux, `xvfb-run` et le pilote logiciel `lavapipe` suffisent pour le
rendu avancé (environ une image par seconde).

## Un défaut trouvé en chemin
La coupe de cheveux 10 avait, pour ses versions vues de loin, des triangles qui citaient des points inexistants : en rendu avancé, un grand
pan de mur gris traversait la ville. Corrigé dans `corps.gz` et dans l'outil qui le fabrique ; `tests/test_rendu.gd` le surveille.
