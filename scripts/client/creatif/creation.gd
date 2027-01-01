class_name Creation
extends RefCounted
## Un projet du mode créatif : une copie de la capitale (ou un terrain vide) que l'on transforme sans jamais toucher à la
## vraie ville ni à une partie. Aucun affichage ici : des éléments, leur histoire (annuler, rétablir) et leur fichier.
##
## Un élément est un dictionnaire {g: genre, …} rangé par numéro. On ne le modifie jamais sur place : chaque changement en
## pose un nouveau, ce qui rend l'histoire simple (on garde l'ancien et le nouveau).
##   objet    : c (clé du catalogue, « kit:Barrel »), x, y, z, a (tourné, degrés), rx, rz (penché), e (taille), p (réglages), dans (bâtiment)
##   batiment : plan (ou modules dessinés), w, d, etages, nom, x, z, a (degrés), dy (calé plus haut), habit (ville, campagne), graine, mit
##   mur      : style, points [[x, z]], ferme, haut, ep, alt (sommet de niveau, sinon il suit le sol), matiere, creneaux, chaperon,
##              tours {rang du point: {r, sup, cotes, toit}}, ouv [{s: côté, u: place de 0 à 1, t, larg, haut, …}], envers
##              (les murs de maison ont leurs propres champs : voir FormesMaison)
##   route    : genre, points, larg, courbe, ferme, plein (une place), bord, rang, nom (voir Routes)
##   pnj      : nom, metier, skin, x, y, z, a, posture, main, rayon, passant [phrases], dialogue {debut, revoir, repliques}, dans, role
##   coupe    : res (arbre ou rocher de la carte, enlevé)
##   relief   : i, j (carré de 32 m), h, h2, s (voir ReliefCreation)
##   eau      : genre, points, larg, prof, berge, dn, courbe, ferme, plein (voir Eaux)
##   entree   : l'entrée d'une mine : x, z, a (vers le dedans), y (sol au pied de la descente), larg, long, nom, roche (voir Mines)
##   galerie  : genre, points, ys (hauteur du sol en chaque point), larg, haut, ferme, plein (une salle), brut, etais, lanternes, rails
## Ce qui est posé dans une mine porte « mine ».

signal change(ids: Array)             # éléments posés, modifiés ou retirés

const DOSSIER := "user://creations"
const OBJETS := ["kit", "forme", "compo", "nature", "perso"]        # ce qui se pose comme un objet : genre des clés du catalogue
const BIBLIOTHEQUE := "user://creations/bibliotheque.json"
const VERSION := 2                    # 2 : les rues et les chemins sont des éléments
const HISTOIRE_MAX := 300

var nom := "Ma ville"
var fichier := ""
var heure := 13.0
var terrain := {}                     # vide : la vallée du jeu ; sinon une carte neuve {forme, graine} (CarteNeuve)
var jeu := {}                         # mise en jeu : {jouable, betes (aucune, paisibles, toutes), batir} ; voir Cartes
var camera := []
var elements := {}                    # numéro -> élément
var sale := false                     # des changements ne sont pas encore enregistrés
var histoire: Array = []              # [{lib, avant: {id: élément ou null}, apres: {…}}]
var futur: Array = []
var _prochain := 1
var _geste := {}                      # changement en cours : id -> élément d'avant (ou null)
var _lib := ""
var _ouvert := false


static func D() -> Dictionary:
	return Donnees.creation


# ================================================================ changer, annuler, rétablir
## Un geste : tout ce qui change entre commencer() et finir() s'annule d'un seul coup.
func commencer(lib: String) -> void:
	if _ouvert:
		finir()
	_ouvert = true
	_lib = lib
	_geste = {}


func finir() -> void:
	if not _ouvert:
		return
	_ouvert = false
	var avant := {}
	var apres := {}
	for id in _geste:
		var n: Variant = elements.get(id)
		if (_geste[id] == null and n == null) or (_geste[id] != null and n != null and is_same(_geste[id], n)):
			continue
		avant[id] = _geste[id]
		apres[id] = n
	_geste = {}
	if avant.is_empty():
		return
	histoire.append({"lib": _lib, "avant": avant, "apres": apres})
	if histoire.size() > HISTOIRE_MAX:
		histoire.pop_front()
	futur.clear()
	sale = true


## Abandonne le geste en cours : tout revient comme avant.
func abandonner() -> void:
	if not _ouvert:
		return
	_ouvert = false
	_remettre(_geste)
	_geste = {}


func _mettre(id: int, e: Variant) -> void:
	var seul := not _ouvert
	if seul:
		commencer("Changement")
	if not _geste.has(id):
		_geste[id] = elements.get(id)
	if e == null:
		elements.erase(id)
	else:
		elements[id] = e
	if seul:
		finir()


