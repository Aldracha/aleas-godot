class_name FormesCreation
extends RefCounted
## Les modèles du catalogue créatif : pièces des kits (« kit:Barrel »), modèles du jeu (« forme:forge »), ensembles réglables
## faits par le code (« compo:tour »). Tout sort d'ici, posé dans la ville comme sur les vignettes.

const VEGETAL := ["pin", "chene", "buisson_baies", "souche", "rocher"]
## Les arbres et les rochers d'avant le pack nature : les projets qui en ont montrent les nouveaux.
const REMPLACES := {"forme:pin": "nature:Pine_1", "forme:chene": "nature:CommonTree_1", "forme:rocher": "nature:Rock_Medium_1", "forme:buisson_baies": "nature:Bush_Common", "forme:souche": "nature:souche"}
const MATIERES_SOL := [Kits.PIERRE_TAILLEE, Kits.APPAREIL, Kits.MOELLONS, Kits.BRIQUE, Kits.PLANCHES, Kits.TUILES]

static var _cache := {}
static var _boites := {}


## Un terrain plat : les monuments de la capitale se dessinent alors autour de l'origine.
class Plat:
	extends Monde

	func hauteur(_x: float, _z: float) -> float:
		return 0.0


static func fiche(c: String) -> Dictionary:
	return Creation.D().catalogue.get(c, {})


## Les réglages d'un ensemble, complétés par leurs valeurs de départ.
static func reglages(c: String, p: Dictionary) -> Dictionary:
	var r := {}
	for x in fiche(c).get("p", []):
		r[x[0]] = float(p.get(x[0], x[2]))
	return r


## Le modèle vraiment montré : les nouvelles plantes à la place des anciennes, et ceux que le joueur a refaits (MesModeles).
static func vrai(c: String) -> String:
	c = REMPLACES.get(c, c)
	return MesModeles.remplacants.get(c, c)


## Ce modèle a changé (fichier relu, réglages) : on le refera.
static func oublier(c: String) -> void:
	for d in [_cache, _boites]:
		for k in d.keys():
			if str(k).begins_with(c):
				d.erase(k)


static func mesh(c: String, p := {}) -> Mesh:
	c = vrai(c)
	var cle := c + ("" if p.is_empty() else JSON.stringify(reglages(c, p)))
	if not _cache.has(cle):
		_cache[cle] = _faire(c, p)
	return _cache[cle]


static func materiau(c: String) -> Material:
	c = vrai(c)
	if c.begins_with(MesModeles.PREFIXE):
		return null if MesModeles.maillage_porte_ses_matieres(c) else Kits.materiau()
	if c.begins_with("nature:"):
		return Nature.materiau("buisson" if c.contains("Bush") else c.get_slice("@", 1) if c.contains("@") else "")
	return Formes.materiau() if vegetal(c) else Kits.materiau()


static func vegetal(c: String) -> bool:
	var t := c.trim_prefix("forme:")
	return c.begins_with("forme:") and (t in VEGETAL or t.begins_with("champ") or t.begins_with("filon"))


## Un escalier : [longueur, hauteur, largeur] à l'échelle 1 ; il part de l'origine et monte vers -z. [] pour le reste.
static func montee(c: String, p := {}) -> Array:
	var F := fiche(c)
	if not F.has("escalier"):
		return []
	var r := reglages(c, p)
	return [float(r.get("long", F.escalier[0])), float(r.get("haut", F.escalier[1])), float(r.get("larg", 1.66))]


## Encombrement du modèle, à l'échelle 1.
static func boite(c: String, p := {}) -> AABB:
	var cle := c + ("" if p.is_empty() else JSON.stringify(reglages(c, p)))
	if not _boites.has(cle):
		var m := mesh(c, p)
		_boites[cle] = m.get_aabb() if m and m.get_surface_count() > 0 else AABB(Vector3(-0.3, 0, -0.3), Vector3(0.6, 0.6, 0.6))
	return _boites[cle]


static func _faire(c: String, p: Dictionary) -> Mesh:
	var nom := c.get_slice(":", 1)
	match c.get_slice(":", 0):
		"kit":
			return Kits.maillage(nom, {Kits.VIGNE: Color(0.32, 0.45, 0.17)} if nom.contains("Vine") else {}) if Kits.existe(nom) else null
		"nature":
			return Foret.souche() if nom == "souche" else (Nature.maillage(nom) if Nature.existe(nom) else null)
		"forme":
			if nom.begins_with("filon_"):               # la roche, et le minerai par-dessus
				var st := SurfaceTool.new()
				st.append_from(Formes.mesh("filon_vide"), 0, Transform3D())
				st.append_from(Formes.mesh(nom), 0, Transform3D())
				return st.commit()
			return Formes.mesh(nom) if vegetal(c) else Kits.habille(Formes.mesh(nom), nom)
		"compo":
			return _compo(nom, reglages(c, p))
		"perso":
			return MesModeles.maillage(nom)
	return null


