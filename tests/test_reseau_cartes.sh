#!/bin/bash
# Un serveur dédié et un client sans aucune carte : la carte arrive par le réseau, et l'on passe de l'une à l'autre.
cd "$(dirname "$0")/.."
LOG=/tmp/aleas-test-cartes; rm -rf $LOG; mkdir -p $LOG
D=~/.local/share/godot/app_userdata/Aléas; rm -f "$D"/monde_serveur*.json
godot --headless -- --serveur --depart-libre --duree 110 > $LOG/serveur.log 2>&1 &
S=$!
for k in $(seq 60); do grep -q "en écoute" $LOG/serveur.log && break; sleep 0.5; done
timeout 100 godot --headless res://tests/test_reseau_cartes.tscn > $LOG/client.log 2>&1; R=$?
kill $S 2>/dev/null; wait $S 2>/dev/null
grep -E "carte ouverte|voyage|arrivée|ERROR" $LOG/serveur.log | head -20
grep -E "^  (OK|ÉCHEC|de )|^RESEAU|échec|SCRIPT ERROR" $LOG/client.log
exit $R
