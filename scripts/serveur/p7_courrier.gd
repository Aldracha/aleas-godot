class_name Courrier
extends RefCounted
## PALIER 7 — squelette. Lettres et colis avec délai d'acheminement selon la distance ; boîtes aux lettres.
## Prévu pour l'application compagnon (palier 8) : la boîte se lit aussi depuis le téléphone.

var D: Dictionary
var en_route: Array = []      # [{de, a, texte, sceau, pieces_jointes, arrive_a}]
var boites := {}              # cle de personnage -> [lettres arrivées]


func _init() -> void:
	D = Donnees.lire("res://donnees/p7_social.json").courrier


func delai_heures_jeu(distance_m: float) -> float:
	return maxf(float(D.delai_min_heures_jeu), distance_m / 100.0 * float(D.delai_heures_jeu_par_100m))


func envoyer(_de: Dictionary, _a_cle: String, _texte: String, _pieces: Dictionary) -> String:
	return "À implémenter (palier 7)."


## Appel chaque seconde : livre les lettres arrivées (même si le destinataire est hors ligne).
func acheminer(_temps: float) -> void:
	pass