func ajouter(e: Dictionary) -> int:
	var id := _prochain
	_prochain += 1
	_mettre(id, e)
	change.emit([id])
	return id


## Change quelques champs ; une valeur nulle retire le champ.
func modifier(id: int, champs: Dictionary) -> void:
	if not elements.has(id):
		return
	var e: Dictionary = (elements[id] as Dictionary).duplicate()
	for k in champs:
		if champs[k] == null:
			e.erase(k)
		else:
			e[k] = champs[k]
	_mettre(id, e)
	change.emit([id])


func retirer(ids: Array) -> void:
	var tous := avec_contenu(ids)
	for id in tous:
		_mettre(id, null)
	change.emit(tous)


func _remettre(etat: Dictionary) -> void:
	for id in etat:
		if etat[id] == null:
			elements.erase(id)
		else:
			elements[id] = etat[id]
	sale = true
	change.emit(etat.keys())


## Rend le nom de ce qui vient d'être annulé, ou "".
func annuler() -> String:
	finir()
	if histoire.is_empty():
		return ""
	var h: Dictionary = histoire.pop_back()
	futur.append(h)
	_remettre(h.avant)
	return h.lib


func retablir() -> String:
	finir()
	if futur.is_empty():
		return ""
	var h: Dictionary = futur.pop_back()
	histoire.append(h)
	_remettre(h.apres)
	return h.lib


## Ces éléments, et ce qui est rangé dans les bâtiments parmi eux.
func avec_contenu(ids: Array) -> Array:
	var res := ids.filter(func(i): return elements.has(i))
	var bats := res.filter(func(i): return conteneur(elements[i]))
	while not bats.is_empty():                       # les étages à part suivent la maison, et leur contenu avec eux
		var hauts := []
		for id in elements:
			var e: Dictionary = elements[id]
			if (int(e.get("dans", 0)) in bats or int(e.get("sur", 0)) in bats) and not id in res:
				res.append(id)
				if e.has("sur"):
					hauts.append(id)
		bats = hauts
	return res


# ================================================================ étages à part (une maison tracée posée sur une autre)
## Les étages posés directement sur cette maison.
func etages_sur(id: int) -> Array:
	return elements.keys().filter(func(i): return int(elements[i].get("sur", 0)) == id)


## Leurs contours : ce que le toit ou la terrasse du dessous contourne.
func contours_sur(id: int) -> Array:
	return etages_sur(id).filter(func(i): return FormesMurs.ferme(elements[i])).map(func(i): return FormesMurs.points(elements[i]))


## Combien d'étages sous le premier de celle-ci (0 pour une maison posée par terre).
func rang_etage(id: int) -> int:
	var n := 0
	var ici: Dictionary = elements.get(id, {})
	for garde in 12:
		if not elements.has(int(ici.get("sur", 0))):
			break
		ici = elements[int(ici.sur)]
		n += FormesMaison.niveaux(ici)
	return n


## Toutes les maisons d'une même pile, celle-ci comprise.
func pile(id: int) -> Array:
	var bas := id
	for garde in 12:
		if not elements.has(int(elements[bas].get("sur", 0))):
			break
		bas = int(elements[bas].sur)
	var res := [bas]
	var k := 0
	while k < res.size():
		res.append_array(etages_sur(res[k]).filter(func(i): return not i in res))
		k += 1
	return res


## Après un changement de cette maison : son contenu et ses étages à part retrouvent leur hauteur. `avant` : son élément d'avant.
func recaler(id: int, avant: Dictionary, monde: Monde) -> void:
	if not elements.has(id) or elements[id].g != "mur" or not conteneur(elements[id]) or not avant.has("points"):
		return
	var e: Dictionary = elements[id]
	var d := sol_de(e, monde) - sol_de(avant, monde)
	if absf(d) > 0.001:
		for i in elements.keys():
			if int(elements[i].get("dans", 0)) == id and elements[i].has("y"):
				modifier(i, {"y": float(elements[i].y) + d})
	for i in etages_sur(id):
		var y := FormesMaison.dessus(e, monde)
		if absf(float(elements[i].y) - y) > 0.001:
			var a: Dictionary = elements[i]
			modifier(i, {"y": y})
			recaler(i, a, monde)


# ================================================================ bâtiments
## Le plan d'un bâtiment : celui qu'on a dessiné, ou un plan du jeu.
static func plan_de(e: Dictionary) -> Dictionary:
	if e.has("modules"):
		return e
	return Donnees.construction.plans.get(str(e.get("plan", "")), {})


