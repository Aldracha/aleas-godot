# Skins des personnages

> Depuis le lot 4, on peut aussi **composer** son personnage (corps, cheveux, barbe, vêtements portés visibles) :
> `docs/apparence.md`. Cette page décrit les skins complètes, d'un seul bloc.

Format Minecraft 1.8+ : **64 × 64 px**, ou **HD** 128, 256, 512 px (mêmes proportions). Le rendu est net
(pixel art), les calques capuche et veste sont transparents là où le PNG l'est. Gabarits : `docs/art/`.

## Ajouter ses skins, sans toucher au code

| Où | Pour qui | Comment |
|---|---|---|
| Glisser un PNG sur l'**écran d'accueil** | soi | copié dans le dossier des skins et choisi aussitôt |
| Dossier **`skins`** à côté de `Aleas.exe` | soi | déposer les PNG, puis « Recharger » à l'accueil |
| Dossier de données (bouton « Dossier des skins ») | soi | idem (`%APPDATA%\Godot\app_userdata\Aléas\skins` sous Windows) |
| `personnages/skins/` dans le projet | tout le monde | skin officielle, livrée avec le jeu ; le nom affiché se règle dans `donnees/skins.json` |

L'accueil montre l'aperçu en 3D (il tourne). Une image refusée reste dans la liste, grisée, avec la raison.

## En multijoueur

1. En rejoignant, le jeu envoie ta skin (le PNG) au serveur.
2. Le serveur la **vérifie** (PNG lisible, carrée, 64/128/256/512 px, **96 Kio au plus**) ; refusée, tu portes le
   Voyageur et un message te dit pourquoi.
3. Il la nomme `perso_` + empreinte du fichier (même image = même skin, envoyée une seule fois) et la **garde dans
   la sauvegarde** du monde tant qu'un personnage la porte.
4. Les autres joueurs reçoivent seulement le nom ; leur jeu **demande l'image une fois** au serveur, affiche le
   Voyageur le temps qu'elle arrive (une fraction de seconde), puis la vraie skin.

Sécurité : un nom de skin venant d'un joueur ne peut contenir que `a-z 0-9 _` ; une skin perso inconnue du
serveur est remplacée par le Voyageur ; un joueur ne peut pas demander plus de 300 skins par session.

Pas encore fait : choisir une skin perso depuis la **version web** (pas de dossier dans le navigateur ; un
bouton « Importer un PNG » viendra si besoin) ; changer de skin sans se reconnecter.

## Pour Arthy

Essayer une skin : glisser le PNG sur l'accueil du jeu (le plus simple), ou la visionneuse
`outils/art/visionneuse.tscn` dans Godot (toutes les skins et toutes les animations). Guide complet :
`docs/art/guide-arthy.md`.
