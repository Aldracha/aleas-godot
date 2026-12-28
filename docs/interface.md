# Interface : un écran par besoin (lot 3)

| Touche | Écran | Contenu |
|---|---|---|
| **Tab** ou I | Inventaire | Ce qu'on porte : consommer, donner, équiper, réparer, poser un meuble |
| **F** | Artisanat | L'arbre de création (`scripts/client/arbre_creation.gd`) |
| **B** | Bâtir | Postes et abris à installer, plans de bâtiments |
| **K** | Personnage | Le personnage en 3D (glisser pour tourner, molette pour approcher), attributs, équipement ; talents en 2e onglet |
| **M** | Cartes | |
| **P** | Mes parcelles | Terres possédées ou louées, limites, registre (`docs/parcelles.md`) |
| **Échap** | Ferme l'écran ouvert, sinon ouvre le menu (touches, se reposer, quitter) |

## L'arbre de création
- Les matières premières sont à gauche ; chaque objet est à droite de tout ce qu'il faut pour le faire.
- Un clic sur un objet allume sa branche : ce qu'il demande, et ce qu'il permet de faire ensuite. La fiche à droite dit
  ce qui manque : ingrédients, poste, feu, outil, talent.
- **E devant un poste de travail** ouvre l'arbre sur ce que ce poste permet.
- L'arbre se construit seul depuis `donnees/recettes.json` (et les paliers) : une recette ajoutée y apparaît, rangée par
  le type de son produit (`ArbreCreation.famille_de`).
