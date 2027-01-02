class_name Meteo
extends RefCounted
## PALIER 5 — météo de la vallée (tirée selon la saison, forçable par un MJ) et température ressentie par chacun :
## saison, heure (lever et coucher), météo, altitude, feu proche, toit, vêtements. Effets : froid (énergie, faim),
## grand froid (vie), chaleur (soif). Données : donnees/p5_meteo.json · Plan : docs/paliers/palier-5.md

const PAS_DE_FORCAGE := -999.0

var sim: Simulation
var D: Dictionary
var actuelle := "beau"
var jusqu_a := 0.0                       # temps de jeu (secondes) de la prochaine bascule
var forcee := ""                         # météo imposée par un MJ ("" = naturelle)
var temperature_forcee := PAS_DE_FORCAGE # température de l'air imposée par un MJ
var _altitude_village := 0.0


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	D = Donnees.meteo
	var v := sim.monde.centre_de_vie()
	_altitude_village = sim.monde.hauteur(v.x, v.y)


func tirer(saison: String) -> String:
	var p: Dictionary = D.probabilites.get(saison, {"beau": 1.0})
	var r := randf()
	var c := 0.0
	for t in p:
		c += float(p[t])
		if r <= c:
			return t
	return "beau"


## Appelé chaque seconde par la simulation. Renvoie true si la météo a changé.
func entretenir() -> bool:
	var avant := actuelle
	if forcee != "":
		actuelle = forcee
	elif sim.temps >= jusqu_a:
		actuelle = tirer(sim.saison_actuelle())
		var h: Array = D.duree_heures_jeu
		jusqu_a = sim.temps + randf_range(float(h[0]), float(h[1])) / 24.0 * float(sim.R.duree_jour)
	if D.types[actuelle].get("arrose_champs", false):
		sim.pluie_du_jour = true
	return actuelle != avant


func forcer(type: String) -> String:
	if type == "auto":
		forcee = ""
		jusqu_a = 0.0
		return ""
	if not D.types.has(type):
		return "Météo inconnue. Possibles : %s, auto." % ", ".join(D.types.keys())
	forcee = type
	return ""


func nom() -> String:
	return D.types[actuelle].nom


## Température de l'air (°C) à cet endroit, maintenant.
func temperature_air(pos: Vector3) -> float:
	if temperature_forcee > PAS_DE_FORCAGE:
		return temperature_forcee
	var s := Calendrier.saison(sim.jours_calendrier())
	var h := Regles.heure(sim.temps, float(sim.R.duree_jour))
	var lum := Calendrier.lumiere(h, float(s.lever), float(s.coucher))
	var t := float(s.temperature_nuit) + (float(s.temperature_jour) - float(s.temperature_nuit)) * lum
	t += float(D.types[actuelle].temperature)
	t += float(Donnees.climat.get("chaleur", 0.0))               # le biome de la carte
	t += maxf(0.0, pos.y - _altitude_village) / 100.0 * float(D.temperature.altitude_par_100m)
	return t


## Température ressentie par un personnage : l'air, plus le feu, le toit, les vêtements et les bénédictions.
func ressentie(j: Dictionary) -> float:
	var T: Dictionary = D.temperature
	var t := temperature_air(j.pos)
	if sim.temps < float(j.get("mouille_fin", -1.0)) and not j.get("_pres_feu", false):
		t -= float(Donnees.chasse.nage.froid)          # trempé (un feu sèche)
	t += sim.chaleur_vetements(j)
	t += sim.bonus_chaleur(j)
	# le feu et le toit réchauffent qui a froid ; ils ne font pas suffoquer l'été : on s'en tient à l'écart (2 janvier)
	var lieu := (float(T.feu_proche) if j.get("_pres_feu", false) else 0.0) + (float(T.toit) if j.get("_pres_abri", false) else 0.0)
	return maxf(t, minf(t + lieu, float(T.confort)))


func sensation(t: float) -> String:
	var E: Dictionary = D.temperature.effets
	if t < float(E.froid_extreme.seuil):
		return "froid_extreme"
	if t < float(E.froid.seuil):
		return "froid"
	if t > float(E.chaud.seuil):
		return "chaud"
	return ""


## Une seconde de température pour ce personnage : mémorise [air, ressentie, sensation] et applique les effets.
func appliquer(j: Dictionary) -> void:
	var air := temperature_air(j.pos)
	var t := ressentie(j)
	var s := sensation(t)
	var avant: String = j.get("temperature", [0, 0, ""])[2]
	j.temperature = [snappedf(air, 0.1), snappedf(t, 0.1), s]
	var E: Dictionary = D.temperature.effets
	var J: Dictionary = j.jauges
	var g: Dictionary = sim.R.jauges
	match s:
		"froid", "froid_extreme":
			J.energie = maxf(0.0, J.energie - float(E.froid.energie_par_minute) / 60.0)
			J.faim = maxf(0.0, J.faim - float(g.faim_par_minute) * (float(E.froid.faim_x) - 1.0) / 60.0)
			if s == "froid_extreme":
				J.vie = maxf(0.0, J.vie - float(E.froid_extreme.vie_par_minute) / 60.0 * maxf(0.3, Attributs.facteur(j, "constitution_froid", "constitution")))
		"chaud":
			J.soif = maxf(0.0, J.soif - float(g.soif_par_minute) * (float(E.chaud.soif_x) - 1.0) / 60.0)
	if s != avant and s != "":
		sim._message(j, {"froid": "Tu as froid. Un feu, un toit ou des vêtements chauds t'aideraient.",
			"froid_extreme": "Le froid te mord jusqu'aux os : tu perds des forces. Trouve un feu, vite !",
			"chaud": "Il fait une chaleur écrasante : tu as soif plus vite."}[s], "voix")
