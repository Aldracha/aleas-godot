# Sons

Le jeu a deux sortes de sons, tous dans `sons/` (117 fichiers `.ogg`, 1,8 Mo) :
- **de vrais enregistrements libres de droits** (licence CC0), découpés et mélangés par `outils/sons_libres.py` : pas, outils,
  manger et boire, arc, chute, arbre, porte, coffre, tonnerre, chouette, pièces, papier. Auteurs et pages d'origine, fichier par
  fichier : [sons-credits.md](sons-credits.md) ;
- **des sons calculés** par `outils/generer_sons.py` : herbe, plancher, neige, rabot, faucille, graines, flèche, coup, cloche, porte
  qui se ferme, interface et ambiances en boucle.

Le client les joue (`scripts/client/sons.gd`) d'après ce qu'il voit ; le serveur ne s'en occupe pas et rien de plus ne passe sur
le réseau.

## Ce qu'on entend
| Famille | Sons | Quand |
|---|---|---|
| Pas | herbe, terre, pierre, bois, neige, eau | à chaque pied posé, selon le sol ; les siens sont plus discrets |
| Gestes | hache, pioche, burin, marteau, scie, rabot, faux, feuilles, bêche, graines, navette, arrosoir, boire, manger, traite, ramasser, arc, lame | au moment du choc (`Sons.GESTES`, mêmes périodes que `poses.gd`) |
| Monde | arbre qui tombe, flèche, coup reçu, chute, plouf, coffre, porte, cloche | la chute est plus forte quand on tombe de haut ; la cloche de la ville sonne à 6 h, midi et 18 h |
| Ambiance | vent, pluie, tonnerre, feu, rivière, grillons, oiseaux, chouette | selon la météo, l'heure et la saison ; assourdis à l'intérieur |
| Interface | clic, ouvrir, fabriqué, talent, pièces, papier, refus | |

Réglages : menu (Échap), deux curseurs, gardés sur le PC.

## Changer un son
- **Un enregistrement libre** : ajouter sa source dans `LOTS` et sa recette dans `outils/sons_libres.py`, puis
  `python3 -I outils/sons_libres.py --credits`. Les originaux sont téléchargés une fois, à une version fixée ; ils ne sont pas dans
  le dépôt. N'utiliser que du **CC0**, avec une origine écrite.
- **Un enregistrement à vous** : déposer un `.ogg` du même nom dans `sons/` et ajouter ce nom à `GARDER` dans `generer_sons.py`
  (ou retirer sa recette de `sons_libres.py`), pour qu'il ne soit pas réécrit.
- Un son peut avoir autant de variantes qu'on veut : `hache_5.ogg` est pris de lui-même.
- Un son de geste doit commencer par son choc et tenir dans la période du geste (`Sons.GESTES`).

Page d'écoute pour donner son avis : « Les sons d'Aléas » (artifact de Cédric).
