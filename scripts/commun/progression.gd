class_name Progression
extends RefCounted
## Talents et métiers (GDD §4.3-4.5) : règles partagées par le serveur (qui décide) et le client (qui affiche).
## - On débloque un talent avec des points (primaire 3, secondaire 2, tertiaire 1, Éducation 2).
## - On progresse de 0 à 100 en pratiquant ; sans le talent débloqué, on plafonne à « Apprenti » (9).
## - Les synergies ne coûtent rien mais s'apprennent auprès d'un maître (prévu au palier 2).


static func titre(niveau: float) -> String:
	var t: Array = Donnees.regles.talents.titres
	return t[clampi(int(niveau / 10.0), 0, t.size() - 1)]


## Raison du refus, ou "" si le personnage peut débloquer ce talent.
static func refus_deblocage(talents_acquis: Array, points: int, id: String, attributs := {}) -> String:
	var t: Dictionary = Donnees.talents.get(id, {})
	if t.is_empty():
		return "Talent inconnu."
	if id in talents_acquis:
		return "Déjà acquis."
	if t.type == "synergie":
		for s in t.synergie_de:
			if not s in talents_acquis:
				return "Synergie : il faut d'abord %s." % " et ".join(t.synergie_de.map(func(x): return Donnees.nom_talent(x)))
		return "Synergie : à apprendre auprès d'un maître du village (niveau 20 dans les deux talents)."
	for p in t.prerequis:
		if not p in talents_acquis:
			return "Il faut d'abord : %s." % Donnees.nom_talent(p)
	var manque := Attributs.refus_prerequis(attributs, id)
	if manque != "":
		return manque
	if points < int(t.cout):
		return "Il faut %d points (tu en as %d)." % [int(t.cout), points]
	return ""


## Gain de niveau après une action réussie (de plus en plus lent en montant).
static func gagner(niveaux: Dictionary, talents_acquis: Array, id: String, facteur := 1.0) -> bool:
	if id == "" or not Donnees.talents.has(id):
		return false
	var n: float = float(niveaux.get(id, 0.0))
	var plafond: float = 100.0 if id in talents_acquis else float(Donnees.regles.talents.plafond_sans_talent) + 0.99
	var gain: float = float(Donnees.regles.talents.gain_par_action) * facteur * (1.0 - n / 110.0) / (1.0 + n * 0.04)
	var avant := int(n / 10.0)
	n = maxf(n, minf(plafond, n + gain))     # le plafond ne fait jamais régresser
	niveaux[id] = snappedf(n, 0.001)
	return int(n / 10.0) > avant


## Multiplicateur d'efficacité (récolte) selon le niveau.
static func efficacite(niveau: float) -> float:
	return 1.0 + niveau / 40.0
