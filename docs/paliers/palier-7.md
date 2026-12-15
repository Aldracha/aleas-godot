# Palier 7 : économie sociale (échanges, guildes, courrier, cartes, routes, territoires)

**Branche** : `palier-7-economie-sociale`. **Dépend de** : palier 3 (en ligne, comptes) et palier 4 (cité, factions).
**Durée estimée** : 4 sessions. On peut le découper en sous-étapes livrables une à une, dans l'ordre ci-dessous.

## Objectif

Le GDD (§6, §7, §9) fait des joueurs les moteurs du monde : ils commercent, s'organisent, écrivent, cartographient,
tracent des routes et fondent des colonies. Ce palier leur en donne les outils.

## Contenu

### 1. Échange entre joueurs (GDD §7.3) : à faire en premier, c'est le plus demandé
- Une fenêtre d'échange à deux : chacun pose des objets et de la monnaie, puis **les deux confirment**. Toute
  modification annule les confirmations.
- Le transfert est **atomique** côté serveur : tout passe ou rien ne passe. Il n'y a donc ni duplication, ni objet
  perdu si l'un se déconnecte.
- Le « Donner 1 » du palier 1 reste disponible pour les petits gestes.

### 2. Courrier RP (GDD §17.2 : préparé pour l'application compagnon)
- On écrit une lettre (texte libre, avec un sceau qui indique l'expéditeur si on le souhaite). On la dépose dans une
  **boîte aux lettres** (bâtiment) ou on la remet à un messager.
- **Le délai d'acheminement dépend de la distance** : quelques heures de jeu dans la vallée, plus longtemps vers la
  cité. Cela donne de l'épaisseur au jeu de rôle.
- On reçoit son courrier chez soi, ou plus tard sur le téléphone (palier 8).
- Les PNJ écrivent aussi : réponse de la cité à la lettre du palier 4, commandes, convocations.
- Pièces jointes : objets (colis) et monnaie, contre un port payé.

### 3. Guildes et organisations (GDD §9.3)
- Elles reposent sur les **groupes Nakama**, déjà prévus dans le service : nom, blason (choisi parmi des modèles
  d'Arthy), rangs et droits (inviter, gérer le coffre, parler au nom de la guilde).
- Un coffre de guilde (bâtiment), un canal de discussion de guilde (avec une portée RP à garder : un canal global,
  c'est hors RP, à trancher) et des objectifs de guilde.
- Les guildes marchandes peuvent poser des **comptoirs** sur les routes commerciales.

### 4. Cartographie et carte physique (GDD §6.3)
- **Pas de mini-carte.** Chacun découvre ce qu'il voit : un brouillard personnel, enregistré par cases de 16 m.
- Le talent **Cartographie** permet de dessiner une carte (un objet) d'une zone déjà explorée. Cette carte se
  vend, se copie, s'abîme avec le temps, et peut être **falsifiée** (zones fausses ou effacées).
- On consulte une carte en la tenant en main ou en la posant sur une table.

### 5. Routes (GDD §6.2 et §6.3)
- Un cartographe propose un tracé à un **PNJ de gestion**. Il faut des matériaux et un délai, et la route se
  construit par étapes.
- Sur une route, on va plus vite à pied et à cheval. Les calèches suivent les routes établies (montures et calèches
  au palier 8 ou plus tard).
- Les routes commerciales relient les comptoirs et donnent un bonus aux échanges.

### 6. Territoires, colonies, vassalité (GDD §6.1)
- Les **villes secondaires et les colonies** peuvent être revendiquées par une guilde ou une faction. La cité mère
  reste aux PNJ.
- La **vassalité** : impôt versé à la cité mère, en échange de sa protection (patrouilles contre les brigands).
- Le mode Hardcore ouvre les conflits de territoire. En mode Modéré, la politique reste locale (GDD).

### 7. Régulation de la monnaie (GDD §7.2)
- On surveille la masse monétaire par joueur actif. Au-delà des seuils fixés par les MJ, on voit plus de brigands
  sur les routes et de pillages de convois : c'est la ponction naturelle prévue par le GDD.
- La console des MJ (palier 3) affiche ces indicateurs.

## Fichiers de la branche

| Fichier | Rôle |
|---|---|
| `scripts/serveur/p7_echanges.gd` | `Echanges` : proposition, confirmation double, **transfert atomique** (déjà écrit et testé) |
| `scripts/serveur/p7_courrier.gd` | `Courrier` : lettres, délais, colis, boîtes aux lettres |
| `scripts/serveur/p7_cartographie.gd` | `Cartographie` : brouillard personnel, cartes-objets, falsification |
| `donnees/p7_*.json` | Courrier, guildes, cartes, routes, territoires |
| `tests/test_palier7.gd` | Critères d'acceptation |

**Points d'accroche** :
- `Simulation` : les actions d'échange (`proposer`, `poser`, `confirmer`, `annuler`), de courrier et de cartographie.
- `Hud` : la fenêtre d'échange, la boîte de lettres (lire, écrire), et la carte tenue en main.
- Nakama : les groupes pour les guildes.

## Critères d'acceptation

1. Échange : si un des deux modifie son offre après confirmation, les confirmations sont annulées. En cas de
   déconnexion, rien n'est transféré. Après l'échange, l'inventaire total des deux joueurs est inchangé : pas de
   duplication.
2. Une lettre envoyée arrive après le délai prévu, dans la boîte du destinataire, même s'il était hors ligne.
3. Une guilde créée a des rangs, et son coffre respecte les droits de chacun.
4. Le brouillard est propre à chaque joueur. Une carte dessinée montre la zone explorée par son auteur.
5. Une route construite accélère les déplacements sur son tracé, et le serveur et le client calculent la même
   vitesse.
6. Au-dessus du seuil monétaire, les brigands apparaissent davantage. Le résultat est vérifié par une simulation
   de robots.

## Décisions à prendre

- **Canal de guilde** : à portée RP (il faut être ensemble), ou global mais signalé comme hors RP ?
- **Délais du courrier** : en heures de jeu (ma recommandation), ou en temps réel ?
- Ordre des sous-étapes : je recommande échange, puis courrier, puis guildes, puis cartes, puis routes, puis
  territoires.
