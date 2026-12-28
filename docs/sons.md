# Sons

Tous les sons sont **fabriqués par calcul** (`outils/generer_sons.py`) : aucun enregistrement, donc aucun droit à demander.
Ils sont dans `sons/` (97 fichiers `.ogg`, 1,3 Mo). Le client les joue (`scripts/client/sons.gd`) d'après ce qu'il voit ; le
serveur ne s'en occupe pas et rien de plus ne passe sur le réseau.

## Ce qu'on entend
| Famille | Sons | Quand |
|---|---|---|
| Pas | herbe, terre, pierre, bois, neige, eau | à chaque pied posé, selon le sol ; les siens sont plus discrets |
| Gestes | hache, pioche, burin, marteau, scie, rabot, faux, feuilles, bêche, graines, navette, arrosoir, boire, manger, traite, ramasser, arc, lame | au moment du choc (`Sons.GESTES`, mêmes périodes que `poses.gd`) |
| Monde | arbre qui tombe, flèche, coup, coffre, cloche | la cloche de la ville sonne à 6 h, midi et 18 h |
| Ambiance | vent, pluie, tonnerre, feu, rivière, grillons, oiseaux, chouette | selon la météo, l'heure et la saison ; assourdis à l'intérieur |
| Interface | clic, ouvrir, fabriqué, talent, pièces, papier, refus | |
| En attente | porte qui s'ouvre, porte qui se ferme | le jour où les portes s'ouvriront |

Réglages : menu (Échap), deux curseurs, gardés sur le PC.

## Remplacer un son
Déposer un `.ogg` **du même nom** dans `sons/` (par exemple `hache_1.ogg`) et ajouter ce nom à `GARDER` dans le script, pour
qu'il ne soit pas réécrit. Un son peut avoir autant de variantes qu'on veut : `hache_4.ogg` est pris de lui-même.
Les bruits de matière réussissent bien au calcul ; **les voix et les animaux**, non : pour eux, il faudra des
enregistrements libres (licence CC0) ou les vôtres.

Tout écouter à la suite : `python3 outils/generer_sons.py --ecoute sons.mp3`.
