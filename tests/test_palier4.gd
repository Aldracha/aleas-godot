extends Node
## PALIER 4 — critères d'acceptation (docs/paliers/palier-4.md).

const CRITERES := [
	"Mode Sécurisé : ni vol ni prière, refus expliqué",
	"Changement de mode : gratuit une fois puis limité dans le temps",
	"Lettre conforme -> laissez-passer ; la porte de la cité refuse sans laissez-passer",
	"Réputation par faction avec oppositions (hors-la-loi vs cité)",
	"Offrande -> bénédiction temporaire visible puis expirée",
	"Monde 1024 m : 60 i/s sur le PC de Cédric (téléphone à mesurer)",
]


func _ready() -> void:
	var modes := ModesJeu.new()
	var f := Factions.new()
	var reps := {}
	f.modifier(reps, "hors_la_loi", 10.0)
	var ok := not modes.permet({"mode": "securise"}, "crime") and modes.permet({"mode": "hardcore"}, "crime") \
		and float(reps.cite_mere) < 0.0
	print("PALIER4 modes et oppositions de factions : ", "OK" if ok else "ÉCHEC")
	for c in CRITERES:
		print("PALIER4 À FAIRE : ", c)
	get_tree().quit(0 if ok else 1)
