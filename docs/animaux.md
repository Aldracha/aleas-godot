# Les animaux animés

Douze modèles de **Quaternius** (pack « Animated Animals », licence CC0) : cheval, cheval blanc, âne, vache, bœuf, cerf, biche, renard, loup, husky, shiba, alpaga.

- **Dans le jeu** : ils remplacent les bêtes faites par le code pour le cheval, l'âne, la vache, le bœuf, le chien, le cerf, la biche, le renard, le loup et le brumeloup (le loup, pâle, aux yeux qui luisent). Cochon, mouton, chèvre, volailles, lapins, sanglier et ours gardent leur modèle d'avant : Quaternius n'en fournit pas ici.
- **Animations** : repos (deux), brouter, marche, galop, coup, mort. Les pattes sont calées sur la vitesse réelle de la bête. Au loin, elles s'animent moins souvent.
- **Robes** : un cheval sur trois environ est blanc, un chien sur deux est roux. La robe est tirée à la naissance, elle est gardée dans la sauvegarde (`robe`) et le petit prend souvent celle de sa mère.
- **Mode créatif** : rayon « Animaux » (toutes les bêtes du jeu, plus l'alpaga). Réglages : nom, taille, va-et-vient, angle.

## Refaire les fichiers
`python -I outils/animaux_quaternius.py <dossier des .fbx>` (Python avec le module `bpy`) écrit `modeles/animaux/*.glb` et `donnees/p28_animaux.json`.

## Fichiers
`scripts/client/bete_modele.gd` (le modèle animé), `scripts/client/bete.gd` (le modèle fait par le code), `modeles/animaux/animaux.gdshader`, `tests/test_animaux.tscn`.
