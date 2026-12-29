# Lettres, boîtes aux lettres et cartes (branche `annexe-noel`)

## Lettres

1. Un **parchemin** (Berthe en vend, 2 bronze ; ou 3 parchemins pour 1 cuir, à la main).
2. Sac (Tab) → ligne « Parchemin » → **Écrire…** : le nom du destinataire (son personnage), le texte (900 signes au
   plus), et « Cacheter » (coché par défaut).
3. La lettre devient un **objet du sac** (« Lettre de Mahaut pour Arthur (cachetée) ») : on peut la donner en main
   propre, ou la poster.
4. **Lire** : depuis le sac. Ouvrir une lettre cachetée **brise le cachet**, et ça se voit : si ce n'était pas pour
  soi, le texte le dit. De quoi faire du jeu de rôle (lettres interceptées, faux cachets…).

## Boîte aux lettres

- Objet posable (meuble) : se fabrique à l'établi (3 planches, 1 poutre) ou s'achète (30 bronze).
- Elle se pose **dehors, devant une de ses maisons** (à 7 m au plus d'un de ses bâtiments) ; une seule par personne.
- E sur sa boîte : **relever le courrier**, **envoyer** une lettre du sac, reprendre la boîte.
- E sur la boîte de quelqu'un : y **glisser** une lettre directement.
- Le **relais** emporte les lettres postées et les dépose dans la boîte du destinataire **une minute plus tard**. Le
  destinataire est prévenu s'il est connecté.
- Sans boîte aux lettres, la lettre attend en **poste restante chez l'intendant** (il la remet quand on lui parle).
- Les lettres en route et en poste restante sont sauvegardées.

## Cartes

- **Carte de la capitale** (10 bronze) et **carte de la vallée** (25 bronze), chez Berthe.
- Touche **M** (ou sac → « Ouvrir ») : la carte s'ouvre ; dans la capitale, celle de la ville si on l'a. Boutons pour
  passer de l'une à l'autre si on a les deux. M ou Échap pour fermer.
- La carte de la ville montre les remparts, les tours, les bâtiments (les tiens en jaune), la porte, les escaliers,
  les PNJ, l'autel, la table d'architecte. Celle de la vallée : le relief (ombrage, courbes de niveau tous les 10 m),
  la rivière et le lac, les gués, la capitale et tes constructions. Une flèche rouge montre où tu es et où tu regardes.

Données : `donnees/p9_courrier.json`, `donnees/p9_cartes.json`. Code : `scripts/serveur/p9_courrier.gd`,
`scripts/client/carte.gd`, `scripts/client/hud.gd` (écrire, lire).

## Boîtes de la ville (29/12)
Chaque logement de la capitale a sa boîte **fixée au mur**, près de la porte. Le nom suit les ventes et les baux tout seul : une boîte pour
le propriétaire, une pour chaque locataire d'étage. Quand quelqu'un s'en va, son courrier l'attend en poste restante. Hors de la ville, on
pose toujours la sienne (établi). Code : `scripts/serveur/p21_boites.gd`.
