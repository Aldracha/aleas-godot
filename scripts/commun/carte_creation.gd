class_name CarteCreation
extends RefCounted
## Un projet du mode créatif, tel que le jeu le comprend (serveur et client, à l'identique) : le sol sculpté et l'eau, les arbres à
## abattre et les filons, les murs qui arrêtent, les planchers, les escaliers, les ponts et les mines où l'on marche, les bâtiments,
## les passages vers les autres cartes. L'affichage reste celui du mode créatif (VueCreation). Doc : docs/cartes.md

const ID := -30                       # nos surfaces et nos rampes dans Batiments
const RES := 2000000                  # numéros des ressources : RES + numéro de l'élément
const BAT := 950000                   # et des bâtiments
const ETAGE_MINE := -1                # le premier niveau ; ceux du dessous : -2, -3… (Mines.niveaux)
const LARGE_JOUEUR := 0.22            # on ne marche pas plus près que ça d'une paroi de mine
const LOIN := -9000.0                 # là où l'on range les gens et les lieux que cette carte n'a pas
const ARBRES := {"CommonTree": "chene", "TwistedTree": "chene", "DeadTree": "chene", "Pine": "pin", "Rock_Medium": "rocher", "Bush_Common": "buisson_baies"}
## Ce qui sert vraiment en jeu : le serveur en fait ses propres constructions, ouvertes à tous.
const UTILES := ["feu_de_camp", "cheminee", "fourneau", "four_pain", "forge", "bas_fourneau", "charbonniere", "etabli", "billot", "metier_tisser", "table_architecte", "lit", "lit_bois", "grand_lit", "tabouret", "banc", "chaise", "fauteuil"]
## Bêtes sauvages : ce qu'on trouve selon le réglage de la carte et son biome. espèce -> nombre de groupes, par groupe.
const BETES := {
	"tempere": {"paisibles": {"cerf": [3, 1], "biche": [4, 2], "lapin": [6, 2], "lievre": [3, 1], "herisson": [3, 1], "renard": [2, 1]}, "toutes": {"sanglier": [3, 2], "loup": [2, 2], "ours": [1, 1]}},
	"froid": {"paisibles": {"cerf": [4, 1], "biche": [3, 2], "lievre": [5, 2], "renard": [3, 1]}, "toutes": {"loup": [4, 3], "ours": [2, 1], "brumeloup": [1, 1]}},
	"aride": {"paisibles": {"lievre": [5, 1], "belette": [3, 1], "renard": [2, 1]}, "toutes": {"sanglier": [1, 2], "cendrecorne": [2, 1]}},
}

var cle: String
var titre: String
var creation: Creation
var monde: Monde
var calque := false                   # des retouches posées sur le val, qui garde sa ville et ses gens
var passages: Array = []              # [{nom, vers, arr, x, z, u (vers dehors), larg, id}]
var _sols: Array = []                 # ce qui porte : {poly, etage, id, hauteur}
var _rampes: Array = []
var _murs := {}                       # étage -> [[a, b]]
var _joints: Array = []               # entre deux niveaux de mine


func _init(p_cle: String, j: Dictionary) -> void:
	cle = p_cle
	creation = Creation.de_json(j)
	titre = Cartes.titre_de(cle, creation.nom)
	calque = creation.terrain.has("calque")


## Une carte neuve du projet, sans ce qu'on y a sculpté : ce que l'affichage retravaille lui-même.
func brute() -> Monde:
	var m := CarteNeuve.monde(creation.terrain) if CarteNeuve.connait(creation.terrain) else Monde.charger("res://monde/" + Donnees.CARTE)
	if not CarteNeuve.connait(creation.terrain):
		Capitale.filtrer_ressources(m)
	m.ressources = _ressources(m)
	return m


