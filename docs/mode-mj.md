# Mode MJ et émotes

## Émotes (tout le monde)

- **G** ouvre la roue d'émotes ; **C** pour s'asseoir et se relever.
- Dans le chat : `/saluer`, `/incliner`, `/agenouiller`, `/allonger`, `/bras` (bras croisés), `/montrer`, `/danser`, `/assis`.
- Saluer, s'incliner et montrer s'arrêtent seuls ; les autres durent jusqu'au prochain pas (ou en refaisant la même émote).
- Les voisins voient l'animation et lisent une ligne RP dans le chat (« * Jehan salue. »).
- Allongé, on récupère l'énergie plus vite (encore plus sur un lit : E devant un lit posé > « Se coucher »).

## Mode MJ (touche F10, ou `/mj aide` dans le chat)

Deux rôles au-dessus du joueur :

| Rôle | Pour quoi | Commandes |
|---|---|---|
| **mj** | raconter, sur un vrai serveur | saison, météo, heure, jour suivant, température, annonce, téléportation, convoquer, qui est là |
| **test** | régler les personnages pour tester | tout ce qui précède, plus âge, talents, points, objets, réputation par faction, karma, jauges, bourse |

Règle du GDD : un MJ ne crée ni monnaie ni objets et ne touche pas aux statistiques. Le rôle « test » est donc
réservé aux serveurs de test.

**Qui a quel rôle :**
- en solo (« Jouer dans la vallée ») : tout le monde est **test** ;
- celui qui clique « Héberger une partie » est **test** ;
- serveur dédié : la ligne de commande le dit. Dans les `.bat`, modifie la ligne `set MJ=Jehan,Mahaut`
  avec les noms de vos personnages ; `set MJ_TEST=--mj-test` leur donne aussi le rôle test (à retirer sur un vrai
  serveur). `--mj-tous` donne le rôle test à tout le monde (tests en local seulement).
- **Attention** : sans comptes (Nakama), le rôle est attaché au **nom** du personnage. Quelqu'un qui prend le même
  nom aurait les mêmes droits. C'est sans danger entre vous deux sur Tailscale, mais pas sur un serveur ouvert :
  la suite du palier 3 attachera le rôle au compte.

**Exemples :**
```
/mj saison hiver            /mj meteo blizzard          /mj meteo auto
/mj heure 22                /mj jour 3                  /mj temperature -10
/mj age moi 58              /mj age Gaspard 79          (un villageois : il peut s'éteindre de vieillesse)
/mj talent moi musique 25   /mj reputation moi guilde_marchande 40
/mj donner moi hache de pierre 1 belle                  /mj donner Mahaut bois 50
/mj tp 300 200              /mj convoquer Mahaut        /mj annonce Une tempête approche du gué.
```
Le nom peut être `moi`, un joueur ou un villageois ; le début du nom suffit s'il n'y a pas d'ambiguïté.
Chaque commande est journalisée dans la console du serveur (« [MJ] … »).