## La structure que le jeu sait dessiner (Batiments, MondeVisuel), tous modules bâtis.
static func structure(id: int, e: Dictionary, monde: Monde) -> Dictionary:
	var P := plan_de(e)
	var a := deg_to_rad(float(e.get("a", 0.0)))
	var s := {"id": id, "type": "batiment", "plan": str(e.get("plan", "")), "nom": str(e.get("nom", "")), "x": float(e.x), "z": float(e.z), "r": 0, "a": a, "angle": a,
		"w": int(P.w), "d": int(P.d), "etages": int(P.get("etages", 1)), "modules": [], "graine": int(e.get("graine", 0)), "ville": str(e.get("habit", "ville")) == "ville", "proprio": "", "contenu": {}}
	s.base_y = base_y(e, monde)
	for m in P.modules:
		var c := Capitale.mitoyen(m, P, e.get("mit", []))
		c.f = Batiments.requis(c)
		c.m = true
		s.modules.append(c)
	return s


## L'habit d'un plan du jeu : celui de la ville, ou les murs simples des plans de campagne.
static func habit_de(plan: String) -> String:
	return "ville" if Donnees.construction.plans.get(plan, {}).get("ville", false) else "campagne"


## Le contour d'un bâtiment, au format de Batiments (sans ses modules).
static func emprise(e: Dictionary) -> Dictionary:
	var P := plan_de(e)
	return {"x": float(e.x), "z": float(e.z), "r": 0, "a": deg_to_rad(float(e.get("a", 0.0))), "w": int(P.w), "d": int(P.d)}


static func base_y(e: Dictionary, monde: Monde) -> float:
	return Batiments.base_y(monde, emprise(e)) + float(e.get("dy", 0.0))


## Un bâtiment, ou une maison tracée au mur : ce qu'on y pose lui appartient et le suit.
static func conteneur(e: Dictionary) -> bool:
	return e.g == "batiment" or (e.g == "mur" and FormesMaison.est(e) and FormesMurs.ferme(e))


## Le sol fini d'un bâtiment ou d'une maison tracée.
static func sol_de(e: Dictionary, monde: Monde) -> float:
	return base_y(e, monde) if e.g == "batiment" else FormesMaison.base(e, monde)


## Le centre et l'orientation (degrés) d'un bâtiment ou d'une maison tracée.
static func repere(e: Dictionary) -> Array:
	if e.g == "batiment":
		return [Vector2(float(e.x), float(e.z)), float(e.get("a", 0.0))]
	var p := FormesMurs.points(e)
	var c := Vector2.ZERO
	for q in p:
		c += q / p.size()
	return [c, rad_to_deg(atan2(-(p[1] - p[0]).y, (p[1] - p[0]).x))]


## Le bâtiment (numéro) où se trouve ce point, ou 0.
func batiment_en(p: Vector3, monde: Monde, sauf := []) -> int:
	var maison := 0
	var sol := -INF
	for id in elements:
		var e: Dictionary = elements[id]
		if e.g == "mur" and not id in sauf and FormesMaison.dedans(e, monde, p):
			var y := FormesMaison.base(e, monde)          # sur une pile d'étages : le plus haut où l'on a les pieds
			if y > sol:
				sol = y
				maison = id
			continue
		if e.g != "batiment" or id in sauf or Vector2(float(e.x), float(e.z)).distance_squared_to(Vector2(p.x, p.z)) > 260.0:
			continue
		if Batiments.distance(emprise(e), p.x, p.z) < 0.02 and p.y > base_y(e, monde) - 0.35:
			return id
	return maison


## Étages d'un plan dessiné (le plus haut module qui n'est ni toit ni pignon).
static func etages_de(modules: Array) -> int:
	var n := 0
	for m in modules:
		if not Batiments.def(m.t).get("famille", "") in ["toit", "pignon"]:
			n = maxi(n, int(m.n))
	return n + 1


# ================================================================ déplacer, copier
## Fait glisser et tourner un élément autour d'un pivot : d (x, y, z), da en degrés. Rend l'élément neuf.
static func transforme(e: Dictionary, d: Vector3, da := 0.0, pivot := Vector2.ZERO) -> Dictionary:
	var r := e.duplicate()
	var tourne := func(x: float, z: float) -> Vector2:
		return pivot + (Vector2(x, z) - pivot).rotated(-deg_to_rad(da)) + Vector2(d.x, d.z)
	if e.has("points"):
		r.points = (e.points as Array).map(func(q):
			var v: Vector2 = tourne.call(float(q[0]), float(q[1]))
			return [v.x, v.y])
		if e.has("alt"):
			r.alt = float(e.alt) + d.y
		if e.has("ys"):
			r.ys = (e.ys as Array).map(func(v): return float(v) + d.y)
		if e.has("y"):
			r.y = float(e.y) + d.y
		elif d.y != 0.0 and FormesMaison.est(e):
			r.dy = float(e.get("dy", 0.0)) + d.y
		if e.has("trous"):
			r.trous = (e.trous as Array).map(func(x): return {"n": x.n, "p": (x.p as Array).map(func(q):
				var v: Vector2 = tourne.call(float(q[0]), float(q[1]))
				return [v.x, v.y])})
		return r
	if not e.has("x"):
		return r
	var p: Vector2 = tourne.call(float(e.x), float(e.z))
	r.x = p.x
	r.z = p.y
	r.a = fposmod(float(e.get("a", 0.0)) + da, 360.0)
	if e.has("y"):
		r.y = float(e.y) + d.y
	elif e.g == "batiment" and d.y != 0.0:
		r.dy = float(e.get("dy", 0.0)) + d.y
	return r