## Remplit Donnees pour cette carte : le monde, et rien de ce qui appartient au val si ce n'en est pas une retouche.
func preparer() -> void:
	if not calque:
		Donnees.carte = cle
	monde = brute()
	_sculpter()
	_passages()
	if not calque:
		_vider()
	Donnees.monde = monde
	_construire()
	_sol_brut = Callable()                                   # le relief de travail ne sert plus
	_relief = null
	for r in monde.ressources:                               # les filons : à quel niveau ?
		if r.size() > 8 and int(r[6]) < 0:
			r[6] = niveau_de(Vector2(r[2], r[3]), float(r[8]))
	Ramassage.semer(monde)


func reglage(quoi: String, defaut: Variant) -> Variant:
	return creation.jeu.get(quoi, defaut)


func biome() -> String:
	return str(creation.terrain.get("biome", "tempere"))


# ================================================================ le sol
func _sculpter() -> void:
	var R := ReliefCreation.new(monde, null)
	for id in creation.elements:
		var e: Dictionary = creation.elements[id]
		match str(e.g):
			"relief": R.carre(id, e)
			"eau": R.eau(id, e)
			"entree": R.entree(id, e)
	R.composer()
	if R.profils.is_empty():
		monde.eaux = PackedFloat32Array()
	_sol_brut = R.sol_brut
	_relief = R


var _sol_brut: Callable
var _relief: ReliefCreation           # un Callable ne retient pas son objet


## Arbres, rochers, buissons et filons : ceux de la carte moins ceux qu'on a ôtés, et ceux du projet.
func _ressources(m: Monde) -> Array:
	var otes := {}
	var plus := []
	for id in creation.elements:
		var e: Dictionary = creation.elements[id]
		if e.g == "coupe":
			otes[int(e.res)] = true
		elif e.g == "objet":
			var t := type_ressource(str(e.c))
			if t != "":
				var x := float(e.x)
				var z := float(e.z)
				plus.append([RES + id, t, x, z, deg_to_rad(float(e.get("a", 0.0))), float(e.get("e", 1.0)), ETAGE_MINE if e.get("mine", false) else 0, str(e.c).get_slice(":", 1), float(e.get("y", m.hauteur(x, z)))])
	return m.ressources.filter(func(r): return not otes.has(int(r[0]))) + plus


static func type_ressource(c: String) -> String:
	if c.begins_with("forme:filon_"):
		return c.substr(6)
	if c.begins_with("nature:"):
		var n := c.substr(7)
		for k in ARBRES:
			if n.begins_with(k):
				return ARBRES[k]
	return ""


# ================================================================ une carte sans ville
func _vider() -> void:
	var D := Donnees
	D.capitale = {}
	D.grottes = []
	D.parcelles = D.parcelles.duplicate(true)
	D.parcelles.merge({"lots": [], "reserves": [], "voies": []}, true)
	D.parcelles.reglages.obligatoire = not bool(reglage("batir", true))
	for x in [D.parcelles.prevot, D.parcelles.registre, D.construction.architecte, D.elevage.eleveuse, D.apparence.barbier, D.depouilles.cimetiere]:
		x.x = LOIN
		x.z = LOIN
	D.maitres.maitres = {}
	D.foi.lieux_sacres = {}
	D.village.candidats = []
	D.village.nouveaux_venus = []
	D.faune.zones = _betes()
	D.faune.camps = []
	var d := depart()
	for k in ["village", "feu_village", "veilleur", "marchande", "intendant"]:
		monde.meta[k] = {"x": LOIN, "z": LOIN, "r": 0.0}
	monde.meta.apparition = {"x": d.x, "z": d.y}
	monde.meta.gues = []
	var haut := 20.0
	for i in range(0, monde.hauteurs.size(), 97):
		haut = maxf(haut, monde.hauteurs[i])
	monde.meta.hauteur_max = haut
	# climat
	var B := CarteNeuve.biome(creation.terrain)
	D.climat = {"aspect": str(B.aspect), "chaleur": float(B.chaleur)}
	if str(B.aspect) != "":
		for s in D.meteo.probabilites:
			D.meteo.probabilites[s] = D.meteo.probabilites[str(B.aspect)]


