# Retours de test du 2 janvier

| Ce que Cédric a vu | Pourquoi | Ce qui a changé |
|---|---|---|
| La nuit, brume et pluie : la ville est dans la brume, le ciel se découpe net | La brume éclairée par les lanternes se posait sur les murs, pas sur le ciel ; les étoiles brillaient sous la pluie | Le ciel prend sa part de brume, davantage à l'horizon qu'au zénith ; ni lune ni étoiles sous un ciel bouché |
| L'herbe en rangs | Une touffe par carreau d'une grille, et le même vent pour toutes | Touffes jetées au hasard, par taches drues ou rases ; taille, largeur, penchant et pente du sol pour chacune ; chaque brin tourné, allongé ou effacé à part ; quelques bouquets d'herbes folles |
| Arbres et rochers traversables | Rien ne les arrêtait | On glisse autour (`Obstacles`). Les buissons se traversent toujours |
| Arbre qui disparaît | | Il craque, tombe à l'opposé du bûcheron, rebondit et reste 25 s au sol (`ArbreTombe`) ; tout le monde le voit tomber du même côté |
| Abattre à mains nues ou à la pioche | | Hache pour un arbre, pioche pour un rocher |
| On nage au-dessus du pont | L'eau était cherchée sans regarder s'il y avait un plancher | `Regles.nage` et `Regles.sur_plancher`, pour le serveur et le client. Du pont on peut pêcher, pas boire |
| Conduits qui fument sans cheminée | | Un foyer au rez-de-chaussée de 88 maisons de la ville, et son conduit jusqu'à la souche (`Atres`). On s'y chauffe, on y cuit, on s'y cogne |
| Feu des torches et du feu de camp | Des cônes à facettes | Une langue de feu dessinée par la carte graphique (`rendu/flamme.gdshader`), des braises (`rendu/braises.gdshader`) |
| Atelier de couture qui n'affiche plus les changements | En revenant à un réglage déjà vu, l'aperçu l'effaçait de sa mémoire au moment de le montrer, puis l'attendait pour toujours | Une modification à la fois, et rien n'est effacé tant qu'on s'en sert |
| Cinq guèdes dans la teinte, une seule demandée | La quantité dépendait de la surface d'étoffe | Autant de colorant que de doses ; un mordant par bain ; la même teinte sur deux étoffes ne fait qu'un bain |

## Commencer sans outil
La hache de pierre demande du bois et des pierres : il en faut donc qui se ramassent à la main. Des branches mortes et des cailloux sont
semés sous les arbres et au pied des rochers (`scripts/commun/ramassage.gd`), toujours aux mêmes places : 786 branches et 436 tas de
cailloux dans le val. La première fois qu'on s'attaque à un arbre sans hache, le jeu dit comment en faire une.

## Les cheminées
Rien n'est enregistré : la place se déduit du plan de la maison, la même au serveur et chez les joueurs. Il faut un mur sans ouverture à
tous les étages, hors du passage des escaliers et loin des portes ; le conduit monte le long du mur, puis se couche sous les combles
pour sortir au faîte. N'en ont pas : la chapelle, les halles et les granges. Le feu se voit par les fenêtres, mais il n'éclaire et ne
crépite que pour qui est entré.

**Chez les joueurs** (ajouté l'après-midi) : touche B, onglet « Habitation », « Cheminée » : 20 pierres et 1 poutre. Dans sa maison finie,
on regarde un mur : l'aperçu se plaque contre lui, vert ou rouge, avec la raison du refus (porte, fenêtre, escalier, meuble ; aussi à
l'étage, sur le passage du conduit). Une par maison. Le conduit et la souche se font tout seuls.
- Un bois brûle un quart d'heure, huit au plus d'avance (« Bien la garnir »). Elle fume quand elle brûle.
- On ne pose ni n'accroche rien dessus. Démontée, elle rend la moitié. Agrandir la maison la garde à sa place ; percer une ouverture
  derrière elle est refusé.
- Le bâtiment retient `atre` ([i, j, côté]) ; la structure `cheminee` tient le feu comme un fourneau. Dessin : `scripts/client/formes_atre.gd`.

Mode créatif : « Cheminée (foyer et hotte) » et « Conduit de cheminée, un étage », au rayon Lumières ; la souche de toit est au rayon
Pièces.

## Trouvé en chemin
- L'été, un feu ou un toit ajoutaient leur chaleur à celle de l'air : on suffoquait près d'un foyer. Ils réchauffent maintenant jusqu'à
  24 °C ressentis, pas au-delà (`confort`, `donnees/p5_meteo.json`).
- Les pierres des murs de maisons de joueurs scintillaient là où deux pans se chevauchent.
- On ne pouvait pas agrandir une maison meublée : ses propres meubles comptaient comme une construction voisine.

## Les formes qui arrêtent
`outils/obstacles/mesurer.tscn` mesure le pied de chaque modèle et écrit `donnees/p33_obstacles.json`. À relancer après l'ajout d'un
arbre ou d'un rocher au jeu.

Tests : `tests/test_solides.gd`, `tests/test_cheminees.gd`, `tests/test_couture.gd` (mannequin et teintures).
