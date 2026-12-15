class_name Meteo
extends RefCounted
## PALIER 5 — squelette. Tirage de la météo par zone et calcul de la température ressentie.
## Plan : docs/paliers/palier-5.md · Données : donnees/p5_meteo.json

var D: Dictionary
var actuelle := "beau"
var jusqu_a := 0.0          # temps de jeu (secondes) de la prochaine bascule


func _init() -> void:
	D = Donnees.lire("res://donnees/p5_meteo.json")


func tirer(saison: String) -> String:
	var p: Dictionary = D.probabilites.get(saison, {"beau": 1.0})
	var r := randf()
	var c := 0.0
	for t in p:
		c += float(p[t])
		if r <= c:
			return t
	return "beau"


## Température ressentie (°C) d'un personnage : saison, nuit, altitude, météo, feu, toit, vêtements.
func temperature(_j: Dictionary, _saison: Dictionary, _heure: float) -> float:
	# À FAIRE : D.temperature (altitude_par_100m, feu_proche, toit, vetement_chaud).
	return 15.0
