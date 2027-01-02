#!/bin/bash
# Lance TOUS les tests et affiche un bilan. Usage : bash tests/lancer_tests.sh [--rapide]
#   --rapide : sans le test réseau (60 s) ni le test des comptes (Nakama requis)
cd "$(dirname "$0")/.."
godot --headless --import >/dev/null 2>&1
BILAN=()
lancer() {   # nom, commande, motif de la ligne de bilan
  local sortie; sortie=$(eval "$2" 2>&1); local code=$?
  local ligne; ligne=$(echo "$sortie" | grep -E "$3" | tail -1)
  BILAN+=("$( [ $code -eq 0 ] && echo "OK    " || echo "ÉCHEC " ) $1 — ${ligne:-code $code}")
  [ $code -eq 0 ] || BILAN+=("$(echo "$sortie" | grep -E "^ +(ÉCHEC|échec) |SCRIPT ERROR" | head -8)")
}
lancer "Relief (serveur = affichage)"  "timeout 120 godot --headless res://tests/test_relief.tscn" "RELIEF (OK|ÉCHEC)"
lancer "Fonctionnalités (serveur)"     "timeout 300 godot --headless res://tests/test_fonctionnalites.tscn" "^FONCTIONNALITES"
lancer "Scénario du palier 1"          "timeout 300 godot --headless res://tests/test_palier1.tscn" "^PALIER1"
lancer "Palier 2 (équipement, artisanat, cultures)" "timeout 300 godot --headless res://tests/test_palier2.tscn" "^PALIER2"
lancer "Palier 3 (mode MJ)" "timeout 300 godot --headless res://tests/test_palier3.tscn" "^PALIER3"
lancer "Palier 4 (factions, foi)" "timeout 300 godot --headless res://tests/test_palier4.tscn" "^PALIER4"
lancer "Attributs, panthéon, skins (GDD v0.3)" "timeout 300 godot --headless res://tests/test_attributs.tscn" "^ATTRIBUTS"
lancer "Construction (plans, chantiers, étages)" "timeout 300 godot --headless res://tests/test_construction.tscn" "^CONSTRUCTION"
lancer "Palier 5 (saisons, météo, température, âge)" "timeout 300 godot --headless res://tests/test_palier5.tscn" "^PALIER5"
lancer "Animations, postures, gestes (lot 2)" "timeout 300 godot --headless res://tests/test_animations.tscn" "^ANIMATIONS"
lancer "Apparence, tenue, âge, barbière (lot 4)" "timeout 300 godot --headless res://tests/test_apparence.tscn" "^APPARENCE"
lancer "Dépouilles, cimetière, torches (29/12)" "timeout 300 godot --headless res://tests/test_corps.tscn" "^CORPS"
lancer "Portes, serrures, clés, enseignes (29/12)" "timeout 300 godot --headless res://tests/test_portes.tscn" "^PORTES"
lancer "Crochetage : serrures, bruit, gardes, coffres (01/01)" "timeout 300 godot --headless res://tests/test_crochetage.tscn" "^CROCHETAGE"
lancer "Couture : patrons, teintures, motifs, formes (01/01)" "timeout 300 godot --headless res://tests/test_couture.tscn" "^COUTURE"
lancer "Bornage des terrains, permis, architecte (29/12)" "timeout 300 godot --headless res://tests/test_bornage.tscn" "^BORNAGE"
lancer "Carte du val, ville, grottes, métaux (29/12)" "timeout 300 godot --headless res://tests/test_carte.tscn" "^CARTE"
lancer "Tableaux, tapis, bas-reliefs, accroche (29/12)" "timeout 120 godot --headless res://tests/test_art.tscn" "^ART"
lancer "Mobilier et décor (29/12)" "timeout 120 godot --headless res://tests/test_meubles.tscn" "^MEUBLES"
lancer "Éditeur d'architecte : biais, toits, ouvertures (29/12)" "timeout 300 godot --headless res://tests/test_architecte.tscn" "^ARCHITECTE"
lancer "Modèles 3D à squelette (mannequin)" "timeout 300 godot --headless res://tests/test_modeles.tscn" "^MODELES"
lancer "Kits de Quaternius (ville habillée)" "timeout 300 godot --headless res://tests/test_kits.tscn" "^KITS"
lancer "Arbres, plantes, rochers : pack nature (30/12)" "timeout 300 godot --headless res://tests/test_nature.tscn" "^NATURE"
lancer "Animaux animés (30/12)" "timeout 300 godot --headless res://tests/test_animaux.tscn" "^ANIMAUX"
lancer "Toits, terrasses, étages à part (31/12)" "timeout 300 godot --headless res://tests/test_toits.tscn" "^TOITS"
lancer "Tous les morceaux du kit : formes, avancées, aimant (31/12)" "timeout 300 godot --headless res://tests/test_morceaux.tscn" "^MORCEAUX"
lancer "Arbres et rochers solides, ponts, cheminées (02/01)" "timeout 300 godot --headless res://tests/test_solides.tscn" "^SOLIDES"
lancer "Cheminées des maisons de joueurs (02/01)" "timeout 300 godot --headless res://tests/test_cheminees.tscn" "^CHEMINEES"
lancer "Graphismes : herbe, fumées, reflet, niveaux (01/01)" "timeout 300 godot --headless res://tests/test_rendu.tscn" "^RENDU"
lancer "Modèles 3D des joueurs (30/12)" "timeout 300 godot --headless res://tests/test_ajouts.tscn" "^AJOUTS"
lancer "Mode créatif : murs, maisons, objets, personnages (30/12)" "timeout 300 godot --headless res://tests/test_creatif.tscn" "^CREATIF"
lancer "Mode créatif : relief, eau, mines, cartes vierges (01/01)" "timeout 300 godot --headless res://tests/test_terrain.tscn" "^TERRAIN"
lancer "Plusieurs cartes : voyage, carte dessinée jouable, mines à étages (01/01)" "timeout 300 godot --headless res://tests/test_voyage.tscn" "^VOYAGE"
lancer "Corps des personnages : visages, coiffures, habits (29/12)" "timeout 300 godot --headless res://tests/test_corps_aleas.tscn" "^CORPS_ALEAS"
lancer "Élevage, montures, attelages (lot 7)" "timeout 300 godot --headless res://tests/test_elevage.tscn" "^ELEVAGE"
lancer "Chasse, pêche, eau, chutes (lot 6)" "timeout 300 godot --headless res://tests/test_chasse.tscn" "^CHASSE"
lancer "Poids, sacs, brouettes (lot 5)" "timeout 300 godot --headless res://tests/test_charge.tscn" "^CHARGE"
lancer "Parcelles et propriété (lot 8)" "timeout 300 godot --headless res://tests/test_parcelles.tscn" "^PARCELLES"
lancer "Retours de test du 28/12 (lot 1)" "timeout 300 godot --headless res://tests/test_retours.tscn" "^RETOURS"
lancer "Capitale, gardes, faune, lettres, cartes (nuit de Noël)" "timeout 300 godot --headless res://tests/test_capitale.tscn" "^CAPITALE"
lancer "Interface (partie jouée)"      "timeout 300 godot --headless res://tests/test_client.tscn" "^CLIENT"
if [ "$1" != "--rapide" ]; then
  lancer "Réseau : serveur + 8 clients"  "timeout 200 bash tests/test_reseau.sh 45 && ! grep -q 'échec' /tmp/aleas-test-reseau/robot-*.log && grep -q '\"joueurs_visibles\":[1-7]' /tmp/aleas-test-reseau/robot-Aubin.log" "bilan"
  lancer "Réseau : une carte reçue du serveur, voyage" "timeout 200 bash tests/test_reseau_cartes.sh" "^RESEAU_CARTES"
  if curl -s -o /dev/null http://127.0.0.1:7350/healthcheck; then
    lancer "Comptes Nakama" "timeout 200 bash tests/test_comptes.sh | grep -q 'Faussaire. échec' && echo comptes OK" "comptes OK"
  else
    BILAN+=("—      Comptes Nakama — ignoré (Nakama n'est pas lancé)")
  fi
fi
echo; echo "=========== BILAN DES TESTS ==========="
printf '%s\n' "${BILAN[@]}"
! printf '%s\n' "${BILAN[@]}" | grep -q "^ÉCHEC"
