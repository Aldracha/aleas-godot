class_name Gestes
extends RefCounted
## États animés d'un personnage et gestes de travail (lot 2, retours du 28/12), communs au serveur et au client.
## Le serveur envoie un seul nombre par personnage : état (0 à 63) + 64 x étage + 1024 x haut du corps.
##  - état : repos, marche, course, assis, émotes… et les gestes de travail à partir de BASE ;
##  - « haut » : posture du haut du corps que l'on garde en marchant (bras croisés, mains jointes).
## Les poses sont dans scripts/client/poses.gd.

const ETATS := {"repos": 0, "marche": 1, "course": 2, "action": 3, "assis": 4,
	"salue": 5, "incline": 6, "agenouille": 7, "allonge": 8, "bras_croises": 9, "montre": 10, "danse": 11,
	"a_genoux": 12, "fuite": 13, "nage": 14, "saut": 15, "monte": 16, "peche": 17, "rame": 18}
const HAUTS := {"": 0, "bras_croises": 1, "mains_jointes": 2}

const BASE := 24
## Gestes de travail, dans l'ordre de leur code (ne pas réordonner : le client et le serveur se parlent par numéro).
const LISTE := ["frappe", "cueille", "hache", "pioche", "taille_pierre", "scie", "rabot", "marteau", "arrose", "recolte", "seme",
	"tissage", "cuisine", "boire", "mains", "creuse", "arc", "manger", "ramasse", "caresse", "trait", "crochete", "coud"]
## Durée affichée du geste (s) ; l'action, elle, est immédiate. Marcher l'interrompt.
const DUREES := {"frappe": 0.6, "cueille": 1.2, "hache": 0.9, "pioche": 0.9, "taille_pierre": 3.0, "scie": 3.0, "rabot": 3.0,
	"marteau": 2.0, "arrose": 2.2, "recolte": 1.8, "seme": 1.8, "tissage": 3.0, "cuisine": 2.6, "boire": 1.6, "mains": 2.2,
	"creuse": 1.6, "arc": 0.7, "manger": 1.4, "ramasse": 0.8, "caresse": 1.6, "trait": 2.4, "crochete": 3.0, "coud": 4.0}


static func code(j: Dictionary) -> int:
	var e: int = ETATS.get(j.etat, 0)
	if j.etat == "action":
		e = BASE + maxi(0, LISTE.find(str(j.get("geste", "frappe"))))
	return e + 64 * posmod(int(j.get("etage", 0)), 16) + 1024 * int(HAUTS.get(str(j.get("haut", "")), 0))


static func est_geste(etat: int) -> bool:
	return etat >= BASE and etat < BASE + LISTE.size()


static func nom(etat: int) -> String:
	return LISTE[etat - BASE] if est_geste(etat) else ""


static func duree(geste: String) -> float:
	return float(DUREES.get(geste, 0.6))


## Le geste d'une recette : celui qu'elle précise (« geste »), sinon d'après ce qu'elle produit et son poste.
static func de_recette(rec: Dictionary) -> String:
	if rec.has("geste"):
		return str(rec.geste)
	var produit: String = str(rec.get("produit", {}).keys()[0]) if not rec.get("produit", {}).is_empty() else ""
	if produit.contains("Planche"):
		return "scie"
	if produit.contains("Poutre"):
		return "rabot"
	var talent: String = str(rec.get("xp", rec.get("talent", "")))
	if talent in ["taille_de_pierre", "maconnerie"]:
		return "taille_pierre"
	if rec.get("station", "") == "feu_de_camp" or talent == "cuisine":
		return "cuisine"
	match str(rec.get("poste", "")):
		"metier_tisser":
			return "tissage"
		"billot":
			return "scie"
		"etabli", "forge":
			return "marteau"
		"bas_fourneau", "charbonniere":
			return "cuisine"
	return "mains"


## Le geste d'un module de construction (chantier).
static func de_module(module: String) -> String:
	if module.begins_with("sol_terre"):
		return "creuse"
	if module.contains("pierre") or module.contains("dalles") or module.contains("paves") or module.contains("brique"):
		return "taille_pierre" if module.contains("taille") else "marteau"
	return "marteau"


## Le geste d'une ressource que l'on récolte, d'après son outil.
static func de_ressource(outil: String) -> String:
	return {"hache": "hache", "pioche": "pioche"}.get(outil, "cueille")


## L'étage rangé dans un code d'état (quatre bits : 0 à 11, et −1 à −4 pour le sous-sol).
static func etage_du_code(code: int) -> int:
	var e := (code / 64) % 16
	return e - 16 if e >= 10 else e
