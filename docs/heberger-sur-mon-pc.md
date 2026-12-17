# Héberger le serveur sur son PC (avant de louer quoi que ce soit)

**Oui, c'est possible.** Le serveur d'Aléas est le même programme que le jeu (`Aleas.console.exe --headless -- --serveur`).
Il tourne très bien sur ton PC. Les seules limites : le PC doit rester allumé, et ne pas se mettre en veille,
pendant que les autres jouent. Le monde est sauvegardé toutes les 30 secondes dans
`%APPDATA%\Godot\app_userdata\Aléas\monde_serveur.json`.

Il y a quatre façons de faire, de la plus simple à la plus ouverte :

| Façon | Pour qui | Version Windows | Version navigateur | Ce qu'il faut |
|---|---|---|---|---|
| A. Réseau local | Toi et ta famille, à la maison | oui | non | rien de plus |
| B. Tailscale (réseau privé) | Arthy et quelques testeurs de confiance | oui | non | Tailscale installé chez chacun |
| C. Tunnel Cloudflare | N'importe qui, y compris sur téléphone | oui | **oui** | `cloudflared.exe` sur ton PC |
| D. Ouvrir un port de la box | — | oui | non | réglage de la box ; **déconseillé** |

## A. Réseau local (déjà prêt)
1. Double-clique sur `Jouer-Windows\Serveur-seul.bat`. Une fenêtre noire s'ouvre : c'est le serveur. Le fermer
   l'arrête.
2. Pour jouer sur ton PC : lance `Aleas.exe`, puis « Rejoindre » avec `ws://127.0.0.1:9080`.
3. Sur un autre PC de la maison : « Rejoindre » avec `ws://ADRESSE-DE-TON-PC:9080`. L'adresse s'obtient avec
   `ipconfig`, à la ligne « Adresse IPv4 ».

## B. Avec Arthy chez elle : Tailscale (ma recommandation pour commencer)
Tailscale crée un petit réseau privé entre vos PC, **sans rien ouvrir sur ta box**. Il est gratuit pour un usage
personnel (vérifie les conditions actuelles sur leur site).
1. Installez Tailscale, toi et Arthy, et connectez-vous. Ensuite, invite Arthy dans ton réseau (bouton « Share »
   ou « Invite » de la console Tailscale).
2. Sur ton PC, Tailscale affiche ton adresse privée, du genre `100.x.y.z`.
3. Lance `Serveur-seul.bat`.
4. Arthy lance `Aleas.exe`, puis « Rejoindre » avec `ws://100.x.y.z:9080`.

Avantages : c'est simple et privé, personne d'autre ne peut se connecter, et ton adresse Internet reste cachée.
Limite : chaque joueur doit installer Tailscale, et la version navigateur ne fonctionne pas (elle exige un `wss://`
chiffré).

## C. Ouvert à tous, même dans le navigateur : tunnel Cloudflare
Le tunnel Cloudflare « rapide » donne une adresse publique chiffrée (`https://quelque-chose.trycloudflare.com`)
qui mène à ton serveur. Il n'y a **pas de compte à créer** ni de port à ouvrir.
1. Télécharge `cloudflared` pour Windows (site officiel de Cloudflare) et place `cloudflared.exe` dans
   `Jouer-Windows`.
2. Double-clique sur `Serveur-internet.bat` : il lance le serveur, puis le tunnel.
3. Dans la fenêtre du tunnel, repère la ligne `https://xxxx-xxxx.trycloudflare.com`.
4. Les joueurs mettent `wss://xxxx-xxxx.trycloudflare.com` (même adresse, avec `wss` au lieu de `https`) :
   - dans la **version navigateur** (aldracha.github.io/aleas-godot), y compris sur téléphone ;
   - ou dans la version Windows.

Limites :
- **l'adresse change à chaque lancement** : il faut la redonner aux joueurs. Pour une adresse fixe, il faut un compte
  Cloudflare et un nom de domaine (on arrive alors au palier 3) ;
- c'est fait pour des tests, pas pour un serveur ouvert en permanence.

## D. Ouvrir un port sur la box (déconseillé)
Rediriger le port 9080 de la box vers ton PC marche pour la version Windows (`ws://TON-IP-PUBLIQUE:9080`). Mais :
- ton adresse Internet devient visible de tous ;
- elle peut changer (il faut alors un DNS dynamique) ;
- la version navigateur ne fonctionne toujours pas (pas de `wss://`).

B et C font mieux, sans ces défauts.

## Et les comptes (Nakama) ?
Ce n'est **pas nécessaire pour tester** : sans comptes, chaque joueur est reconnu par le nom de son personnage.
C'est suffisant entre amis, mais n'importe qui peut prendre le nom d'un autre s'il le connaît.
Si tu veux les comptes sur ton PC, il faut Docker Desktop et les fichiers de `deploy/` (branche
`palier-3-en-ligne`). Je préparerai une version « PC » le jour où tu le souhaites.

## Sécurité, en bref
- Le serveur fait autorité : un joueur ne peut ni se téléporter, ni créer des objets, ni récolter à distance. Les
  tests le vérifient.
- Ne laisse le serveur ouvert (C ou D) que pendant les sessions de jeu.
- Le serveur n'a accès qu'à son fichier de sauvegarde. Ne le lance pas en administrateur.