## Là où l'on arrive sans passage : un endroit sec et plat, au plus près du milieu.
func depart() -> Vector2:
	var c := Vector2.ONE * monde.taille * 0.5
	for k in 900:
		var q := c + Vector2.from_angle(k * 2.4) * sqrt(k) * 7.0
		if q.x > 20 and q.y > 20 and q.x < monde.taille - 20 and q.y < monde.taille - 20 and monde.profondeur_eau(q.x, q.y) < -0.5 \
				and Vector2(monde.hauteur(q.x + 2, q.y) - monde.hauteur(q.x - 2, q.y), monde.hauteur(q.x, q.y + 2) - monde.hauteur(q.x, q.y - 2)).length() < 1.4:
			return q
	return c


func _betes() -> Array:
	var quoi := str(reglage("betes", "toutes"))
	var res := []
	if quoi == "aucune":
		return res
	var al := RandomNumberGenerator.new()
	al.seed = hash(cle)
	var l: Dictionary = BETES.get(biome(), BETES.tempere)
	for groupe in (["paisibles"] if quoi == "paisibles" else ["paisibles", "toutes"]):
		for esp in l[groupe]:
			for k in int(l[groupe][esp][0]):
				for essai in 12:
					var x := al.randf_range(60.0, monde.taille - 60.0)
					var z := al.randf_range(60.0, monde.taille - 60.0)
					if monde.profondeur_eau(x, z) < -0.6 and absf(monde.hauteur(x + 6, z) - monde.hauteur(x - 6, z)) < 6.0 and not passages.any(func(p): return Vector2(p.x, p.z).distance_to(Vector2(x, z)) < 70.0):
						res.append({"espece": esp, "x": x, "z": z, "rayon": 32, "n": int(l[groupe][esp][1])})
						break
	return res


# ================================================================ passages
func _passages() -> void:
	for id in creation.elements:                             # les puits : on y boit
		var p: Dictionary = creation.elements[id]
		if p.g == "objet" and str(p.c) == "compo:puits":
			monde.meta.puits = monde.meta.get("puits", []) + [{"x": float(p.x), "z": float(p.z)}]
	for id in creation.elements:
		var e: Dictionary = creation.elements[id]
		if e.g == "passage":
			passages.append({"id": id, "nom": str(e.get("nom", "")), "vers": str(e.get("vers", "")), "arr": str(e.get("arr", "")), "x": float(e.x), "z": float(e.z), "u": Mines.dir(e), "larg": float(e.get("larg", 6.0)), "mine": bool(e.get("mine", false)), "y": float(e.get("y", 0.0))})


## Le passage que l'on franchit en allant de a à b, ou {}. Il y en a aussi au fond des mines (étage -1).
func franchi(a: Vector2, b: Vector2, etage := 0) -> Dictionary:
	for p in passages:
		if p.mine != (etage < 0) or etage > 0 or (p.mine and niveau_de(Vector2(p.x, p.z), p.y) != etage):
			continue
		var o := Vector2(p.x, p.z)
		if absf((b - o).x) > 14.0 or absf((b - o).y) > 14.0:
			continue
		if absf((b - o).dot(Vector2(-p.u.y, p.u.x))) < p.larg * 0.5 + 0.8 and (a - o).dot(p.u) < 0.0 and (b - o).dot(p.u) >= 0.0:
			return p
	return {}


## Le passage devant lequel on se trouve (à moins de `portee`), ou {}.
func passage_pres(q: Vector2, portee: float, etage := 0) -> Dictionary:
	var mieux := {}
	for p in passages:
		if p.mine != (etage < 0) or etage > 0 or (p.mine and niveau_de(Vector2(p.x, p.z), p.y) != etage):
			continue
		var d := q.distance_to(Vector2(p.x, p.z))
		if d < portee:
			portee = d
			mieux = p
	return mieux


