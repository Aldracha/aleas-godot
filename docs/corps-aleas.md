# Le premier corps des personnages (29/12, midi)

> **Depuis le soir du 29/12, le jeu utilise le corps universel** (`docs/corps-universel.md`). Celui-ci reste au choix à l'accueil, et
> ses réglages, ses habits et ses coiffures servent toujours : le nouveau les reprend.

Un corps à nous, un par sexe, que le jeu compose à la volée : visage, silhouette, peau, coiffure, barbe, et chaque
vêtement par-dessus. Le personnage nu porte toujours ses sous-vêtements.

**D'où il vient.** Le modèle « Stylized Fantasy Characters » de Fab porte la mention « No AI » : il n'a pas été ouvert ni
copié. Notre corps part de la base de **MakeHuman**, publiée en **CC0** (domaine public : on peut la modifier, la vendre,
la mettre sur GitHub), puis il est mis au style du jeu, allégé, habillé et coiffé par nos scripts (`outils/corps/`).

## Ce qu'on règle

- **Général** : corps, taille, morphologie, peau, yeux, 12 visages de départ, sourcils, 13 coiffures, couleur, 7 barbes, marques.
- **Visage** : 17 curseurs (largeur, mâchoire, menton, joues, pommettes, front, sourcils, yeux x 3, nez x 3, bouche x 3, oreilles).
- **Silhouette** : muscles, carrure, hanches, cou.
- Ce qui change en jouant : maigre ou fort (alimentation), rides et cheveux gris (âge), calvitie, barbière.

Les réglages sont dans le **code d'apparence** : un signe par curseur, ajouté à la fin ; rien si tout est au milieu. Les
anciens personnages gardent donc leur code et leur allure. Le serveur remet dans les bornes ce qu'un client envoie.

## Les vêtements

15 pièces : braies, tunique, tenue et capuche du Veilleur, gambison, robe, pourpoint, tunique à tablier, tabard sur maille,
chaperon, capuche, coiffe, sabots, bottes, ceinture. Chacune :

- suit la morphologie de celui qui la porte, sans réglage ;
- **cache ce qu'elle recouvre** (le corps sous la tunique n'est ni dessiné ni visible par transparence) ;
- a ses couleurs dans `donnees/p25_corps.json` ; la teinture change la première.

Pour en ajouter une : `outils/corps/LISEZMOI.md`.

## Coût

Un personnage habillé compte 8 000 à 12 000 triangles (le pack Fab : 30 000) et deux appels de dessin. Godot passe seul à
une version de 40 %, puis de 13 %, quand il est petit à l'écran. Composer un corps prend une dizaine de millisecondes, sur
un autre fil : l'image ne s'arrête pas quand la foule arrive. 2,7 Mo dans le jeu.

## Dans le code

| Fichier | Rôle |
|---|---|
| `scripts/client/corps_aleas.gd` | lit `personnages/corps/corps.gz`, compose les formes et les couleurs |
| `personnages/corps/corps.gdshader` | peau, tissu, cuir, cheveux, yeux, métal en un seul matériau |
| `scripts/client/corps_squelette.gd` | les gestes du jeu sur ce squelette (`creer_aleas`, `refaire`) |
| `scripts/commun/apparence.gd` | le code d'apparence et ses réglages fins |
| `scripts/client/editeur_apparence.gd` | les onglets Général, Visage, Silhouette |

L'accueil garde les anciens corps au choix (« Pack acheté », « Modelé », « En blocs ») pour comparer.
Contrôle : `tests/test_corps_aleas.gd` ; images : vitrine, `--jeu visages`, `silhouettes`, `tenues`, `apparences`.
