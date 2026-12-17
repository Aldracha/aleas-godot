# Palier 3 : en ligne (serveur hébergé, comptes, outils des MJ)

**Branche** : `palier-3-en-ligne`. **Dépend de** : phase 0 (déjà validée : serveur Godot, WebSocket, Nakama).

## État au 17 décembre 2026 : le mode MJ est fait (40 tests dans `tests/test_palier3.gd`)

Commandes `/mj …` et panneau F10, rôles « mj » (raconter) et « test » (régler les personnages), journal d'audit.
Mode d'emploi : `docs/mode-mj.md`. Le reste du palier (serveur loué, Docker, persistance PostgreSQL, rôles attachés
aux comptes Nakama, console web des MJ) attend le choix du serveur.
**Durée estimée** : 2 sessions, plus une soirée de mise en place avec Cédric (achat du serveur et du nom de domaine).

## Objectif

Qu'Arthy et les testeurs puissent jouer **ensemble depuis chez eux**, sur un monde qui tourne en permanence,
avec un vrai compte, des sauvegardes et des outils pour les MJ.

## Contenu

### 1. Hébergement
- **Un petit serveur virtuel (VPS)** sous Linux : 2 processeurs et 4 Go de mémoire suffisent pour 20 à 50 joueurs
  d'après les mesures de la phase 0 (environ 2,7 Ko/s par joueur, villageois compris).
  Prix indicatif : 5 à 10 € par mois chez un hébergeur européen, à vérifier au moment du choix.
- **Un nom de domaine** (environ 10 € par an), par exemple `aleas-jeu.fr`. Il est nécessaire pour le chiffrement
  TLS, sans lequel la version navigateur ne peut pas se connecter (le navigateur bloque `ws://` depuis une page en
  `https://`).
- **Docker Compose** lance tout d'un coup : PostgreSQL, Nakama, le serveur de jeu Godot et Caddy. Caddy obtient le
  certificat TLS tout seul et sert de porte d'entrée. Fichiers : `deploy/`.
  - `wss://aleas-jeu.fr/jeu` mène au serveur de jeu ;
  - `https://aleas-jeu.fr/comptes` mène à l'API de Nakama ;
  - la console d'administration de Nakama n'est **pas** exposée : on y accède par un tunnel SSH.

### 2. Comptes dans le jeu
- L'écran d'accueil propose « Se connecter » et « Créer un compte » (e-mail et mot de passe), ainsi que la
  récupération du mot de passe par Nakama.
- Le jeton est gardé de façon sûre entre deux lancements et renouvelé avant expiration (refresh token de Nakama).
- **Un compte peut avoir 1 personnage**, comme le prévoit le GDD. Le 2e et le 3e personnage (abonnement) viendront
  plus tard, sans priorité.

### 3. Persistance
- On remplace le fichier JSON du serveur par **PostgreSQL** (via le stockage de Nakama, ou un schéma à nous).
  **Recommandation** : un schéma à nous (tables `personnages`, `structures`, `reserves`, `villageois`, `monde`),
  écrit par le serveur Godot à travers un petit service HTTP local. Le stockage de Nakama est pratique, mais mal
  adapté aux requêtes des MJ (« qui a volé quoi »).
- Sauvegarde incrémentale toutes les 30 s, et sauvegarde complète chaque nuit, gardée 14 jours.
  **Restauration testée.**

### 4. Outils des MJ (GDD §8)
- Les rôles Joueur, MJ et Administrateur sont stockés dans les métadonnées du compte Nakama.
- Commandes en jeu, réservées aux MJ : `/mj annonce`, `/mj teleporter`, `/mj meteo` (palier 5), `/mj evenement`,
  `/mj sanction`. **Le GDD interdit au MJ de créer de la monnaie ou de modifier les statistiques en direct.**
  Ces commandes n'existent donc pas, et tout est journalisé.
- Une console web des MJ (`outils/mj/`) : joueurs connectés, journal (constructions, vols, morts, commerce),
  signalements, préparation d'événements programmés.
- **Signalement** par les joueurs : `/signaler` avec les 50 dernières lignes de chat autour.

### 5. Exploitation
- Mise à jour sans perte : arrêt propre (sauvegarde), puis redémarrage, et les joueurs sont reconnectés
  automatiquement.
- Surveillance : processeur, mémoire, joueurs, ticks en retard. Une alerte si le serveur est tombé.
- Télémétrie de Nakama désactivée et clés de test remplacées (voir la phase 0).

## Fichiers de la branche

| Fichier | Rôle |
|---|---|
| `deploy/docker-compose.yml`, `Caddyfile`, `nakama.yml`, `Dockerfile.serveur`, `.env.exemple`, `LISEZMOI.md` | Mise en ligne |
| `scripts/serveur/p3_admin.gd` | `AdminMJ` : rôles, commandes MJ, journal d'audit |
| `scripts/serveur/p3_persistance.gd` | `Persistance` : interface de sauvegarde (JSON aujourd'hui, PostgreSQL demain) |
| `outils/mj/index.html` | Squelette de la console des MJ |
| `tests/test_palier3.gd` | Critères d'acceptation |

**Points d'accroche** :
- `Simulation.sauvegarder()` et `_charger()` passent par `Persistance`.
- `Simulation._chat` : les messages qui commencent par `/mj` vont à `AdminMJ`.
- `accueil.gd` : écran de connexion et de création de compte, avec le jeton mémorisé.
- `Reseau.rejoindre` : reconnexion automatique.

## Critères d'acceptation

1. Depuis deux connexions Internet différentes, deux joueurs se voient, se parlent et échangent.
2. La version navigateur sur GitHub Pages se connecte en `wss://`.
3. Un redémarrage du serveur ne perd rien de plus que les 30 dernières secondes.
4. Une sauvegarde de la nuit est restaurée sur une copie du serveur.
5. Une commande `/mj` tapée par un joueur ordinaire est refusée et journalisée.
6. 50 clients robots tiennent 30 minutes sur le VPS, avec un tick à moins de 10 ms.

## Décisions à prendre (Cédric)

- **Hébergeur et budget** : ma recommandation est un VPS européen à 2 vCPU et 4 Go.
- **Nom de domaine.**
- Qui sont les **premiers MJ** ? Arthy, sans doute.
- **Qui peut s'inscrire** : sur invitation (code) pendant les tests ? Je recommande oui.