## Où l'on arrive : [point, angle du regard (radians, atan2(x, z)), étage]. Par le passage nommé, sinon celui qui mène d'où l'on vient.
func arrivee(nom: String, depuis: String) -> Array:
	var ici := {}
	for p in passages:
		if (nom != "" and p.nom == nom) or (nom == "" and ici.is_empty() and p.vers == depuis):
			ici = p
	if ici.is_empty():
		for p in passages:
			if p.vers == depuis:
				ici = p
				break
	if ici.is_empty():
		var d := monde.point("apparition")
		return [d, 0.0, 0]
	var regard := atan2(-ici.u.x, -ici.u.y)
	if ici.mine:                                           # dans une galerie : au plus loin où elle porte encore
		for d in [4.0, 3.0, 2.0, 1.2]:
			var q: Vector2 = Vector2(ici.x, ici.z) - ici.u * d
			var n := niveau_de(Vector2(ici.x, ici.z), ici.y)
			if _sols.any(func(s): return int(s.etage) == n and not is_nan(float(s.hauteur.call(q.x, q.y)))):
				return [q, regard, n]
	return [Vector2(ici.x, ici.z) - ici.u * 4.0 + Vector2(-ici.u.y, ici.u.x) * randf_range(-1.0, 1.0) * minf(1.5, ici.larg * 0.3), regard, 0]


# ================================================================ ce qui arrête et ce qui porte
func installer(bat: Batiments) -> void:
	bat.surfaces = bat.surfaces.filter(func(s): return int(s.id) != ID)
	bat.rampes = bat.rampes.filter(func(r): return int(r.id) != ID)
	bat.surfaces.append_array(_sols)
	bat.rampes.append_array(_rampes)
	bat.joints = _joints
	for n in _murs:
		bat.murs_fixes[n] = (bat.murs_fixes.get(n, []) as Array) + _murs[n]
	bat.invalider()


static func utile(e: Dictionary) -> bool:
	return e.g == "objet" and str(e.c).begins_with("forme:") and str(e.c).substr(6) in UTILES and is_equal_approx(float(e.get("e", 1.0)), 1.0) and absf(float(e.get("rx", 0.0))) + absf(float(e.get("rz", 0.0))) < 1.0


func batiments() -> Array:
	var res := []
	for id in creation.elements:
		var e: Dictionary = creation.elements[id]
		if utile(e):
			res.append({"id": BAT + id, "type": str(e.c).substr(6), "x": float(e.x), "z": float(e.z), "y": float(e.get("y", 0.0)), "angle": deg_to_rad(float(e.get("a", 0.0))), "etage": niveau_de(Vector2(float(e.x), float(e.z)), float(e.get("y", 0.0))) if e.get("mine", false) else _etage_dans(e, float(e.get("y", 0.0))),
				"par": titre, "proprio": "", "ville": true, "dessine": true})
	for id in creation.elements:
		var e: Dictionary = creation.elements[id]
		if e.g == "batiment" and not Creation.plan_de(e).is_empty():
			var s := Creation.structure(BAT + id, e, monde)
			s.habit = "ville" if s.ville else "campagne"
			s.merge({"ville": true, "dessine": true, "par": titre, "lits": 0}, true)
			res.append(s)
	return res


func _mur(n: int, a: Vector2, b: Vector2) -> void:
	if a.distance_to(b) < 0.02:
		return
	if not _murs.has(n):
		_murs[n] = []
	_murs[n].append([a, b])


func _sol(n: int, poly: PackedVector2Array, h: Variant) -> void:
	if poly.size() < 3:
		return
	var f: Callable = h if h is Callable else (func(_x: float, _z: float) -> float: return float(h))
	_sols.append({"poly": poly, "etage": n, "id": ID, "hauteur": f})


func _construire() -> void:
	_sols.clear()
	_rampes.clear()
	_murs.clear()
	var apres := []
	for id in creation.elements:
		var e: Dictionary = creation.elements[id]
		if e.get("mine", false):
			continue
		if e.g == "mur":
			if FormesMaison.est(e):
				_maison(id, e)
			else:
				_enceinte(e)
		elif e.g == "objet":
			apres.append(id)
	for id in apres:                                         # un escalier cherche l'étage où il arrive : les planchers d'abord
		var e: Dictionary = creation.elements[id]
		if not _escalier(e):
			_objet(id, e)
	_creuser()