## La lucarne du kit, allongée vers l'arrière et taillée à la pente du toit. Origine : au milieu de son seuil, sur le toit ; elle
## regarde vers +z, le bas de la pente.
static func _lucarne(a: Kits.Assemblage, pente: float, teinte: Color) -> void:
	const FOND := 0.5                   # derrière, la pièce est taillée en biais : on prend une tranche entière, et on la répète
	const PAS := 0.6
	var t := {Kits.TUILES: teinte}
	var b := Kits.Assemblage.new()
	b.piece("Roof_Dormer_RoundTile", Transform3D(), t)
	b.tailler([Vector4(-1, 0, 0, -FOND)])
	var tranche := Kits.Assemblage.new()
	tranche.piece("Roof_Dormer_RoundTile", Transform3D(), t)
	tranche.tailler([Vector4(-1, 0, 0, -FOND), Vector4(1, 0, 0, FOND + PAS + 0.08)])
	var fin := 1.62 - 2.7 / tan(pente)
	for k in range(1, clampi(ceili((FOND - fin) / PAS), 0, 14) + 1):
		b.forme(tranche.en_forme(), Transform3D(Basis(), Vector3(-PAS * k, 0, 0)))
	for sg in [-1.0, 1.0]:                             # les joues
		var z: float = 0.715 * sg
		FormesMurs._face(b, [Vector3(fin, 1.5, z), Vector3(1.5, 1.5, z), Vector3(1.5, -1.0, z), Vector3(fin, -1.0, z)], Vector3(0, 0, sg), Vector3.RIGHT, Vector3.DOWN, Kits.ENDUIT, Color.WHITE)
	var r := Kits.Assemblage.new()
	r.forme(b.en_forme(), Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(0, -0.07, -1.62)))
	r.tailler([Vector4(0, -cos(pente), -sin(pente), 0.12)])
	a.forme(r.en_forme())


## Un dessin de FormesCapitale, fait autour de l'origine.
static func _capitale(dessin: Callable) -> Mesh:
	var garde := FormesCapitale._kit
	FormesCapitale._kit = Kits.Assemblage.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var plat := Plat.new()
	plat.niveau_eau = -1.9
	dessin.call(st, plat)
	st.generate_normals()
	FormesCapitale._kit.forme(Kits.habiller(st.commit_to_arrays()))
	var res := FormesCapitale._kit.maillage()
	FormesCapitale._kit = garde
	return res


static func _ensemble(l: Array) -> Mesh:
	var a := Kits.Assemblage.new()
	for e in l:
		a.piece(e[0], Transform3D(Basis(Vector3.UP, e[4]).scaled(Vector3.ONE * float(e[5])), Vector3(e[1], e[2], e[3])))
	return a.maillage()


