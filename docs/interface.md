# Interface : un écran par besoin (lot 3)

| Touche | Écran | Contenu |
|---|---|---|
| **Tab** ou I | Inventaire | Ce qu'on porte, rangé par contenant (ceinture, mains et poches, sac au dos, « à bout de bras » pour ce qui dépasse) ; une barre montre ce qui pèse, par genre ; la fiche de droite : consommer, donner, équiper, réparer, poser |
| **F** | Artisanat | L'arbre de création (`scripts/client/arbre_creation.gd`) |
| **B** | Bâtir | Le même arbre que l'artisanat, en onglets : Survie, Atelier, Habitation, Champs et bêtes, Chasse et pêche, Véhicules, Tout ; aperçu 3D |
| **K** | Personnage | Sans ascenseur : le personnage en 3D, ses attributs, son équipement (un clic pour s'équiper), réputation et foi ; le bouton Talents ouvre l'arbre des talents |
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

## Les écrans
| Fichier | Rôle |
|---|---|
| `arbre_creation.gd` | L'arbre (bulles, fils, fiche) et ses points d'extension |
| `arbre_batir.gd` | Bâtir : l'onglet d'une construction est dans `RANGER` ; `test_client` signale celles qui n'en ont pas |
| `arbre_talents.gd` | Talents par branche. La barre d'une bulle est son niveau (0 à 100) ; la fiche donne les **chances de qualité** à ce niveau et au palier suivant (`Artisanat.chances_qualite`, la même formule que le tirage du serveur) |
| `panneau_sac.gd` | Inventaire. Le rangement est calculé pour l'affichage (`Charge.ranger`) : le serveur ne retient que le poids total |

**V** change de vue (première personne ou de dehors) en solo et pour un MJ ; sur un serveur qui impose la première personne,
un simple joueur ne peut pas. Le bouton est aussi dans F10.