## Déplace et tourne ensemble des éléments {id: élément}. Une maison change de hauteur avec le terrain : ce qu'elle contient
## la suit. Rend les éléments neufs.
static func deplacer(depart: Dictionary, d: Vector3, da: float, pivot: Vector2, monde: Monde) -> Dictionary:
	var res := {}
	var monte := {}
	for id in depart:
		if conteneur(depart[id]) and not depart.has(int(depart[id].get("sur", 0))):
			res[id] = transforme(depart[id], d, da, pivot)
			if depart[id].has("sur"):                    # un étage à part, seul : il reste à hauteur de sa maison
				res[id].y = depart[id].y
			monte[id] = sol_de(res[id], monde) - sol_de(depart[id], monde)
	var reste := depart.keys().filter(func(i): return conteneur(depart[i]) and not res.has(i))
	while not reste.is_empty():
		var suite := []
		for id in reste:
			var dessous := int(depart[id].sur)
			if monte.has(dessous):
				res[id] = transforme(depart[id], d, da, pivot)
				res[id].y = float(depart[id].y) + float(monte[dessous])
				monte[id] = monte[dessous]
			else:
				suite.append(id)
		if suite.size() == reste.size():
			break
		reste = suite
	for id in depart:
		if res.has(id):
			continue
		var n := transforme(depart[id], d, da, pivot)
		if n.has("y") and monte.has(int(n.get("dans", 0))):
			n.y = float(depart[id].y) + float(monte[int(n.dans)])
		res[id] = n
	return res


## Un modèle réutilisable : des éléments autour d'une origine. Leur hauteur est comptée depuis le sol fini du bâtiment, ou
## depuis le plus bas des objets.
func modele(ids: Array, nom_m: String, monde: Monde) -> Dictionary:
	var tous := avec_contenu(ids)
	if tous.is_empty():
		return {}
	var o := Vector3.INF
	var a := 0.0
	var bats := tous.filter(func(i): return conteneur(elements[i]))
	bats.sort_custom(func(x, y): return rang_etage(x) < rang_etage(y))
	if not bats.is_empty():
		var b: Dictionary = elements[bats[0]]
		var R := repere(b)
		o = Vector3(R[0].x, sol_de(b, monde), R[0].y)
		a = R[1]
	else:
		var c := Vector2.ZERO
		var n := 0
		var bas := INF
		for id in tous:
			var e: Dictionary = elements[id]
			for q in (e.points if e.has("points") else ([[e.x, e.z]] if e.has("x") else [])):
				c += Vector2(float(q[0]), float(q[1]))
				n += 1
			bas = minf(bas, float(e.get("y", INF)))
			for y in e.get("ys", []):
				bas = minf(bas, float(y))
		c /= maxi(n, 1)
		o = Vector3(c.x, bas if bas < INF else monde.hauteur(c.x, c.y), c.y)
		if tous.size() == 1:
			a = float(elements[tous[0]].get("a", 0.0))
	var l := []
	for id in tous:
		var e := transforme(elements[id], Vector3(-o.x, 0, -o.z), -a, Vector2(o.x, o.z))
		if e.has("y"):
			e.y = float(e.y) - o.y
		if e.has("alt"):
			e.alt = float(e.alt) - o.y
		if e.has("ys"):
			e.ys = (e.ys as Array).map(func(v): return float(v) - o.y)
		if e.has("sur") and not int(e.sur) in tous:      # rangé sans ce qui le porte
			e.erase("sur")
		e.id = id
		l.append(e)
	return {"nom": nom_m, "a": a, "genre": "batiment" if not bats.is_empty() else ("pnj" if tous.size() == 1 and elements[tous[0]].g == "pnj" else "groupe"), "elements": l}