static func _compo(nom: String, p: Dictionary) -> Mesh:
	var a := Kits.Assemblage.new()
	match nom:
		"etal_marchande":
			return HabitVille.etal()
		"etal_1", "etal_2", "etal_3", "etal_4":
			return _ensemble(DecorVille.ETALS[int(nom[5]) - 1])
		"cour_1", "cour_3", "cour_4":
			return _ensemble(DecorVille.COURS[int(nom[5]) - 1].l)
		"clocher":
			return _capitale(func(st, m): FormesCapitale._clocher(st, {"x": 0, "z": 0, "cote": p.cote, "haut": p.haut}, m))
		"puits":
			return _capitale(func(st, m): FormesCapitale._puits(st, {"x": 0, "z": 0}, m))
		"pont":
			return _capitale(func(st, m): FormesCapitale._pont(st, {"x": 0, "z": 0, "long": p.long, "larg": p.larg, "y0": 0.0, "fleche": p.fleche}, m))
		"pont_bois":
			# le tablier va d'un bout à l'autre selon x, bombé comme le pont de pierre ; pieux enfoncés dans l'eau
			var nb := maxi(4, roundi(p.long / 0.3))
			var y := func(x: float) -> float: return p.fleche * (1.0 - pow(x / (p.long * 0.5), 2.0))
			for k in nb:
				var x: float = -p.long * 0.5 + (k + 0.5) * p.long / nb
				a.poutre(Vector3(p.long / nb - 0.02, 0.08, p.larg + 0.1 * (k % 3) * 0.5), Transform3D(Basis(Vector3.BACK, atan2(y.call(x + 0.1) - y.call(x - 0.1), 0.2)), Vector3(x, y.call(x) - 0.03, 0)), k % 5 == 2, Color(1.05, 1.02, 0.98).darkened(0.05 * ((k * 7) % 4)), 0.13 * k)
			var travees := maxi(2, roundi(p.long / 2.6))
			for sg in [-1.0, 1.0]:
				var z: float = sg * (p.larg * 0.5 - 0.08)
				for k in travees + 1:
					var x: float = lerpf(-p.long * 0.5 + 0.15, p.long * 0.5 - 0.15, float(k) / travees)
					var h: float = 1.05 if p.rampe > 0.5 else 0.05
					var bas: float = 1.2 if k in [0, travees] else p.pieux
					a.poutre(Vector3(0.18, h + bas, 0.18), Transform3D(Basis(), Vector3(x, y.call(x) + (h - bas) * 0.5, z + sg * 0.09)), true, Color.WHITE, 0.2 * k)
					if k < travees:
						var x1: float = lerpf(-p.long * 0.5 + 0.15, p.long * 0.5 - 0.15, float(k + 1) / travees)
						var b := Basis(Vector3.BACK, atan2(y.call(x1) - y.call(x), x1 - x))
						var m := Vector3((x + x1) * 0.5, (y.call(x) + y.call(x1)) * 0.5, 0)
						var L := Vector2(x1 - x, y.call(x1) - y.call(x)).length()
						a.poutre(Vector3(L + 0.05, 0.22, 0.14), Transform3D(b, m + Vector3(0, -0.2, z)), true)
						if p.rampe > 0.5:
							a.poutre(Vector3(L + 0.05, 0.1, 0.12), Transform3D(b, m + Vector3(0, 0.98, z + sg * 0.09)))
							a.poutre(Vector3(L + 0.05, 0.07, 0.07), Transform3D(b, m + Vector3(0, 0.5, z + sg * 0.09)))
		"tour":
			FormesMurs.tour(a, Vector2.ZERO, p.r, -1.4, p.haut, int(p.cotes), p.toit > 0.5, p.creneaux > 0.5, [], Kits.APPAREIL, FormesMurs.PIERRE)
		"pilier":
			FormesMurs.pilier(a, Vector2.ZERO, 0.0, p.l, -0.4, p.haut, Kits.APPAREIL, FormesMurs.PIERRE, p.boule > 0.5)
		"lucarne":
			_lucarne(a, deg_to_rad(p.pente), HabitVille.TOITS[clampi(int(p.teinte), 0, HabitVille.TOITS.size() - 1)])
		"escalier_kit":
			a.piece("Stair_Interior_Simple", Transform3D())
			a.piece("Stair_Interior_Rails", Transform3D())
		"escalier_court", "escalier_meunier":
			HabitVille.escalier(a, Transform3D(), p.long, p.haut, p.larg, p.rampe > 0.5)
		"echelle":
			for x in [-0.27, 0.27]:
				a.poutre(Vector3(0.07, p.haut, 0.07), Transform3D(Basis(), Vector3(x, p.haut * 0.5, 0.05)))
			for k in int(p.haut / 0.3):
				a.poutre(Vector3(0.5, 0.045, 0.045), Transform3D(Basis(), Vector3(0, 0.25 + 0.3 * k, 0.05)), false, Color.WHITE, 0.17 * k)
		"dalle":
			a.boite(Vector3(p.larg, p.haut + 0.3, p.long), Transform3D(Basis(), Vector3(0, p.haut * 0.5 - 0.15, 0)), MATIERES_SOL[clampi(int(p.matiere), 0, 5)], Color(1.05, 1.02, 0.98))
		"escalier_rempart", "escalier_pierre":
			# il monte vers +z ; plein dessous, un garde-corps du côté du vide
			var nb := maxi(2, roundi(p.long / (0.5 if nom == "escalier_rempart" else 0.32)))
			for k in nb:
				var y: float = p.haut * float(k + 1) / nb
				a.boite(Vector3(p.larg, y + 0.8, p.long / nb + 0.005), Transform3D(Basis(), Vector3(0, y * 0.5 - 0.4, -p.long * 0.5 + (k + 0.5) * p.long / nb)), Kits.APPAREIL, FormesMurs.PIERRE * (1.0 if k % 2 else 0.95))
			if nom == "escalier_rempart":
				var libre := [-1.0, 1.0] if is_zero_approx(p.cote) else [-signf(p.cote)]
				for sg in libre:
					for k in range(2, nb, 3):
						var y: float = p.haut * float(k + 1) / nb
						a.boite(Vector3(0.18, 0.9, 0.18), Transform3D(Basis(), Vector3(sg * (p.larg * 0.5 - 0.1), y + 0.45, -p.long * 0.5 + (k + 0.5) * p.long / nb)), Kits.PIERRE_TAILLEE, FormesMurs.CHAINE)
				if p.palier > 0.5:
					var L := 2.9
					var W: float = p.larg + 0.9
					var c := Vector3(p.cote * 0.45, 0, p.long * 0.5 + L * 0.5)
					a.boite(Vector3(W, p.haut + 0.8, L), Transform3D(Basis(), c + Vector3(0, p.haut * 0.5 - 0.4, 0)), Kits.APPAREIL, FormesMurs.PIERRE)
					a.boite(Vector3(W, 0.9, 0.22), Transform3D(Basis(), c + Vector3(0, p.haut + 0.45, L * 0.5 - 0.11)), Kits.APPAREIL, FormesMurs.PIERRE)
					for sg in libre:
						a.boite(Vector3(0.22, 0.9, L), Transform3D(Basis(), c + Vector3(sg * (W * 0.5 - 0.11), p.haut + 0.45, 0)), Kits.APPAREIL, FormesMurs.PIERRE)
	return a.maillage()
