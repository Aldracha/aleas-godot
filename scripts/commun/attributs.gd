class_name Attributs
extends RefCounted
## Les 7 attributs du GDD v0.3 (§2.3.1) : Force, Agilité, Dextérité, Constitution, Charisme, Perception, Intellect.
## Chaque attribut d'un personnage : {"n": niveau 1-10, "p": progrès 0..1 vers le niveau suivant, "b": points de base
## (choisis à la création), "u": dernier usage (temps de jeu actif, s), "h": heure de jeu actif en cours, "g": gagné cette heure}.
## Commun au serveur (qui fait foi) et au client (affichage, et vitesse de marche pour la prédiction).
## Données : donnees/attributs.json

const ORDRE := ["force", "agilite", "dexterite", "constitution", "charisme", "perception", "intellect"]


static func D() -> Dictionary:
	return Donnees.attributs


## Répartition proposée à la création, validée : chaque attribut entre le minimum et le maximum, total au plus le capital.
## Renvoie la répartition retenue (celle par défaut si le choix n'est pas valable) et le motif du refus éventuel.
static func valider_creation(choix: Variant) -> Array:
	var C: Dictionary = D().creation
	var defaut: Dictionary = C.defaut
	if typeof(choix) != TYPE_DICTIONARY or choix.is_empty():
		return [defaut.duplicate(), ""]
	var res := {}
	var total := 0
	for id in ORDRE:
		var v: Variant = choix.get(id, null)
		if not typeof(v) in [TYPE_INT, TYPE_FLOAT]:
			return [defaut.duplicate(), "Attribut manquant : %s." % id]
		var n := int(v)
		if n < int(C.minimum) or n > int(C.maximum):
			return [defaut.duplicate(), "Chaque attribut va de %d à %d." % [int(C.minimum), int(C.maximum)]]
		res[id] = n
		total += n
	if total > int(C.capital_total):
		return [defaut.duplicate(), "Il n'y a que %d points à répartir." % int(C.capital_total)]
	return [res, ""]


static func initialiser(j: Dictionary, repartition: Dictionary, temps_actif := 0.0) -> void:
	j.attributs = {}
	for id in ORDRE:
		var n := int(repartition.get(id, D().creation.defaut[id]))
		j.attributs[id] = {"n": n, "p": 0.0, "b": n, "u": temps_actif, "h": -1, "g": 0.0}


static func niveau(j: Dictionary, id: String) -> int:
	var a: Dictionary = j.get("attributs", {}).get(id, {})
	return int(a.get("n", D().neutre))


## Valeur effective (GDD : permanente + effets temporaires) : bénédictions « attribut » actives, bornée de 1 à 10.
static func effectif(j: Dictionary, id: String) -> int:
	var n := niveau(j, id)
	var defs: Dictionary = Donnees.foi.get("benedictions", {})
	for b in j.get("benedictions", {}):
		n += int(defs.get(b, {}).get("attribut", {}).get(id, 0))
	return clampi(n, int(D().creation.minimum), int(D().creation.maximum))


## Vue envoyée au client : niveau, progrès (au %), base, effectif.
static func vue(j: Dictionary) -> Dictionary:
	var v := {}
	for id in j.get("attributs", {}):
		var a: Dictionary = j.attributs[id]
		v[id] = {"n": int(a.n), "p": snappedf(float(a.p), 0.01), "b": int(a.b), "e": effectif(j, id)}
	return v


static func total(j: Dictionary) -> int:
	var t := 0
	for id in ORDRE:
		t += niveau(j, id)
	return t


## Multiplicateur d'un effet : 1 + coefficient × (niveau − 3). Ex. agilité 6 : vitesse × 1,045.
static func facteur(j: Dictionary, effet: String, id: String) -> float:
	return 1.0 + float(D().effets[effet]) * float(effectif(j, id) - int(D().neutre))


## Écart au neutre, pour les effets additifs (Dextérité : niveaux de compétence en plus pour la qualité).
static func ecart(j: Dictionary, id: String) -> int:
	return effectif(j, id) - int(D().neutre)


## Une action sollicite des attributs (donnees/attributs.json, rubrique actions). Renvoie les attributs qui ont
## gagné un niveau. Effort relatif : une action trop facile pour le niveau forme peu ; plafond par heure de jeu actif.
static func pratiquer(j: Dictionary, action: String, temps_actif: float, multiplicateur := 1.0) -> Array:
	var A: Dictionary = D().actions.get(action, {})
	var P: Dictionary = D().progression
	var monte := []
	if not j.has("attributs"):
		return monte
	var heure := int(temps_actif / 3600.0)
	for id in A:
		if id == "difficulte" or not j.attributs.has(id):
			continue
		var a: Dictionary = j.attributs[id]
		a.u = temps_actif
		if int(a.h) != heure:
			a.h = heure
			a.g = 0.0
		var n := int(a.n)
		if n >= int(D().creation.maximum):
			continue
		var gain := float(A[id]) * float(P.taux) * multiplicateur / pow(float(n), 1.5)
		if float(A.get("difficulte", 5)) * 2.0 < float(n):
			gain *= float(P.facile_x)
		gain = minf(gain, float(P.max_par_heure) - float(a.g))
		if gain <= 0.0:
			continue
		if total(j) >= int(D().plafond_total) and float(a.p) + gain >= 1.0:
			a.p = 0.999           # plafond collectif atteint : on ne passe pas le niveau
			continue
		a.g = float(a.g) + gain
		a.p = float(a.p) + gain
		if a.p >= 1.0:
			a.p = float(a.p) - 1.0
			a.n = n + 1
			monte.append(id)
	return monte


## Régression (appelée chaque minute de jeu actif) : sans usage depuis le délai, l'attribut s'érode,
## jamais sous ses points de base. Renvoie les attributs qui ont perdu un niveau.
static func regresser(j: Dictionary, temps_actif: float, minutes := 1.0) -> Array:
	var Rg: Dictionary = D().regression
	var perdus := []
	for id in j.get("attributs", {}):
		var a: Dictionary = j.attributs[id]
		var f := float(Rg.facteur.get(id, 1.0))
		if f <= 0.0 or temps_actif - float(a.u) < float(Rg.delai_h) * 3600.0:
			continue
		if int(a.n) <= int(a.b) and float(a.p) <= 0.0:
			continue
		a.p = float(a.p) - float(Rg.par_heure) * f * minutes / 60.0
		if a.p < 0.0:
			if int(a.n) > int(a.b):
				a.n = int(a.n) - 1
				a.p = float(a.p) + 1.0
				perdus.append(id)
			else:
				a.p = 0.0
	return perdus


## Seuils d'attributs exigés pour apprendre un talent ("" si rien ne manque).
static func refus_prerequis(attributs: Dictionary, talent: String) -> String:
	var req: Dictionary = D().prerequis_talents.get(talent, {})
	for id in req:
		var n := int(attributs.get(id, {}).get("n", D().neutre))
		if n < int(req[id]):
			return "Il faut %s %d (tu as %d)." % [D().liste[id].nom, int(req[id]), n]
	return ""
