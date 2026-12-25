#!/bin/bash
# Test 2 de la phase 0 : un serveur dédié + 8 clients robots en WebSocket (dont 1 tricheur).
# Usage : bash tests/test_reseau.sh [durée en secondes]
DUREE=${1:-60}
cd "$(dirname "$0")/.."
LOG=/tmp/aleas-test-reseau; rm -rf $LOG; mkdir -p $LOG
rm -f ~/.local/share/godot/app_userdata/Aléas/monde_serveur.json
godot --headless -- --serveur --duree $((DUREE + 16)) > $LOG/serveur.log 2>&1 &
sleep 3
NOMS=(Aubin Bérengère Clotaire Douce Enguerrand Firmine Gautier)
for n in "${NOMS[@]}"; do
  godot --headless -- --robot --nom "$n" --duree $DUREE > "$LOG/robot-$n.log" 2>&1 &
  sleep 0.3
done
godot --headless -- --robot --nom Tricheur --tricheur --duree $DUREE > $LOG/robot-Tricheur.log 2>&1 &
wait
echo "=== serveur"; grep -E "bilan|arrivée|départ|construit|ERROR" $LOG/serveur.log | head -40
for f in $LOG/robot-*.log; do echo "=== $(basename $f .log)"; grep -E "connecté|bilan|ERROR|échec" "$f" | head -5; grep -c "entend" "$f" | sed 's/^/répliques entendues : /'; done