## Pose un modèle ici, tourné de `a` degrés. Rend les numéros posés.
func poser_modele(M: Dictionary, p: Vector3, a: float, monde: Monde) -> Array:
	var neufs := {}
	var res := []
	var base := p.y
	var bats: Array = M.elements.filter(func(x): return conteneur(x))      # les bâtiments d'abord : leur contenu s'y rattache
	bats.sort_custom(func(x, y): return float(x.get("y", -1000.0)) < float(y.get("y", -1000.0)))
	for x in bats:                                     # du bas vers le haut
		var e := transforme(x, Vector3(p.x, base if x.has("y") else 0.0, p.z), a, Vector2.ZERO)
		e.erase("id")
		if x.has("sur"):
			e.sur = neufs.get(int(x.sur), 0)
			if e.sur == 0:
				e.erase("sur")
		neufs[int(x.id)] = ajouter(e)
		res.append(neufs[int(x.id)])
		if res.size() == 1 and not x.has("y"):
			base = sol_de(e, monde)
	for x in M.elements:
		if conteneur(x):
			continue
		var e := transforme(x, Vector3(p.x, base if (x.has("y") or x.has("alt") or x.has("ys")) else 0.0, p.z), a, Vector2.ZERO)
		e.erase("id")
		if x.has("dans"):
			e.dans = neufs.get(int(x.dans), 0)
			if e.dans == 0:
				e.erase("dans")
		res.append(ajouter(e))
	return res


# ================================================================ fichiers
static func _dossier() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DOSSIER))


## Le dossier « creations » posé à côté du jeu (version Windows) : une copie de chaque projet, facile à retrouver ou à
## envoyer ; un projet reçu de quelqu'un se dépose là. "" quand on ne peut pas y écrire (navigateur, tests).
static func dossier_a_cote() -> String:
	if not OS.has_feature("template") or OS.has_feature("web") or OS.has_feature("mobile"):
		return ""
	var d := OS.get_executable_path().get_base_dir().path_join("creations")
	return d if DirAccess.make_dir_recursive_absolute(d) == OK or DirAccess.dir_exists_absolute(d) else ""


static func _nom_fichier(n: String) -> String:
	var r := ""
	for c in Donnees._simplifier(n):
		r += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "-"
	while r.contains("--"):
		r = r.replace("--", "-")
	return r.trim_prefix("-").trim_suffix("-").left(40) if r.trim_prefix("-") != "" else "ville"


## Les projets : [{fichier, nom, date, n}], le plus récent d'abord.
static func liste() -> Array:
	_dossier()
	var res := {}
	for d in [DOSSIER, dossier_a_cote()]:
		if d == "":
			continue
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".json") or f == "bibliotheque.json":
				continue
			var ch: String = str(d).path_join(f)
			var t := FileAccess.get_modified_time(ch)
			if res.has(f) and int(res[f].t) >= t:
				continue
			var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(ch))
			if typeof(j) == TYPE_DICTIONARY and j.has("elements"):
				res[f] = {"fichier": ch, "nom": str(j.get("nom", f)), "t": t, "date": str(j.get("modifie", "")), "n": (j.elements as Array).size(), "calque": j.get("terrain", {}).has("calque"), "jouable": bool(j.get("jeu", {}).get("jouable", false))}
	var l := res.values()
	l.sort_custom(func(a, b): return int(a.t) > int(b.t))
	return l


func en_json() -> Dictionary:
	var l := []
	for id in elements:
		var e: Dictionary = (elements[id] as Dictionary).duplicate()
		e.id = id
		l.append(e)
	return {"version": VERSION, "nom": nom, "carte": Donnees.edition_carte(), "modifie": Time.get_datetime_string_from_system(false, true).left(16), "heure": heure, "camera": camera, "terrain": terrain, "jeu": jeu, "elements": l}


## Enregistre. L'écriture passe par un fichier à côté : une coupure ne peut pas abîmer le projet.
func enregistrer() -> bool:
	_dossier()
	if fichier == "" or not fichier.begins_with(DOSSIER):
		var base := _nom_fichier(nom) if fichier == "" else fichier.get_file().get_basename()
		var essai := base
		var n := 2
		while fichier == "" and FileAccess.file_exists(DOSSIER.path_join(essai + ".json")):
			essai = "%s-%d" % [base, n]
			n += 1
		fichier = DOSSIER.path_join(essai + ".json")
	var texte := JSON.stringify(en_json(), "", false)
	if not _ecrire(fichier, texte):
		return false
	var cote := dossier_a_cote()
	if cote != "":
		_ecrire(cote.path_join(fichier.get_file()), texte)
	sale = false
	return true


static func _ecrire(ch: String, texte: String) -> bool:
	var f := FileAccess.open(ch + ".tmp", FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(texte)
	f.close()
	if FileAccess.file_exists(ch):
		DirAccess.remove_absolute(ch + ".avant")
		DirAccess.rename_absolute(ch, ch + ".avant")
	return DirAccess.rename_absolute(ch + ".tmp", ch) == OK


static func ouvrir(ch: String) -> Creation:
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(ch))
	if typeof(j) != TYPE_DICTIONARY or not j.has("elements"):
		return null
	var c := de_json(j)
	c.fichier = ch
	return c