## Un mur, une clôture, un rempart : ses faces, percées de ses portes ; ses tours ; et le chemin de ronde s'il est assez large.
func _enceinte(e: Dictionary) -> void:
	var p := FormesMurs.points(e)
	if p.size() < 2:
		return
	var d := FormesMurs.ep(e) * 0.5
	var T := FormesMurs.tours(e)
	var sg := FormesMurs.sens(e)
	var ronde := d >= 0.75 and FormesMurs.haut(e) >= 2.2
	for s in FormesMurs.nb_cotes(e):
		var a := p[s]
		var b := p[(s + 1) % p.size()]
		var L := a.distance_to(b)
		if L < 0.05:
			continue
		var t := (b - a) / L
		var n := Vector2(-t.y, t.x)
		var trous := []
		for o in FormesMurs.ouvertures(e, s):
			trous.append([float(o.m) - float(o.larg) * 0.5, float(o.m) + float(o.larg) * 0.5])
		var u := 0.0
		for q in trous + [[L, L]]:
			if q[0] > u:
				if d < 0.35:
					_mur(0, a + t * u, a + t * q[0])
				else:
					for c in [-d, d]:
						_mur(0, a + t * u + n * c, a + t * q[0] + n * c)
			if d >= 0.35:                                 # les côtés du passage
				for x in [q[0], q[1]]:
					_mur(0, a + t * x - n * d, a + t * x + n * d)
			u = maxf(u, q[1])
		if ronde:
			var dehors := n * sg
			var ext := dehors * (d - 0.55)
			var inte := -dehors * d
			var en := e
			var m := monde
			_sol(1, PackedVector2Array([a + ext, b + ext, b + inte, a + inte]), func(x: float, z: float) -> float: return FormesMurs.sommet(en, m, Geometry2D.get_closest_point_to_segment(Vector2(x, z), a, b)))
	for k in T.size():
		var poly := PackedVector2Array()
		var r := float(T[k].r)
		for i in 8:
			poly.append(Vector2(T[k].c) + Vector2.from_angle(TAU * (i + 0.5) / 8.0) * r)
		for i in 8:
			var a := poly[i]
			var b := poly[(i + 1) % 8]
			# entre les tours d'une porte, on passe
			var libre := false
			for s in FormesMurs.nb_cotes(e):
				for o in FormesMurs.ouvertures(e, s):
					var m := p[s].lerp(p[(s + 1) % p.size()], float(o.m) / maxf(0.01, p[s].distance_to(p[(s + 1) % p.size()])))
					if Geometry2D.get_closest_point_to_segment(m, a, b).distance_to(m) < float(o.larg) * 0.5 - 0.1:
						libre = true
			if not libre:
				_mur(0, a, b)
		if ronde:
			var c: Vector2 = T[k].c
			var en := e
			var m := monde
			_sol(1, poly, func(_x: float, _z: float) -> float: return FormesMurs.sommet(en, m, c))


## Une maison tracée : à chaque étage son plancher et ses murs ; on passe par les portes, les arcades et là où il n'y a pas de mur.
func _maison(id: int, e: Dictionary) -> void:
	var rang := creation.rang_etage(id)
	var base := FormesMaison.base(e, monde)
	var clos := FormesMurs.ferme(e)
	if e.has("dans") or (not clos and e.has("y")):           # une cloison, à l'étage où elle est posée
		rang = _etage_dans(e, base)
	for n in FormesMaison.niveaux(e):
		var c := FormesMaison.contour(e, n)
		if clos:
			_sol(rang + n, c, base + n * FormesMaison.E + 0.02)
		for s in FormesMurs.nb_cotes(e):
			var a := c[s]
			var b := c[(s + 1) % c.size()]
			var L := a.distance_to(b)
			if L < 0.05:
				continue
			var t := (b - a) / L
			var l := FormesMaison.decouper(L)
			for k in l.size():
				var u := float(l[k].u)
				var v := u + float(l[k].l)
				if FormesMaison.sans_mur(e, s, k, n) == "vide":
					continue
				var demi := 0.0
				if FormesMaison.sans_mur(e, s, k, n) == "":
					demi = _passage(FormesMaison.type_panneau(e, s, k, n)) * float(l[k].get("sx", 1.0))
				if demi > 0.0:
					_mur(rang + n, a + t * u, a + t * ((u + v) * 0.5 - demi))
					_mur(rang + n, a + t * ((u + v) * 0.5 + demi), a + t * v)
				else:
					_mur(rang + n, a + t * u, a + t * v)
	if clos and (str(e.get("toit", "toit_tuile")) == "terrasse" or not creation.etages_sur(id).is_empty()):
		_sol(rang + FormesMaison.niveaux(e), FormesMaison.sommet(e), FormesMaison.dessus(e, monde) + 0.02)


