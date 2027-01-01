class_name Inventaire
extends RefCounted
## Règles communes des inventaires (sac d'un personnage, réserve, coffre).
## Un inventaire est un dictionnaire {objet: quantité}. Les objets UNIQUES (outils, vêtements, armures, meubles)
## y sont aussi comptés, et chacun de leurs exemplaires est décrit dans la liste « _ex » du même dictionnaire :
##   {"u": numéro unique, "o": objet, "q": qualité, "d": durabilité restante, "m": durabilité max, "f": fabricant}
## La quantité d[objet] est toujours égale au nombre d'exemplaires de cet objet : le reste du code peut compter
## sans se soucier des exemplaires.

const CLE := "_ex"
const TYPES_UNIQUES := ["Outil", "Vêtement", "Armure", "Meuble", "Plan", "Arme", "Lettre", "Serrure"]


static func est_unique(objet: String) -> bool:
	var d: Dictionary = Donnees.objets.get(objet, {})
	return int(d.get("stack", 50)) == 1 and str(d.get("type", "")) in TYPES_UNIQUES


## Les objets d'un inventaire (sans la liste d'exemplaires).
static func objets(d: Dictionary) -> Array:
	return d.keys().filter(func(k): return k != CLE)


static func exemplaires(d: Dictionary, objet := "") -> Array:
	var ex: Array = d.get(CLE, [])
	return ex if objet == "" else ex.filter(func(e): return e.o == objet)


static func trouver(d: Dictionary, uid: int) -> Dictionary:
	for e in d.get(CLE, []):
		if int(e.u) == uid:
			return e
	return {}


static func rang_qualite(q: String) -> int:
	return Donnees.qualite.niveaux.find(q)


static func effet(q: String, cle: String) -> float:
	return float(Donnees.qualite.effets.get(q, Donnees.qualite.effets.correcte).get(cle, 1.0))


## Durabilité maximale d'un exemplaire neuf de cette qualité (0 = inusable).
static func durabilite_max(objet: String, q: String) -> float:
	var base := float(Donnees.objets.get(objet, {}).get("durabilite", 0))
	return roundf(base * effet(q, "durabilite"))


## Ce qu'un vêtement tient chaud : un vêtement sur mesure a le sien, selon ses étoffes.
static func chaleur(e: Dictionary) -> float:
	return float(e.ch) if e.has("ch") else float(Donnees.objets.get(e.get("o", ""), {}).get("chaleur", 0))


static func nouvel(uid: int, objet: String, q := "correcte", fabricant := "") -> Dictionary:
	var m := durabilite_max(objet, q)
	var e := {"u": uid, "o": objet, "q": q, "d": m, "m": m}
	if fabricant != "":
		e.f = fabricant
	return e


## Texte court d'un exemplaire : « Hache de pierre (bonne, 41/84) »
static func decrire(e: Dictionary) -> String:
	if e.has("lettre"):
		var L: Dictionary = e.lettre
		return "Lettre de %s pour %s%s" % [str(L.get("de", "?")), str(L.get("a", "?")), " (cachetée)" if L.get("scellee", false) else ""]
	if e.has("oeuvre"):
		return "%s, de %s (%d × %d)" % ["« %s »" % e.titre if str(e.get("titre", "")) != "" else Donnees.nom_objet(e.o) + ", inachevé", str(e.get("auteur", "?")), int(e.format[0]), int(e.format[1])]
	if e.has("num"):
		return "%s n° %d%s" % [Donnees.nom_objet(e.o), int(e.num), " (%s)" % e.de if e.has("de") else ""]
	if e.has("plan"):
		return "Plan : %s (%d x %d m, de %s)" % [str(e.plan.get("nom", "")), int(e.plan.get("w", 0)) * 2, int(e.plan.get("d", 0)) * 2, str(e.plan.get("auteur", "?"))]
	var t := "%s (%s" % [str(e.titre) if e.has("patron") else Donnees.nom_objet(e.o), Donnees.nom_qualite(e.q).to_lower()]
	if float(e.get("m", 0)) > 0:
		t += ", %d/%d" % [int(e.d), int(e.m)]
	if e.has("pr"):
		t += ", prestance %d" % int(e.pr)
	if e.has("eau"):
		t += ", eau %d" % int(e.eau)
	if e.get("abime", false):
		t += ", abîmé"
	return t + ")"


## Valeur marchande relative d'un exemplaire (qualité × état).
static func facteur_prix(e: Dictionary) -> float:
	var etat := 1.0 if float(e.get("m", 0)) <= 0 else clampf(float(e.d) / float(e.m), 0.2, 1.0)
	return effet(e.q, "prix") * etat
