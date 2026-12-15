class_name Calendrier
extends RefCounted
## PALIER 5 — calendrier en temps réel (GDD : 1 saison = 2 semaines réelles, 1 an = 2 mois réels).
## Partagé par le client et le serveur ; seule l'heure du serveur fait foi (envoyée dans s_bienvenue).

const ORDRE := ["printemps", "ete", "automne", "hiver"]

var D: Dictionary


func _init() -> void:
	D = Donnees.lire("res://donnees/p5_saisons.json")


func jours_ecoules(unix: float) -> float:
	return (unix - float(D.epoque_depart_unix)) / 86400.0


## [année (1, 2…), saison (id), avancement dans la saison 0..1]
func date(unix: float) -> Array:
	var duree: float = float(D.duree_saison_jours_reels)
	var n := maxf(0.0, jours_ecoules(unix)) / duree
	var s := int(n) % 4
	return [int(n / 4.0) + 1, ORDRE[s], n - floorf(n)]


func saison(unix: float) -> Dictionary:
	return D.saisons[date(unix)[1]]