static func de_json(j: Dictionary) -> Creation:
	var c := Creation.new()
	c.nom = str(j.get("nom", "Sans nom"))
	c.jeu = j.get("jeu", {})
	c.heure = float(j.get("heure", 13.0))
	c.camera = j.get("camera", [])
	c.terrain = j.get("terrain", {})
	for e in j.elements:
		var id := int(e.id)
		e.erase("id")
		for k in ["dans", "sur"]:
			if e.has(k):
				e[k] = int(e[k])
		c.elements[id] = e
		c._prochain = maxi(c._prochain, id + 1)
	if int(j.get("version", 1)) < 2:                 # projet d'avant : les rues étaient dans le sol
		c._voies_du_jeu()
	return c


static func effacer(ch: String) -> void:
	for d in [DOSSIER, dossier_a_cote()]:
		if d == "":
			continue
		for fin in ["", ".avant"]:
			if FileAccess.file_exists(str(d).path_join(ch.get_file() + fin)):
				DirAccess.remove_absolute(str(d).path_join(ch.get_file() + fin))


# ---------------------------------------------------------------- bibliothèque : mes modèles, communs à tous les projets
static var _biblio: Variant = null


static func bibliotheque() -> Array:
	if _biblio == null:
		_biblio = []
		for ch in [BIBLIOTHEQUE, dossier_a_cote().path_join("bibliotheque.json")]:         # à côté du jeu : reçue de quelqu'un
			if FileAccess.file_exists(ch):
				var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(ch))
				for m in (j.get("modeles", []) if typeof(j) == TYPE_DICTIONARY else []):
					if not (_biblio as Array).any(func(x): return x.nom == m.nom and x.genre == m.genre):
						_biblio.append(m)
	return _biblio


static func garder_bibliotheque(l: Array) -> void:
	_biblio = l
	_dossier()
	var texte := JSON.stringify({"version": VERSION, "modeles": l}, "", false)
	_ecrire(BIBLIOTHEQUE, texte)
	if dossier_a_cote() != "":
		_ecrire(dossier_a_cote().path_join("bibliotheque.json"), texte)


## Range un modèle ; un modèle du même nom et du même genre est remplacé.
static func ranger_modele(M: Dictionary) -> void:
	var l := bibliotheque().filter(func(x): return not (x.nom == M.nom and x.genre == M.genre))
	l.append(M)
	garder_bibliotheque(l)


## Les modèles fournis avec le jeu (donnees/p27_modeles.json).
static func modeles_du_jeu() -> Array:
	return Donnees.modeles.get("modeles", [])


# ================================================================ copie de la capitale
static func vide(p_nom: String) -> Creation:
	var c := Creation.new()
	c.nom = p_nom
	c._voies_du_jeu()
	return c


## Une carte neuve, sans rien dessus.
static func carte_neuve(p_nom: String, forme: String, graine: int) -> Creation:
	var c := Creation.new()
	c.nom = p_nom
	c.terrain = {"forme": forme, "graine": graine}
	return c


## Des retouches posées sur le val du jeu : sa ville reste telle quelle, on n'y ajoute que du relief, de l'eau, des chemins, des passages…
static func retouches(p_nom: String) -> Creation:
	var c := Creation.new()
	c.nom = p_nom
	c.terrain = {"calque": Cartes.PRINCIPALE}
	return c


func _voies_du_jeu() -> void:
	for e in Routes.du_jeu():
		elements[_prochain] = e
		_prochain += 1


