class_name Agriculture
extends RefCounted
## PALIER 2 — champs (semer, arroser, pousser jour après jour, récolter) et péremption des aliments frais.
## Un champ est une structure « champ » qui porte : culture, jours (jours de pousse arrosés), arrose (aujourd'hui).
## Données : donnees/p2_cultures.json · Plan : docs/paliers/palier-2.md

const GRAINES_PAR_SEMIS := 2

var sim: Simulation
var D: Dictionary


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	D = Donnees.cultures


func preparer(s: Dictionary) -> void:
	s.culture = ""
	s.jours = 0
	s.arrose = false


func est_mur(s: Dictionary) -> bool:
	return s.get("culture", "") != "" and int(s.jours) >= int(D.cultures[s.culture].pousse_jours)


## Stade affiché : 0 friche ou semé, 1 pousses, 2 à mi-chemin, 3 mûr.
static func stade(s: Dictionary) -> int:
	var c: String = s.get("culture", "")
	if c == "":
		return 0
	var total := float(Donnees.cultures.cultures[c].pousse_jours)
	var f := float(s.get("jours", 0)) / total
	return 3 if f >= 1.0 else (2 if f >= 0.5 else (1 if float(s.get("jours", 0)) > 0 or s.get("arrose", false) else 0))


## Saison où l'on peut semer cette culture (dès le palier 5 ; avant, toujours).
func saison_permet(culture: String) -> bool:
	var saison := sim.saison_actuelle()
	return saison == "" or saison in D.cultures[culture].get("saisons", [])


func dialogue(j: Dictionary, s: Dictionary) -> void:
	var lignes := []
	var choix := []
	var a_moi: bool = s.get("proprio", "") == j.cle
	var id := int(s.id)
	if s.culture == "":
		lignes.append("Un champ en friche, prêt à être semé%s." % ("" if a_moi else " (celui de %s)" % s.par))
		if a_moi:
			var une := false
			for c in D.cultures:
				var def: Dictionary = D.cultures[c]
				if int(j.inventaire.get(def.graine, 0)) >= GRAINES_PAR_SEMIS:
					une = true
					if saison_permet(c):
						choix.append({"texte": "Semer : %s (%d graines)" % [def.nom.to_lower(), GRAINES_PAR_SEMIS], "type": "semer", "args": [id, c]})
					else:
						lignes.append("Ce n'est pas la saison du %s." % def.nom.to_lower())
			if not une:
				lignes.append("Il te faut des graines (Berthe en vend).")
	else:
		var def: Dictionary = D.cultures[s.culture]
		if est_mur(s):
			lignes.append("Le %s est mûr !" % def.nom.to_lower())
			if a_moi:
				choix.append({"texte": "Récolter", "type": "recolter_champ", "args": [id]})
		else:
			lignes.append("%s : %d jour%s de pousse sur %d. Chaque jour, il faut de l'eau (seau, ou la pluie)." % [def.nom, int(s.jours), "" if int(s.jours) < 2 else "s", int(def.pousse_jours)])
			if s.arrose:
				lignes.append("Il a été arrosé aujourd'hui.")
			else:
				choix.append({"texte": "Arroser (seau rempli à la rivière)", "type": "arroser", "args": [id]})
	sim._dialogue(j, "Champ", lignes, choix)


func semer(j: Dictionary, s: Dictionary, culture: String) -> String:
	if not D.cultures.has(culture):
		return "Culture inconnue."
	if s.get("proprio", "") != j.cle:
		return "Ce champ n'est pas à toi."
	if s.culture != "":
		return "Ce champ est déjà semé."
	if not saison_permet(culture):
		return "Ce n'est pas la saison."
	var def: Dictionary = D.cultures[culture]
	if int(j.inventaire.get(def.graine, 0)) < GRAINES_PAR_SEMIS:
		return "Il te faut %d %s." % [GRAINES_PAR_SEMIS, Donnees.nom_objet(def.graine).to_lower()]
	sim.retirer_de(j.inventaire, def.graine, GRAINES_PAR_SEMIS)
	s.culture = culture
	s.jours = 0
	s.arrose = false
	sim._gagner(j, def.talent)
	sim.pratiquer(j, "cultiver")
	sim._debut_action(j, s.x, s.z, "seme")
	sim.maj_structure(s)
	if not j.get("pnj", false):
		sim._message(j, "Tu sèmes du %s. Arrose-le chaque jour : il sera mûr en %d jours." % [def.nom.to_lower(), int(def.pousse_jours)], "info")
	return ""