## Demi-largeur du passage dans ce panneau (0 : on ne passe pas).
static func _passage(ty: String) -> float:
	var o := FormesMaison.ouverture(ty)
	if o == "porte":
		return 0.5
	if o in ["baie", "ouvert", "arcade", "passage"]:
		return 0.85
	return Batiments.passage(ty) if Donnees.construction.modules.has(ty) else 0.0


## L'étage d'une chose posée à la hauteur y dans un bâtiment (e.dans), ou sur un plancher du projet.
func _etage_dans(e: Dictionary, y: float) -> int:
	var d := int(e.get("dans", 0))
	if creation.elements.has(d):
		var m: Dictionary = creation.elements[d]
		return maxi(0, creation.rang_etage(d) + roundi((y - Creation.sol_de(m, monde)) / FormesMaison.E))
	return _etage_en(Vector2(float(e.get("x", 0.0)), float(e.get("z", 0.0))), y)


## L'étage du sol qui se trouve ici à cette hauteur (à 70 cm près), ou -99.
func _etage_en(q: Vector2, y: float, defaut := 0) -> int:
	var mieux := 0.7
	var n := defaut
	for s in _sols:
		if Geometry2D.is_point_in_polygon(q, s.poly):
			var h: float = s.hauteur.call(q.x, q.y)
			if absf(h - y) < mieux:
				mieux = absf(h - y)
				n = int(s.etage)
	return n


func _vers(e: Dictionary, x: float, z: float) -> Vector2:
	var v := Basis(Vector3.UP, deg_to_rad(float(e.get("a", 0.0)))) * Vector3(x, 0, z)
	return Vector2(float(e.x) + v.x, float(e.z) + v.z)


func _rect(e: Dictionary, x0: float, z0: float, x1: float, z1: float) -> PackedVector2Array:
	return PackedVector2Array([_vers(e, x0, z0), _vers(e, x1, z0), _vers(e, x1, z1), _vers(e, x0, z1)])


