class_name Vie
extends RefCounted
## PALIER 5 — âge des personnages (joueurs et villageois), effets doux de l'âge et mort de vieillesse.
## L'âge avance avec le calendrier réel (1 an = 4 saisons). En attendant la dynastie et la réincarnation complètes
## (suite du palier 5), le Veilleur ramène l'âme d'un joueur dans un corps jeune, en lui laissant tout ce qu'il avait.
## Données : donnees/p5_vie.json · Plan : docs/paliers/palier-5.md

var sim: Simulation
var D: Dictionary


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	D = Donnees.vie


func initialiser(j: Dictionary, age: float) -> void:
	var bornes: Array = D.age_creation
	j.age_creation = clampf(age, float(bornes[0]), float(bornes[1]))
	j.cree_jour = sim.jours_calendrier()
	j.esperance = snappedf(randf_range(float(D.esperance[0]), float(D.esperance[1])), 0.1)


func age(j: Dictionary) -> float:
	if not j.has("age_creation"):
		return float(D.age_defaut)
	return float(j.age_creation) + (sim.jours_calendrier() - float(j.cree_jour)) / Calendrier.duree_annee()


## Fixe l'âge actuel (mode MJ) sans toucher à la date de création.
func definir_age(j: Dictionary, a: float) -> void:
	if not j.has("age_creation"):
		initialiser(j, a)
	j.age_creation = a - (sim.jours_calendrier() - float(j.cree_jour)) / Calendrier.duree_annee()


func facteur_progression(j: Dictionary) -> float:
	return float(D.effets_age.jeune.progression_x) if age(j) <= float(D.effets_age.jeune.jusqu_a) else 1.0


func est_ancien(j: Dictionary) -> bool:
	return age(j) >= float(D.effets_age.ancien.des)


func facteur_endurance(j: Dictionary) -> float:
	return float(D.effets_age.ancien.endurance_x) if est_ancien(j) else 1.0


func tranche(j: Dictionary) -> String:
	var a := age(j)
	return "jeune" if a <= float(D.effets_age.jeune.jusqu_a) else ("ancien" if a >= float(D.effets_age.ancien.des) else "")


## Vérifié de temps en temps : arrivé au bout de son espérance de vie, on s'éteint.
func verifier(j: Dictionary) -> void:
	if not j.has("esperance") or age(j) < float(j.esperance):
		return
	if j.get("pnj", false):
		sim.village.mort_de_vieillesse(j)
		return
	var ancien := int(age(j))
	definir_age(j, float(D.age_reincarnation))
	j.esperance = snappedf(randf_range(float(D.esperance[0]), float(D.esperance[1])), 0.1)
	sim._dialogue(j, "Le Veilleur", [
		"Ton souffle s'est fait court, puis s'est tu. %d ans : une longue route." % ancien,
		"Une main froide se pose sur ton front. « Pas encore. » Tu rouvres les yeux dans un corps de %d ans." % int(D.age_reincarnation),
		"(Provisoire : la dynastie et la réincarnation complètes viendront avec la suite du palier 5.)"], [])
	sim.journal.emit("mort de vieillesse et retour : %s (%d ans)" % [j.pseudo, ancien])
