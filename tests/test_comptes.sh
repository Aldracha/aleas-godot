#!/bin/bash
# Test 3 de la phase 0 : comptes Nakama.
# Prérequis : Nakama sur http://127.0.0.1:7350 avec session.encryption_key = $CLE (voir docs/phase0.md).
# Vérifie : jeton valide accepté ; sans compte refusé ; jeton falsifié refusé ; reprise du personnage
# par compte (même inventaire après reconnexion).
CLE=${CLE:-cle-de-session-de-test-aleas-a-changer}
cd "$(dirname "$0")/.."
LOG=/tmp/aleas-test-comptes; rm -rf $LOG; mkdir -p $LOG
rm -f ~/.local/share/godot/app_userdata/Aléas/monde_serveur.json
godot --headless -- --serveur --nakama-cle "$CLE" --duree 75 > $LOG/serveur.log 2>&1 &
sleep 3
godot --headless -- --robot --nom Mahaut --compte mahaut@exemple.fr --duree 30 > $LOG/mahaut1.log 2>&1 &
godot --headless -- --robot --nom Odon --compte odon@exemple.fr --duree 30 > $LOG/odon.log 2>&1 &
godot --headless -- --robot --nom SansCompte --duree 10 > $LOG/sans.log 2>&1 &
godot --headless -- --robot --nom Faussaire --compte faussaire@exemple.fr --jeton-falsifie --duree 10 > $LOG/faux.log 2>&1 &
sleep 32
sleep 2
godot --headless -- --robot --nom Mahaut --compte mahaut@exemple.fr --duree 8 > $LOG/mahaut2.log 2>&1
wait
echo "=== serveur"; grep -E "arrivée|refusée|départ|bilan" $LOG/serveur.log
for f in mahaut1 odon sans faux mahaut2; do echo "=== $f"; grep -E "compte|connecté|échec|bilan" $LOG/$f.log | cut -c1-260; done
