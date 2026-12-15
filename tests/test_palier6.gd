extends Node
## PALIER 6 — critères d'acceptation (docs/paliers/palier-6.md).

const CRITERES := [
	"Errant (Sécurisé) : ne peut pas attaquer un joueur ; aucun loup ne l'attaque",
	"Duel en Modéré : acceptation obligatoire, pas de mort définitive",
	"Attaque hors portée ou avant la recharge refusée (client tricheur)",
	"Cerf fuit, sanglier charge si blessé, loup attaque la nuit en meute",
	"20 joueurs dispersés : animaux sous le plafond, débit < 5 Ko/s par joueur",
	"Chaîne chasse -> dépeçage -> tannerie -> cuir -> vêtement",
]


func _ready() -> void:
	var c := Combat.new()
	var a := {"id": 1, "pos": Vector3.ZERO, "mode": "securise"}
	var b := {"id": 2, "pos": Vector3(1, 0, 0), "mode": "hardcore"}
	var f := Faune.new(null)
	var ok: bool = c.refus_attaque(a, b, "poings", 10.0).contains("Errant") and not f.peut_cibler("loup", {"mode": "securise"}) \
		and f.peut_cibler("loup", {"mode": "hardcore"}) and not f.peut_cibler("cerf", {"mode": "hardcore"})
	print("PALIER6 règles de mode (combat et faune) : ", "OK" if ok else "ÉCHEC")
	for cr in CRITERES:
		print("PALIER6 À FAIRE : ", cr)
	get_tree().quit(0 if ok else 1)
