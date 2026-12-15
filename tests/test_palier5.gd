extends Node
## PALIER 5 — critères d'acceptation (docs/paliers/palier-5.md).

const CRITERES := [
	"Même saison pour tous, change toutes les 2 semaines réelles (date du serveur)",
	"Hiver : neige au-dessus de l'altitude prévue, pas de repousse des baies",
	"Froid sans feu ni vêtement : l'énergie baisse plus vite ; près d'un feu, non",
	"Mode Sécurisé : la météo n'affecte pas les jauges",
	"Hardcore : à la mort, choix héritier / réincarnation, tombe visible",
	"Enfant : grandit avec le calendrier, devient héritier jouable",
]


func _ready() -> void:
	var c := Calendrier.new()
	var e: float = float(c.D.epoque_depart_unix)
	var j := 86400.0
	var ok: bool = c.date(e + j)[1] == "printemps" and c.date(e + 15 * j)[1] == "ete" and c.date(e + 43 * j)[1] == "hiver" \
		and c.date(e + 57 * j)[0] == 2
	var m := Meteo.new()
	var t := {}
	for i in 2000:
		var x := m.tirer("hiver")
		t[x] = t.get(x, 0) + 1
	ok = ok and not t.has("orage") and t.has("neige")
	print("PALIER5 calendrier et tirages météo : ", "OK" if ok else "ÉCHEC", " ", t)
	for cr in CRITERES:
		print("PALIER5 À FAIRE : ", cr)
	get_tree().quit(0 if ok else 1)
