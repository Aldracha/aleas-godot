class_name Faune
extends RefCounted
## PALIER 6 — squelette. Animaux qui n'existent qu'autour des joueurs (zones d'intérêt), comportements, butin.
## Plan : docs/paliers/palier-6.md · Données : donnees/p6_faune.json

var sim: Simulation
var D: Dictionary
var animaux := {}         # id -> {espece, pos, vie, etat (errer|fuir|charger|attaquer), cible}


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	D = Donnees.lire("res://donnees/p6_faune.json")


## Fait apparaître ou disparaître les animaux autour des joueurs (appel chaque seconde).
func gerer_population(_heure: float, _saison: String) -> void:
	pass


## Comportement d'un animal (appel à chaque tick) : renvoie une direction comme le cerveau des villageois.
func penser(_a: Dictionary) -> Vector2:
	return Vector2.ZERO


## Un Errant (mode Sécurisé) n'est jamais pris pour cible par un animal agressif.
func peut_cibler(espece: String, j: Dictionary) -> bool:
	if D.especes.get(espece, {}).get("comportement", "") != "agressif":
		return false
	return j.get("mode", "securise") != "securise"
