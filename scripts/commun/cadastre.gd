class_name Cadastre
extends RefCounted
## Parcelles et propriété (lot 8) — règles communes au serveur (qui fait foi) et au client (aperçu, affichage).
## Données : donnees/p10_parcelles.json (outils/generer_parcelles.py). Doc : docs/parcelles.md
##
## Une parcelle : {id, zone, rects: [[x0, z0, x1, z1], …], prix, statut, proprio (clé), nom (du propriétaire),
##   droits: {clé: {nom, batir, recolter, coffres, habiter}}, note_pub?, acquis?, bat? (rang du bâtiment de ville)}
## Statuts : « a_vendre » (à acheter ou à louer), « vendue », « louee », « reservee » (projet de la ville, habitants PNJ),
##   « publique ».
## Identifiants : V01… (ville, un lot par bâtiment de la capitale), F01… (faubourgs), C01… (campagne), A… (droits
##   acquis), P… (tracées à la chaîne d'arpenteur).

const DROITS := {"batir": "bâtir", "recolter": "récolter", "coffres": "ouvrir les coffres", "habiter": "habiter"}
const STATUTS := {"a_vendre": "à vendre ou à louer", "vendue": "vendue", "louee": "louée", "reservee": "réservée", "publique": "publique"}
const VILLE := "@ville"          # propriétaire des bâtiments saisis
const _CASE := 16.0

var parcelles := {}               # id -> parcelle
var obligatoire := true          # faut-il une parcelle pour bâtir ? (réglage du serveur)
var _grille := {}                 # Vector2i -> [ids]
var _sale := true


static func D() -> Dictionary:
	return Donnees.parcelles


static func reg(cle: String) -> Variant:
	return D().reglages[cle]


# ================================================================ parcelles de départ
## Lots prédécoupés : un par bâtiment de la capitale, puis les faubourgs et la campagne.
func creer_lots() -> void:
	parcelles.clear()
	var V: Dictionary = D().ville
	var marge: float = float(reg("ville").marge)
	var B: Array = Donnees.capitale.get("batiments", [])
	var pnj := batiments_pnj()
	for k in B.size():
		var b: Dictionary = B[k]
		var P: Dictionary = Donnees.construction.plans[b.plan]
		var e := Batiments.emprise({"w": P.w, "d": P.d, "r": b.r})
		var id := "V%02d" % (k + 1)
		var r := [snappedf(float(b.x) - e.x * 0.5 - marge, 0.5), snappedf(float(b.z) - e.y * 0.5 - marge, 0.5),
			snappedf(float(b.x) + e.x * 0.5 + marge, 0.5), snappedf(float(b.z) + e.y * 0.5 + marge, 0.5)]
		var publique: bool = b.plan in V.publics_plans or k == int(V.maison_prevot)
		var p := {"id": id, "zone": "ville", "rects": [r], "statut": "publique" if publique else ("reservee" if k in pnj else "a_vendre"),
			"proprio": "", "nom": "", "droits": {}, "bat": k}
		p.prix = prix_terrain(p) + valeur_plan(P)
		if k in pnj:
			p.note_pub = "logement d'habitants de la ville"
		if k == int(V.maison_prevot):
			p.note_pub = "maison du prévôt"
		parcelles[id] = p
	for l in D().lots:
		parcelles[l.id] = {"id": l.id, "zone": l.zone, "rects": l.rects.duplicate(true), "prix": int(l.prix), "statut": "a_vendre",
			"proprio": "", "nom": "", "droits": {}}
	_sale = true


## Bâtiments de la ville gardés pour les habitants PNJ (part_pnj, arrondie au-dessus) : les moins chers d'abord,
## bien répartis (on prend des maisons, pas des granges ni des échoppes).
static func batiments_pnj() -> Array:
	var B: Array = Donnees.capitale.get("batiments", [])
	var n := ceili(B.size() * float(reg("part_pnj")))
	var maisons := []
	for k in B.size():
		if str(B[k].plan).begins_with("ville_maison") and k != int(D().ville.maison_prevot):
			maisons.append(k)
	var res := []
	for i in mini(n, maisons.size()):
		res.append(maisons[int((i + 0.5) * maisons.size() / n)])
	return res


## Valeur d'un bâtiment : le prix de ses matériaux, fois « facteur_batiment ».
static func valeur_plan(P: Dictionary) -> int:
	var t := 0.0
	var mats: Dictionary = P.get("materiaux", {})
	if mats.is_empty() and P.has("modules"):
		mats = Batiments.bilan(P).materiaux
	for o in mats:
		t += float(mats[o]) * float(Donnees.commerce.articles.get(o, {}).get("prix", reg("prix_defaut").get(o, 2)))
	return roundi(t * float(reg("facteur_batiment")))


