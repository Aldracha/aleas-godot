# Palier 8 : application compagnon (gestion à distance, GDD §17.2)

**Branche** : `palier-8-application-compagnon`. **Dépend de** : palier 3 (comptes, serveur en ligne) et palier 7
(courrier). **Durée estimée** : 2 sessions.

## Objectif

Une **application web installable sur téléphone** (PWA, la même technique que Voies et Convois). Elle ne remplace pas
le jeu : le joueur y tient le rôle du seigneur qui gère ses affaires depuis chez lui (GDD).

## Contenu (GDD §17.2)

| Fonction | Détail |
|---|---|
| Courrier RP | Lire et écrire ses lettres (palier 7). L'acheminement prend le même délai qu'en jeu. |
| Foyer | Ses villageois : métier, humeur, repas. **Consignes** à l'intendant : changer de métier, priorités. |
| Réserves | Contenu de ses réserves, et alertes de seuil (« moins de 5 galettes »). |
| Animaux | Soins aux animaux domestiques (quand ils existeront, palier 6 ou plus tard). |
| Tableau de bord | Bourse, réputation, karma, saison, météo, événements du monde. |
| Notifications | Courrier reçu, villageois mécontent, événement des MJ. |

## La règle d'or (GDD)

L'application **ne doit donner aucun avantage** à qui l'utilise par rapport au joueur en jeu :
- **aucun effet immédiat** : une consigne est transmise à l'intendant, qui l'applique en jeu dans un délai d'une
  heure de jeu ;
- ni combat, ni échange en temps réel, ni déplacement du personnage ;
- ni vente, ni achat (à trancher : peut-être des « ordres » laissés à Berthe, exécutés le lendemain).

## Architecture

- `compagnon/` est un site statique : `index.html`, `app.js`, `manifest.webmanifest`, `sw.js`. Il est hébergé
  comme la version web, sur GitHub Pages ou sur le domaine du jeu.
- **Connexion** : les comptes Nakama, avec le même compte que le jeu. Elle passe par l'API REST de Nakama et
  fonctionne **déjà** avec le serveur Nakama de test (voir `app.js`).
- **Données** :
  - le serveur de jeu publie chaque minute, dans le stockage Nakama, un **résumé** par personnage (collection
    `aleas`, clé `resume`, lisible par son propriétaire seulement) ;
  - l'application y écrit ses **consignes** (clé `consignes`), que le serveur de jeu relève et applique en jeu,
    avec un délai.
- **Notifications** : les notifications de Nakama, plus le Web Push du navigateur. Sur iPhone, ça ne marche que si
  l'application est ajoutée à l'écran d'accueil.
- Plus tard : publication sur le Play Store en enveloppant la PWA (même méthode que celle prévue pour Voies et
  Convois).

## Fichiers de la branche

| Fichier | Rôle |
|---|---|
| `compagnon/index.html`, `app.js`, `manifest.webmanifest`, `sw.js` | Squelette de l'application, avec une connexion Nakama fonctionnelle |
| `scripts/serveur/p8_resume.gd` | `Resume` : construit le résumé publié pour l'application, et lit les consignes |
| `tests/test_palier8.gd` | Critères d'acceptation |

## Critères d'acceptation

1. On se connecte avec le même compte que le jeu, et on voit son personnage.
2. Le résumé (bourse, villageois, réserves) a moins de 2 minutes de retard sur le jeu.
3. Une consigne de métier prend effet en jeu après le délai prévu, et jamais avant.
4. Une lettre écrite depuis le téléphone arrive au destinataire en jeu avec le délai normal.
5. L'application s'installe sur Android (Chrome) et sur iPhone (Safari, « Sur l'écran d'accueil »), et s'ouvre
   hors ligne avec le dernier résumé.

## Décisions à prendre

- Autorise-t-on les **ordres de vente** à Berthe depuis l'application ? Ma recommandation : non au début.
- **Nom de l'application** : « Aléas — Le Domaine » ?