## Toute la ville, pièce par pièce : maisons, enceinte, tours, portes, escaliers, monuments, étals, lanternes, habitants.
static func copie_capitale(monde: Monde, p_nom := "Ma ville") -> Creation:
	var c := Creation.new()
	c.nom = p_nom
	var C: Dictionary = Donnees.capitale
	var pose := func(e: Dictionary) -> int:
		var id := c._prochain
		c._prochain += 1
		c.elements[id] = e
		return id
	var objet := func(cle: String, x: float, y: float, z: float, a_rad: float, plus := {}) -> int:
		var e := {"g": "objet", "c": cle, "x": x, "y": y, "z": z, "a": fposmod(rad_to_deg(a_rad), 360.0)}
		e.merge(plus, true)
		return pose.call(e)
	# --- les maisons
	var rang := 0
	var bats := Capitale.batiments_ville(monde)
	var nums := []
	for b in C.batiments:
		var s: Dictionary = bats[rang]
		var e := {"g": "batiment", "plan": str(b.plan), "nom": str(b.nom), "x": float(b.x), "z": float(b.z), "a": rad_to_deg(Batiments.theta(s)), "habit": "ville", "graine": HabitVille.graine(s)}
		if not b.get("mit", []).is_empty():
			e.mit = (b.mit as Array).map(func(v): return int(v))
		nums.append(pose.call(e))
		rang += 1
	# --- l'enceinte : un seul rempart fermé, une tour à chaque angle, les portes fortifiées
	var ouv := []
	for q in Capitale.portes():
		ouv.append({"s": int(q.cote), "u": 0.5, "t": "fortifiee", "larg": float(C.largeur_porte), "haut": 4.2, "nom": str(q.nom), "ouverte": true})
	var tours := {}
	var pts := []
	for k in C.sommets.size():
		pts.append([float(C.sommets[k][0]), float(C.sommets[k][1])])
		tours[str(k)] = {"r": float(C.tour_rayon), "sup": 0.0, "cotes": 8, "toit": false}
	pose.call({"g": "mur", "style": "rempart", "nom": "Enceinte de la ville", "points": pts, "ferme": true, "ep": float(C.epaisseur), "haut": 9.0, "alt": float(C.sommet), "matiere": 3, "creneaux": true, "tours": tours, "ouv": ouv})
	for k in C.rampes.size():
		var r: Dictionary = C.rampes[k]
		var axe := Vector2(float(r.axe[0]), float(r.axe[1]))
		var cote := 0
		var pl := Capitale.palier(k)
		if not pl.is_empty():
			cote = roundi(signf(((pl[0] + pl[2]) * 0.5 - Vector2(float(r.centre[0]), float(r.centre[1]))).dot(Vector2(axe.y, -axe.x))))
		objet.call("compo:escalier_rempart", float(r.centre[0]), float(r.y0), float(r.centre[1]), atan2(axe.x, axe.y),
			{"p": {"long": float(r.long), "larg": float(r.larg), "haut": float(C.sommet) - float(r.y0), "palier": 1 if not pl.is_empty() else 0, "cote": cote}})
	# --- monuments, ponts, murs entre les maisons
	for m in C.get("monuments", []):
		var y := monde.hauteur(float(m.x), float(m.z))
		if m.type == "clocher":
			objet.call("compo:clocher", float(m.x), y, float(m.z), 0.0, {"p": {"cote": float(m.cote), "haut": float(m.haut)}})
		else:
			objet.call("compo:puits", float(m.x), y, float(m.z), 0.0)
	for q in C.get("ponts", []):
		objet.call("compo:pont", float(q.x), float(q.y0), float(q.z), 0.0, {"p": {"long": float(q.long), "larg": float(q.larg), "fleche": float(q.fleche)}})
	for q in C.get("clotures", []):
		pose.call({"g": "mur", "style": "mur_moellons", "points": [[float(q.a[0]), float(q.a[1])], [float(q.b[0]), float(q.b[1])]], "ferme": false})
	# --- lanternes, étals, tonneaux, caisses
	for q in Flamme.lanternes_ville(monde):
		objet.call("forme:lanterne", q.x, Capitale.sol(monde, q.x, q.y), q.y, atan2(-(Capitale.centre().y - q.y), Capitale.centre().x - q.x))
	for r in DecorVille.liste(monde):
		var o := Vector2(r.x, r.z)
		var base: float = monde.hauteur(r.x, r.z) if is_nan(r.sol) else r.sol
		for x in r.l:
			var q := o + Vector2(x[1], x[3]).rotated(-float(r.a))
			var y: float = base + float(x[2]) + (monde.hauteur(q.x, q.y) - base if is_nan(r.sol) else 0.0)
			var e := {} if is_equal_approx(float(x[5]), 1.0) else {"e": float(x[5])}
			objet.call("kit:" + str(x[0]), q.x, y, q.y, float(r.a) + float(x[4]), e)
	# --- les postes de travail, l'autel, le registre, les boîtes aux lettres
	for p in Artisanat.postes_du_village(monde):
		objet.call("forme:" + str(p.type), p.x, Capitale.sol(monde, p.x, p.z), p.z, float(p.angle))
	var v := monde.point("village")
	for lieu in Donnees.foi.lieux_sacres:
		var ls: Dictionary = Donnees.foi.lieux_sacres[lieu]
		objet.call("forme:autel", float(ls.x), Capitale.sol(monde, float(ls.x), float(ls.z)), float(ls.z), atan2(v.x - float(ls.x), v.y - float(ls.z)))
	objet.call("forme:feu_de_camp", v.x - 1.0, Capitale.sol(monde, v.x - 1.0, v.y + 1.0), v.y + 1.0, 0.0)
	var pr: Dictionary = Donnees.parcelles.registre
	objet.call("forme:lutrin_registre", float(pr.x), Capitale.sol(monde, float(pr.x), float(pr.z)), float(pr.z), atan2(v.x - float(pr.x), v.y - float(pr.z)))
	for k in bats.size():
		var ou := _boite(bats[k])
		if not ou.is_empty():
			objet.call("forme:boite_murale", ou[0].x, float(bats[k].base_y), ou[0].y, ou[1], {"dans": nums[k]})
	# --- les habitants à demeure
	var pnj := func(role: String, n: String, skin: String, x: float, z: float, a: float, metier := "") -> void:
		pose.call({"g": "pnj", "role": role, "nom": n, "metier": metier, "skin": Apparence.habiller(skin, n), "x": x, "y": Capitale.sol(monde, x, z), "z": z, "a": fposmod(rad_to_deg(a), 360.0), "posture": "debout"})
	for qui in ["marchande", "intendant"]:
		var pq := monde.point(qui)
		var dir := (v - pq).normalized()
		pnj.call(qui, Donnees.village.pnj[qui].nom, Donnees.village.pnj[qui].skin, pq.x, pq.y, atan2(dir.x, dir.y), {"marchande": "Marchande", "intendant": "Intendant"}[qui])
		var pose_d := pq - dir * 1.6
		objet.call("compo:etal_marchande" if qui == "marchande" else "forme:panneau", pose_d.x, Capitale.sol(monde, pose_d.x, pose_d.y), pose_d.y, atan2(dir.x, dir.y))
	var dp: Dictionary = Donnees.parcelles.prevot
	pnj.call("greffier", str(dp.nom), str(dp.skin), float(dp.x), float(dp.z), atan2(v.x - float(dp.x), v.y - float(dp.z)), "Greffier")
	var de: Dictionary = Donnees.elevage.eleveuse
	pnj.call("eleveuse", str(de.nom), str(de.skin), float(de.x), float(de.z), atan2(v.x - float(de.x), v.y - float(de.z)), "Éleveuse")
	var db: Dictionary = Donnees.apparence.barbier
	pnj.call("barbiere", str(db.nom), Apparence.encoder(db.apparence, {"tenue": db.tenue}), float(db.x), float(db.z), atan2(v.x - float(db.x), v.y - float(db.z)), "Barbière")
	objet.call("forme:tabouret", float(db.x) - 1.1, Capitale.sol(monde, float(db.x) - 1.1, float(db.z) + 0.3), float(db.z) + 0.3, 0.0)
	objet.call("forme:enseigne_barbier", float(db.x) + 1.0, Capitale.sol(monde, float(db.x) + 1.0, float(db.z) - 0.4), float(db.z) - 0.4, 0.0)
	for id in Donnees.maitres.maitres:
		var m: Dictionary = Donnees.maitres.maitres[id]
		if m.has("pos"):
			var titre := str(m.nom).get_slice(" la " if str(m.nom).contains(" la ") else " le ", 1)       # « Ombeline la luthière »
			pnj.call(id, str(m.nom), str(m.get("skin", "robot_0")), float(m.pos[0]), float(m.pos[1]), atan2(v.x - float(m.pos[0]), v.y - float(m.pos[1])), titre.capitalize() if titre != "" else "Maître")
	var pv := monde.point("veilleur")
	pnj.call("veilleur", "Le Veilleur", "veilleur", pv.x, pv.y, atan2(v.x - pv.x, v.y - pv.y) + 0.6, "Veilleur")
	for g in C.get("gardes", []):
		if g.has("x"):
			pnj.call("garde", str(g.nom), "garde", float(g.x), float(g.z), deg_to_rad(float(g.get("angle", 90))), "Garde")
	c._voies_du_jeu()
	return c