static func surface(p: Dictionary) -> float:
	var t := 0.0
	for r in p.rects:
		t += (float(r[2]) - float(r[0])) * (float(r[3]) - float(r[1]))
	return t


static func centre(p: Dictionary) -> Vector2:
	var c := Vector2.ZERO
	var t := 0.0
	for r in p.rects:
		var s := (float(r[2]) - float(r[0])) * (float(r[3]) - float(r[1]))
		c += Vector2(float(r[0]) + float(r[2]), float(r[1]) + float(r[3])) * 0.5 * s
		t += s
	return c / maxf(t, 0.001)


## Prix du terrain seul (sans bâtiment, sans bonus de rivière ni malus de pente).
static func prix_terrain(p: Dictionary) -> int:
	return roundi(surface(p) * float(reg(p.zone).prix_m2))


static func loyer(p: Dictionary) -> int:
	return maxi(1, roundi(float(p.prix) * float(reg("loyer"))))


## Impôt par saison : une part du prix, plus une taxe au m² de plancher selon l'usage de chaque étage.
static func impot(p: Dictionary, batiments_dessus: Array) -> int:
	var t := float(p.prix) * float(reg("impot"))
	for s in batiments_dessus:
		if s.get("type", "") != "batiment":
			continue
		for n in int(s.get("etages", 1)):
			t += surface_etage(s, n) * float(D().usages.get(usage(s, n), {}).get("taxe_m2", 0.0))
	return maxi(1, roundi(t))


## Surface de plancher d'un étage (m²) : les cases de sol ; au rez-de-chaussée sans sol posé, toute l'emprise.
static func surface_etage(s: Dictionary, n: int) -> float:
	var cases := {}
	for m in s.get("modules", []):
		if int(m.n) == n and Batiments.def(m.t).get("famille", "") in ["sol", "acces"]:
			cases[Vector2i(int(m.i), int(m.j))] = true
	var c: float = float(Donnees.construction.reglages.case)
	if cases.is_empty():
		return float(s.w) * float(s.d) * c * c if n == 0 else 0.0
	return cases.size() * c * c


static func usage(s: Dictionary, n: int) -> String:
	return str(s.get("usages", {}).get(str(n), "habitation"))


## Un étage peut-il avoir cet usage ? "" si oui.
static func refus_usage(s: Dictionary, n: int, u: String) -> String:
	var def: Dictionary = D().usages.get(u, {})
	if def.is_empty():
		return "Usage inconnu."
	if n < 0 or n >= int(s.get("etages", 1)):
		return "Cet étage n'existe pas."
	var m2 := surface_etage(s, n)
	if m2 < float(def.min_m2):
		return "Trop petit pour cet usage : %d m² ici, il en faut au moins %d." % [int(m2), int(def.min_m2)]
	return ""


# ================================================================ recherche
func remplacer(p: Dictionary) -> void:
	parcelles[str(p.id)] = p
	_sale = true


func retirer(id: String) -> void:
	parcelles.erase(id)
	_sale = true


func _refaire() -> void:
	_sale = false
	_grille.clear()
	for id in parcelles:
		for r in parcelles[id].rects:
			for i in range(floori(float(r[0]) / _CASE), floori(float(r[2]) / _CASE) + 1):
				for k in range(floori(float(r[1]) / _CASE), floori(float(r[3]) / _CASE) + 1):
					var c := Vector2i(i, k)
					if not _grille.has(c):
						_grille[c] = []
					if not id in _grille[c]:
						_grille[c].append(id)


## La parcelle qui contient ce point ({} si aucune).
func en(p: Vector2) -> Dictionary:
	if _sale:
		_refaire()
	for id in _grille.get(Vector2i(floori(p.x / _CASE), floori(p.y / _CASE)), []):
		for r in parcelles[id].rects:
			if p.x >= float(r[0]) and p.x < float(r[2]) and p.y >= float(r[1]) and p.y < float(r[3]):
				return parcelles[id]
	return {}


func proches(p: Vector2, rayon: float) -> Array:
	return parcelles.values().filter(func(q): return distance(q, p) <= rayon)


static func distance(p: Dictionary, q: Vector2) -> float:
	var d := INF
	for r in p.rects:
		var pr := Vector2(clampf(q.x, float(r[0]), float(r[2])), clampf(q.y, float(r[1]), float(r[3])))
		d = minf(d, pr.distance_to(q))
	return d


