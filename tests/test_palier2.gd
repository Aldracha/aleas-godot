extends Node
## PALIER 2 — critères d'acceptation (docs/paliers/palier-2.md). À transformer en vrais tests à l'implémentation.

const CRITERES := [
	"Synergie apprise seulement avec les 2 talents niveau 20 + quête réussie + écot payé",
	"Qualité des objets : répartition conforme à p2_qualite.json (±3 % sur 1000 tirages)",
	"Usure : une hache casse à sa durabilité et se répare à l'atelier",
	"Champ semé : pousse en N jours de jeu et donne la récolte prévue",
	"Villageois cultivateur : sème, récolte, dépose en réserve sur 3 jours",
	"Péremption : baies du sac pourrissent plus vite qu'en réserve",
	"Sauvegardes du palier 1 toujours chargées (migration inventaire)",
]


func _ready() -> void:
	# seul test déjà vérifiable : la table de qualité est bien formée
	var q := Donnees.lire("res://donnees/p2_qualite.json")
	var ok := true
	for t in q.tirage:
		ok = ok and absf(t.reduce(func(a, b): return a + b, 0.0) - 1.0) < 0.001
	print("PALIER2 table de qualité : ", "OK" if ok else "ÉCHEC")
	for c in CRITERES:
		print("PALIER2 À FAIRE : ", c)
	get_tree().quit(0 if ok else 1)
