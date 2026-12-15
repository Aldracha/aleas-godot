extends Node
## PALIER 7 — critères d'acceptation (docs/paliers/palier-7.md).

const CRITERES := [
	"Échange : modification -> confirmations annulées ; déconnexion -> rien ne bouge ; pas de duplication",
	"Lettre : arrive après le délai, même destinataire hors ligne",
	"Guilde : rangs et droits du coffre respectés",
	"Brouillard propre à chaque joueur ; carte = zone explorée par son auteur",
	"Route : vitesse accrue, identique client/serveur",
	"Au-delà du seuil monétaire : plus de brigands (simulation robots)",
]


func _ready() -> void:
	var a := {"pseudo": "A", "inventaire": {"Item_Res_Bois": 10}, "bourse": 50}
	var b := {"pseudo": "B", "inventaire": {"Item_Res_Pierre": 4}, "bourse": 5}
	var ok: bool = Echanges.appliquer(a, b, {"Item_Res_Bois": 10}, {"Item_Res_Pierre": 4}, 20, 0) == "" \
		and a.inventaire == {"Item_Res_Pierre": 4} and b.inventaire == {"Item_Res_Bois": 10} and a.bourse == 30 and b.bourse == 25
	# échange impossible : rien ne doit bouger
	var avant := [a.duplicate(true), b.duplicate(true)]
	ok = ok and Echanges.appliquer(a, b, {"Item_Res_Pierre": 5}, {}, 0, 0) != "" and a == avant[0] and b == avant[1]
	ok = ok and Echanges.appliquer(a, b, {}, {}, 999, 0) != "" and a == avant[0]
	print("PALIER7 échange atomique : ", "OK" if ok else "ÉCHEC")
	for c in CRITERES:
		print("PALIER7 À FAIRE : ", c)
	get_tree().quit(0 if ok else 1)