## Zone d'un point : « ville », « abords » (fossé des remparts), « faubourg » ou « campagne ».
static func zone_de(p: Vector2) -> String:
	if Donnees.capitale.is_empty():
		return "campagne"
	if Capitale.dedans(p):
		return "ville"
	var d := p.distance_to(Capitale.centre()) - float(Donnees.capitale.rayon)
	if d < float(reg("abords_remparts")):
		return "abords"
	return "faubourg" if d < float(reg("faubourg_jusqu_a")) else "campagne"


## Coins de la parcelle où l'on plante les bornes, et place du panneau (au milieu du côté tourné vers la ville).
static func coins(p: Dictionary) -> Array:
	var res := []
	for r in p.rects:
		for q in [Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])]:
			if not res.any(func(a): return a.distance_to(q) < 0.1):
				res.append(q)
	return res


static func panneau(p: Dictionary) -> Vector2:
	var but: Vector2 = Capitale.centre() if not Donnees.capitale.is_empty() else Vector2.ZERO
	var r: Array = p.rects[0]
	var c := Vector2(float(r[0]) + float(r[2]), float(r[1]) + float(r[3])) * 0.5
	var v := but - c
	var e := Vector2(float(r[2]) - float(r[0]), float(r[3]) - float(r[1])) * 0.5
	if absf(v.x) / e.x > absf(v.y) / e.y:
		return c + Vector2(signf(v.x) * (e.x - 0.4), 0)
	return c + Vector2(0, signf(v.y) * (e.y - 0.4))


# ================================================================ droits
static func droit(p: Dictionary, cle: String, quoi: String) -> bool:
	if p.is_empty() or cle == "":
		return false
	if p.proprio == cle:
		return true
	return bool(p.get("droits", {}).get(cle, {}).get(quoi, false))


## Droit d'agir ici : vrai hors de toute parcelle privée.
func droit_ici(cle: String, ici: Vector2, quoi: String) -> bool:
	var p := en(ici)
	return p.is_empty() or p.proprio == "" or droit(p, cle, quoi)


## Peut-on bâtir sur tout ce rectangle [x0, z0, x1, z1] ? "" si oui, sinon la raison.
func refus_batir(cle: String, r: Array) -> String:
	if not obligatoire:
		return ""
	var x0 := float(r[0])
	var z0 := float(r[1])
	var nx := maxi(1, ceili((float(r[2]) - x0) / 1.0))
	var nz := maxi(1, ceili((float(r[3]) - z0) / 1.0))
	var ok := 0
	var autre := {}
	for i in nx + 1:
		for k in nz + 1:
			var q := Vector2(lerpf(x0 + 0.01, float(r[2]) - 0.01, float(i) / nx), lerpf(z0 + 0.01, float(r[3]) - 0.01, float(k) / nz))
			var p := en(q)
			if droit(p, cle, "batir"):
				ok += 1
			elif not p.is_empty():
				autre = p
	if ok == (nx + 1) * (nz + 1):
		return ""
	if ok > 0:
		return "Cela dépasse de ta parcelle (touche P : voir les limites)."
	if autre.is_empty():
		return "On ne bâtit que sur sa parcelle : achète ou loue un terrain au prévôt (touche P : voir les parcelles)."
	return str(raison_autre(autre))


static func raison_autre(p: Dictionary) -> String:
	match str(p.statut):
		"a_vendre":
			return "Parcelle %s : à vendre (%s) ou à louer. Va voir son panneau ou le prévôt." % [p.id, Donnees.monnaie(int(p.prix))]
		"reservee", "publique":
			return "La parcelle %s appartient à la ville." % p.id
	return "La parcelle %s est à %s." % [p.id, p.nom]


## Emprise d'un bâtiment ou d'une construction, en rectangle [x0, z0, x1, z1].
static func emprise(s: Dictionary) -> Array:
	var e: Vector2
	if Batiments.est_batiment(s) or s.has("w"):
		e = Batiments.emprise(s) * 0.5
	else:
		var r := float(Donnees.recettes.get(s.get("type", ""), {}).get("emprise", 1.0))
		e = Vector2(r, r)
	return [float(s.x) - e.x, float(s.z) - e.y, float(s.x) + e.x, float(s.z) + e.y]


