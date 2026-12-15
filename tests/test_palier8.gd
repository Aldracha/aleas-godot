extends Node
## PALIER 8 — critères d'acceptation (docs/paliers/palier-8.md).

const CRITERES := [
	"Connexion avec le même compte que le jeu",
	"Résumé (bourse, villageois, réserves) < 2 min de retard",
	"Consigne de métier appliquée en jeu après le délai, jamais avant",
	"Lettre écrite sur téléphone arrive en jeu avec le délai normal",
	"Installation Android et iPhone, ouverture hors ligne avec le dernier résumé",
]


class FauxReseau:
	extends Node
	func vers(_id: int, _m: StringName, _a: Array) -> void:
		pass


func _ready() -> void:
	var sim := Simulation.new(FauxReseau.new(), "")
	sim.ajouter_joueur(1, "Testeur", "voyageur")
	var r := Resume.construire(sim, sim.joueurs[1])
	var ok: bool = r.pseudo == "Testeur" and r.has("reserves") and r.has("foyer")
	print("PALIER8 résumé pour l'application : ", "OK" if ok else "ÉCHEC")
	for c in CRITERES:
		print("PALIER8 À FAIRE : ", c)
	sim.free()
	get_tree().quit(0 if ok else 1)
