# Mise en ligne (palier 3 — préparation)

1. Louer un VPS Linux (2 vCPU, 4 Go), y installer Docker.
2. Faire pointer le nom de domaine vers l'adresse IP du VPS (enregistrement A).
3. `git clone https://github.com/Aldracha/aleas-godot && cd aleas-godot/deploy && cp .env.exemple .env` puis remplir `.env`.
4. `docker compose up -d` — Caddy obtient le certificat TLS tout seul.
5. Dans le jeu : « Rejoindre » `wss://DOMAINE/jeu`, service de comptes `https://DOMAINE/comptes`.
6. Console Nakama : `ssh -L 7351:127.0.0.1:7351 utilisateur@VPS` puis http://127.0.0.1:7351

À faire pendant l'implémentation : clé serveur Nakama côté client (aujourd'hui `cle-serveur-aleas-test` en dur dans
`scripts/client/comptes.gd`), sauvegardes nocturnes PostgreSQL, surveillance, redémarrage sans perte.