func arroser(j: Dictionary, s: Dictionary) -> String:
	if s.get("culture", "") == "":
		return "Il n'y a rien à arroser."
	if est_mur(s):
		return "C'est mûr : il n'y a plus qu'à récolter."
	if s.arrose:
		return "Déjà arrosé aujourd'hui."
	if not j.get("pnj", false):
		var seau := sim.outil_disponible(j, "seau")
		if seau.is_empty():
			return "Il te faut un seau (atelier, ou Berthe)."
		if int(seau.get("eau", 0)) <= 0:
			return "Ton seau est vide : remplis-le à la rivière (E pour boire)."
		seau.eau = int(seau.eau) - 1
	s.arrose = true
	sim.pratiquer(j, "cultiver")
	sim._debut_action(j, s.x, s.z, "arrose")
	sim.maj_structure(s)
	if not j.get("pnj", false):
		sim._message(j, "Tu arroses le champ.", "info")
	return ""


func recolter(j: Dictionary, s: Dictionary, dans: Dictionary = {}) -> String:
	if s.get("proprio", "") != j.get("cle", "") and not j.get("pnj", false):
		return "Ce champ n'est pas à toi."
	if not est_mur(s):
		return "Ce n'est pas encore mûr."
	var def: Dictionary = D.cultures[s.culture]
	var niveau := float(j.niveaux.get(def.talent, 0.0))
	var cible: Dictionary = dans if not dans.is_empty() else j.inventaire
	var butin := {}
	for o in def.recolte:
		var n := float(def.recolte[o]) * (1.0 + niveau / 100.0)
		var entier := floori(n)
		if randf() < n - entier:
			entier += 1
		butin[o] = entier
		sim.donner_a(cible, o, entier)
	if Progression.gagner(j.niveaux, j.talents, def.talent, 3.0 * sim.facteur_progression(j)) and not j.get("pnj", false):
		sim._message(j, "Tu progresses en %s." % Donnees.nom_talent(def.talent).to_lower(), "info")
	preparer(s)
	sim._debut_action(j, s.x, s.z, "recolte")
	sim.maj_structure(s)
	if not j.get("pnj", false):
		sim._message(j, "Récolte : %s." % sim._liste_objets(butin), "info")
	return ""


## Appelé chaque matin : un champ arrosé (ou sous la pluie) gagne un jour de pousse.
func pousser_un_jour(pluie: bool) -> void:
	for s in sim.structures.values():
		if s.type != "champ" or s.get("culture", "") == "" or est_mur(s):
			if s.type == "champ":
				s.arrose = false
			continue
		if s.arrose or pluie:
			s.jours = int(s.jours) + 1
		s.arrose = false
		sim.maj_structure(s)


# ================================================================ péremption
## Chaque matin, une part des aliments frais pourrit : 1 / (jours de conservation) dans le sac,
## deux fois moins en réserve ou en coffre. Renvoie le nombre d'objets perdus (tests).
func vieillir_aliments(d: Dictionary, en_reserve: bool) -> int:
	var P: Dictionary = D.peremption
	var perdus := 0
	for o in Inventaire.objets(d):
		if not P.has(o):
			continue
		var jours := float(P[o]) * (float(P.multiplicateur_reserve) if en_reserve else 1.0)
		var n := int(d[o])
		var attendu := float(n) / jours
		var k := floori(attendu)
		if randf() < attendu - k:
			k += 1
		k = mini(k, n)
		if k > 0:
			sim.retirer_de(d, o, k)
			perdus += k
	return perdus


func peremption_du_jour() -> void:
	for j in sim.joueurs.values():
		if j.get("pnj", false):
			continue
		var perdus := vieillir_aliments(j.inventaire, false)
		if perdus > 0:
			sim._message(j, "Une partie de tes vivres frais a pourri (%d). En réserve, ils se gardent mieux." % perdus, "info")
	for s in sim.structures.values():
		if s.has("contenu") and vieillir_aliments(s.contenu, true) > 0:
			sim.signaler_reserve(s)


func nouveau_jour(pluie: bool) -> void:
	pousser_un_jour(pluie)
	peremption_du_jour()