## Escaliers, ponts et dalles : là où l'on marche. Faux si l'objet n'en est pas un.
func _escalier(e: Dictionary) -> bool:
	var c := str(e.c)
	var P: Dictionary = e.get("p", {})
	var k := float(e.get("e", 1.0))
	var y := float(e.get("y", 0.0))
	if absf(float(e.get("rx", 0.0))) > 3.0 or absf(float(e.get("rz", 0.0))) > 3.0:
		return false
	var bas: Vector2
	var haut: Vector2
	var larg := 0.0
	var dy := 0.0
	var m := FormesCreation.montee(c, P)
	match c:
		"compo:pont", "compo:pont_bois":
			var R := FormesCreation.reglages(c, P)
			var lo := float(R.long) * 0.5 * k
			var la := float(R.larg) * 0.5 * k
			var o := Vector2(float(e.x), float(e.z))
			var ax := (_vers(e, 1, 0) - o).normalized()
			_sol(0, _rect(e, -lo, -la, lo, la), func(x: float, z: float) -> float:
				var u := clampf((Vector2(x, z) - o).dot(ax) / lo, -1.0, 1.0)
				return y + float(R.fleche) * k * (1.0 - u * u) + 0.02)
			if c == "compo:pont" or float(R.get("rampe", 1.0)) > 0.5:
				for sg in [-la, la]:
					_mur(0, _vers(e, -lo, sg), _vers(e, lo, sg))
			return true
		"compo:dalle":
			var R := FormesCreation.reglages(c, P)
			var q := Vector2(float(R.larg), float(R.long)) * 0.5 * k
			_sol(_etage_dans(e, y), _rect(e, -q.x, -q.y, q.x, q.y), y + float(R.haut) * k)
			return true
		"compo:escalier_rempart", "compo:escalier_pierre":
			var R := FormesCreation.reglages(c, P)
			var lo := float(R.long) * 0.5 * k
			larg = float(R.larg) * k
			dy = float(R.haut) * k
			bas = _vers(e, 0, -lo)
			haut = _vers(e, 0, lo)
			if c == "compo:escalier_rempart" and float(R.palier) > 0.5:
				var W := (larg + 0.9 * k) * 0.5
				var cx := float(R.cote) * 0.45 * k
				_sol(1, _rect(e, cx - W, lo, cx + W, lo + 2.7 * k), y + dy)
		_:
			if m.is_empty():
				return false
			larg = float(m[2]) * k
			dy = float(m[1]) * k
			bas = _vers(e, 0, 0)
			haut = _vers(e, 0, -float(m[0]) * k)
	var t := (haut - bas).normalized()
	var L := bas.distance_to(haut)
	var e0 := _etage_en(bas - t * 0.3, y, _etage_dans(e, y) if e.has("dans") else 0)
	var e1 := _etage_en(haut + t * 0.45, y + dy, -99)
	if e1 == -99 or e1 == e0:                                # il mène à un talus, à un perron : une pente, au même étage
		_sol(e0, PackedVector2Array([bas + t.orthogonal() * larg * 0.5, haut + t.orthogonal() * larg * 0.5, haut - t.orthogonal() * larg * 0.5, bas - t.orthogonal() * larg * 0.5]),
			func(x: float, z: float) -> float: return y + dy * clampf((Vector2(x, z) - bas).dot(t) / L, 0.0, 1.0))
		return true
	_rampes.append({"centre": (bas + haut) * 0.5, "axe": t, "long": L, "larg": maxf(0.9, larg - 0.1), "y0": y, "y1": y + dy, "e0": mini(e0, e1), "e1": maxi(e0, e1), "id": ID} if e1 > e0 else
		{"centre": (bas + haut) * 0.5, "axe": -t, "long": L, "larg": maxf(0.9, larg - 0.1), "y0": y + dy, "y1": y, "e0": e1, "e1": e0, "id": ID})
	return true


## Un gros meuble, un étal, un rocher, une pièce de mur : on en fait le tour.
func _objet(_id: int, e: Dictionary) -> void:
	var c := str(e.c)
	var F := FormesCreation.fiche(c)
	var rayon := str(F.get("rayon", ""))
	if type_ressource(c) != "" or utile(e) or rayon in ["plantes", "sols", "murs_deco", "livres", "animaux", "lumieres"] or c.begins_with("nature:"):
		return
	var b := FormesCreation.boite(c, e.get("p", {}))
	var k := float(e.get("e", 1.0))
	var larg := Vector2(b.size.x, b.size.z) * k
	if b.size.y * k < 0.7 or b.position.y * k > 0.6 or maxf(larg.x, larg.y) < 0.6 or larg.x * larg.y > 90.0:
		return
	if rayon == "pieces" and (c.contains("Door") or c.contains("Arch") or c.contains("Roof") or c.contains("Floor") or b.size.y * k < 1.2):
		return
	var y := float(e.get("y", 0.0))
	var n := _etage_dans(e, y) if e.has("dans") else _etage_en(Vector2(float(e.x), float(e.z)), y)
	if n == 0 and not e.has("dans") and y + b.position.y * k > monde.hauteur(float(e.x), float(e.z)) + 1.6:
		return                                                # accroché en hauteur
	if minf(larg.x, larg.y) < 0.35:
		var z0 := (b.position.z + b.size.z * 0.5) * k
		var x0 := (b.position.x + b.size.x * 0.5) * k
		if larg.x > larg.y:
			_mur(n, _vers(e, b.position.x * k, z0), _vers(e, b.end.x * k, z0))
		else:
			_mur(n, _vers(e, x0, b.position.z * k), _vers(e, x0, b.end.z * k))
		return
	var r := 0.12                                             # un peu moins que son encombrement : on frôle
	var q := _rect(e, b.position.x * k + r, b.position.z * k + r, b.end.x * k - r, b.end.z * k - r)
	for i in 4:
		_mur(n, q[i], q[(i + 1) % 4])