## Où est la boîte aux lettres d'une maison : à droite de sa porte. [place, angle], ou [].
static func _boite(b: Dictionary) -> Array:
	if not Donnees.capitale.get("boites", false) or b.plan in Donnees.parcelles.ville.publics_plans:
		return []
	for m in b.modules:
		if int(m.n) != 0 or Batiments.def(m.t).get("ouverture", "") != "porte":
			continue
		var ou := Batiments.position_module(b, m)
		var n := (ou - Batiments.centre_case(b, int(m.i), int(m.j))).normalized()
		var t := Vector2(-n.y, n.x)
		var mieux := t
		var note := -1
		for sg in [1.0, -1.0]:                  # du côté où le mur continue sans fenêtre (comme p21_boites.gd)
			var ici := 0
			for a in b.modules:
				if int(a.n) == 0 and int(a.get("c", -1)) == int(m.c) and Batiments.def(a.t).get("place", "") == "bord" and Batiments.position_module(b, a).distance_to(ou + t * float(sg) * 2.0) < 0.3:
					ici = 2 if str(Batiments.def(a.t).get("ouverture", "")) == "" and not str(a.t).ends_with("_fenetre") else 1
			if ici > note:
				note = ici
				mieux = t * float(sg)
		return [ou + mieux * 1.02 + n * 0.14, atan2(n.x, n.y)]
	return []