# ================================================================ entrer (portes fermées à clé)
## Qui peut entrer à l'étage n de ce bâtiment ? Les occupants d'un étage passent par le rez-de-chaussée.
static func peut_entrer(s: Dictionary, n: int, cle: String) -> bool:
	if not s.get("ferme", {}).get(str(n), false):
		return true
	if cle == "*" or cle == s.get("proprio", ""):
		return true
	var occ: Dictionary = s.get("occupants", {})
	if occ.get(str(n), {}).get("cle", "") == cle:
		return true
	if n == 0 and occ.values().any(func(o): return o.get("cle", "") == cle):
		return true
	return cle in s.get("entrants", [])


## Celui qui est chez lui à cet étage : l'occupant s'il y en a un, sinon le propriétaire du bâtiment.
static func maitre_etage(s: Dictionary, n: int) -> String:
	var o: Dictionary = s.get("occupants", {}).get(str(n), {})
	return str(o.cle) if str(o.get("cle", "")) != "" else str(s.get("proprio", ""))


# ================================================================ arpentage
static func rects_se_touchent(a: Array, b: Array, marge := 0.0) -> bool:
	return float(a[0]) < float(b[2]) + marge and float(b[0]) < float(a[2]) + marge and float(a[1]) < float(b[3]) + marge and float(b[1]) < float(a[3]) + marge


## Peut-on tracer cette parcelle ? "" si oui. `sauf` : ids ignorés (la parcelle modifiée).
func refus_trace(monde: Monde, rects: Array, sauf: Array = []) -> String:
	if rects.is_empty():
		return "Trace d'abord un rectangle."
	var pas: float = float(reg("pas"))
	var zone := ""
	for r in rects:
		if float(r[2]) - float(r[0]) < pas or float(r[3]) - float(r[1]) < pas:
			return "Le rectangle est trop petit."
		for v in r:
			if absf(float(v) / pas - roundf(float(v) / pas)) > 0.001:
				return "Les limites suivent la grille de 2 m."
		for q in [Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])]:
			var z := zone_de(q)
			if z == "ville":
				return "Les lots de la ville sont fixes."
			if z == "abords":
				return "Trop près des remparts : le fossé reste libre."
			if zone != "" and z != zone:
				zone = "faubourg"            # à cheval : règles des faubourgs
			elif zone == "":
				zone = z
			if q.x < 10 or q.y < 10 or q.x > monde.taille - 10 or q.y > monde.taille - 10:
				return "C'est le bord du monde."
		for res in D().reserves:
			var pr := Vector2(clampf(float(res.x), float(r[0]), float(r[2])), clampf(float(res.z), float(r[1]), float(r[3])))
			if pr.distance_to(Vector2(float(res.x), float(res.z))) < float(res.r):
				return "Lieu réservé (%s)." % res.nom
		var x := float(r[0])
		while x <= float(r[2]):
			var zz := float(r[1])
			while zz <= float(r[3]):
				if monde.profondeur_eau(x, zz) > -0.1:
					return "L'eau et ses rives restent à tous."
				zz += pas
			x += pas
		for id in parcelles:
			if id in sauf:
				continue
			for r2 in parcelles[id].rects:
				if rects_se_touchent(r, r2):
					return "Cela empiète sur la parcelle %s." % id
	for i in rects.size():
		var touche := rects.size() == 1
		for k in rects.size():
			if i != k:
				if rects_se_touchent(rects[i], rects[k]):
					return "Les rectangles d'une parcelle ne se chevauchent pas."
				touche = touche or rects_se_touchent(rects[i], rects[k], 0.01)
		if not touche:
			return "Les rectangles d'une parcelle doivent se toucher."
	var Z: Dictionary = reg(zone)
	var b := boite(rects)
	var larg := float(b[2]) - float(b[0])
	var prof := float(b[3]) - float(b[1])
	if minf(larg, prof) < float(Z.cote_min):
		return "%s : au moins %d m de côté." % [Z.nom, int(Z.cote_min)]
	if maxf(larg, prof) > float(Z.cote_max):
		return "%s : au plus %d m de côté." % [Z.nom, int(Z.cote_max)]
	return ""


static func boite(rects: Array) -> Array:
	var b := [INF, INF, -INF, -INF]
	for r in rects:
		b = [minf(b[0], float(r[0])), minf(b[1], float(r[1])), maxf(b[2], float(r[2])), maxf(b[3], float(r[3]))]
	return b


static func zone_des_rects(rects: Array) -> String:
	var b := boite(rects)
	return "campagne" if zone_de(Vector2(b[0] + b[2], b[1] + b[3]) * 0.5) == "campagne" else "faubourg"
