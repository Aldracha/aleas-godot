# Portes, serrures, clés, enseignes (lot 2 du 29/12)

Données : `donnees/p18_portes.json`. Code : `scripts/serveur/p18_portes.gd`, `scripts/client/enseignes.gd`. Tests :
`tests/test_portes.gd`.

- **Clic ou E sur une porte** : elle s'ouvre ou se ferme. Fermée, elle arrête les joueurs, les bêtes et les brigands. Les gens
  du pays l'ouvrent en passant.
- **Serrure** (établi) : se pose sur une porte à soi ; elle vient avec deux clés du même numéro.
- **Une clé est un objet** : qui l'a entre, qui la perd reste dehors. On la donne, on la vend, on en taille un double à l'établi.
- Maison achetée ou louée en ville : serrure neuve et clés remises. Quand la ville reprend la maison, elle change les serrures.
- **Enseigne** : sur une échoppe, un atelier ou n'importe quel usage : son nom (26 lettres), quatre styles, douze motifs, six
  couleurs.
- **Niveau de serrure** (1er janvier) : de bois à trésor, selon la serrure posée ; un loquet tient les portes sans serrure. Un coffre
  peut en recevoir une. Comment on les force : [crochetage.md](crochetage.md).