# ================================================================ les mines : l'étage -1
func _creuser() -> void:
	var l := []
	var entrees := []
	for id in creation.elements:
		var e: Dictionary = creation.elements[id]
		if e.g == "galerie" and (e.points as Array).size() > 1:
			l.append(Mines.morceau(id, e))
		elif e.g == "entree":
			var m := Mines.descente(id, e, Mines.seuil(e, _sol_brut) + 0.06)
			l.append(m)
			entrees.append(m)
	var N := Mines.niveaux(l)
	_joints = N.joints
	for g in N.ensembles:
		var T: Dictionary = Mines.creuser(g.m, g.coupes).trame
		for m in g.m:                                        # l'étage du pied de chaque descente
			for e in entrees:
				if m.id == e.id and m.has("bouche"):
					e.etage = g.n
		var o: Vector2 = T.o
		var f := o + Vector2(T.nx - 1, T.nz - 1) * Mines.PAS
		_sol(int(g.n), PackedVector2Array([o, Vector2(f.x, o.y), f, Vector2(o.x, f.y)]), func(x: float, z: float) -> float:
			var q := Vector2(x, z)
			return NAN if Mines.lire(T, "W", q) > -LARGE_JOUEUR else Mines.lire(T, "Y", q))
	for m in entrees:
		var b: Vector2 = m.bouche
		var u: Vector2 = m.u
		var L := Mines.long(m.e)
		var larg := float(m.demi) * 2.0
		_rampes.append({"centre": b + u * L * 0.5, "axe": -u, "long": L, "larg": larg - 0.5, "y0": float(m.e.y), "y1": float(m.y1), "e0": int(m.get("etage", ETAGE_MINE)), "e1": 0, "id": ID, "mine": true})
		var pied := b - u * Grottes.SEUIL
		var h0 := monde.hauteur(pied.x, pied.y)
		var y1 := float(m.y1)
		var n := Vector2(-u.y, u.x) * larg * 0.5
		var mo := monde
		_sol(0, PackedVector2Array([pied - n, b + u * 0.2 - n, b + u * 0.2 + n, pied + n]), func(x: float, z: float) -> float:
			return maxf(lerpf(h0, y1, clampf((Vector2(x, z) - pied).dot(u) / Grottes.SEUIL, 0.0, 1.0)), minf(mo.hauteur(x, z), y1)))
		for sg in [-1.0, 1.0]:                                # les rochers de part et d'autre de la bouche
			_mur(0, b - u * 0.6 + n * sg * 1.05, b + u * 1.4 + n * sg * 1.05)


## Le niveau de mine où se trouve cette chose, d'après sa hauteur.
func niveau_de(q: Vector2, y: float) -> int:
	var n := ETAGE_MINE
	var mieux := 1.6
	for s in _sols:
		if int(s.etage) < 0 and Geometry2D.is_point_in_polygon(q, s.poly):
			for d in [Vector2.ZERO, Vector2(0.6, 0), Vector2(-0.6, 0), Vector2(0, 0.6), Vector2(0, -0.6)]:      # contre une paroi, on regarde à côté
				var h: float = s.hauteur.call(q.x + d.x, q.y + d.y)
				if not is_nan(h) and absf(h - y) < mieux:
					mieux = absf(h - y)
					n = int(s.etage)
	return n


## Le nom de la mine où l'on se trouve, ou "".
func mine_en(q: Vector2) -> String:
	for id in creation.elements:
		var e: Dictionary = creation.elements[id]
		if e.g == "entree" and Mines.bouche(e).distance_to(q) < 200.0:
			return Mines.nom(e)
	return ""
