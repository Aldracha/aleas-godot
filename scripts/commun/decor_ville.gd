class_name DecorVille
extends RefCounted
## Ce qui traîne dans les rues : tonneaux, caisses, sacs contre les façades, étals sous la halle du marché, charrettes et
## réserves de bois dans les cours. Calculé d'après la ville elle-même, de la même façon chez tout le monde ; les étals et les
## charrettes arrêtent le pas (obstacles), le reste est collé aux murs et ne gêne personne.
## Un groupe : {x, z, a (angle), sol (hauteur, ou NAN : le terrain), l : [[pièce, x, y, z, angle, échelle], …], b : [largeur, profondeur] s'il arrête}.
## Les pièces viennent des kits de Quaternius (Kits).

const FACADES := [
	[["Barrel", -0.2, 0, 0.42, 0.3, 1.0], ["Barrel", 0.55, 0, 0.44, 1.4, 0.9]],
	[["Barrel_Apples", 0.1, 0, 0.42, 0.8, 1.0], ["FarmCrate_Empty", 0.75, 0, 0.32, 0.12, 1.0]],
	[["Prop_Crate", -0.2, 0, 0.45, 0.06, 0.72], ["Prop_Crate", 0.6, 0, 0.42, 0.5, 0.56], ["Rope_1", -0.2, 0.8, 0.44, 0.0, 0.9]],
	[["Prop_Crate", 0.0, 0, 0.45, -0.08, 0.8], ["Bag", 0.68, 0, 0.36, 0.7, 0.85]],
	[["Bag", -0.25, 0, 0.36, 0.2, 0.95], ["Bag", 0.32, 0, 0.4, 1.9, 0.85]],
	[["Bench", 0.1, 0, 0.4, 0.0, 0.72]],
	[["Bucket_Wooden_1", -0.25, 0, 0.3, 0.4, 1.1], ["Vase_2", 0.35, 0, 0.42, 0.0, 0.95]],
	[["Vase_2", 0.0, 0, 0.42, 1.0, 1.1], ["Vase_4", 0.5, 0, 0.3, 0.0, 1.2], ["Vase_4", -0.45, 0, 0.32, 2.0, 1.0]],
	[["FarmCrate_Empty", 0.0, 0, 0.32, 0.05, 1.0], ["FarmCrate_Carrot", 0.02, 0.22, 0.32, -0.06, 1.0]],
]
## Un étal, de face : le dessus de sa table est à 84 cm.
const ETALS := [
	[["Stall_Empty", 0, 0, 0, 0, 1.0], ["FarmCrate_Apple", -0.45, 0.86, 0.05, 0.05, 0.85], ["FarmCrate_Carrot", 0.42, 0.86, 0.05, -0.04, 0.85], ["Barrel_Apples", 1.35, 0, 0.0, 0.4, 0.9]],
	[["Stall_Empty", 0, 0, 0, 0, 1.0], ["Vase_2", -0.5, 0.86, 0.05, 0.2, 0.7], ["Vase_4", 0.0, 0.86, 0.1, 0, 0.9], ["Vase_4", 0.28, 0.86, -0.1, 1, 0.75], ["Vase_2", 0.62, 0.86, 0.08, 1.2, 0.55], ["Prop_Crate", 1.35, 0, 0.0, 0.2, 0.6]],
	[["Stall_Empty", 0, 0, 0, 0, 1.0], ["Bag", -0.5, 0.84, 0.0, 0.5, 0.55], ["Bag", 0.0, 0.84, 0.05, 1.7, 0.5], ["FarmCrate_Empty", 0.55, 0.86, 0.05, 0.0, 0.8], ["Bag", 1.35, 0, 0.1, 0.0, 1.0]],
	[["Stall_Empty", 0, 0, 0, 0, 1.0], ["Rope_1", -0.55, 0.88, 0.05, 0.0, 0.8], ["Bucket_Wooden_1", -0.02, 0.84, 0.05, 0.4, 0.9], ["Bucket_Metal", 0.5, 0.84, 0.05, 0.9, 0.85], ["Barrel", 1.35, 0, 0.0, 0.0, 0.9]],
]
const COURS := [
	{"l": [["Prop_Wagon", 0, 0, 1.1, 0, 1.0], ["Bag", 0.1, 0.62, 1.3, 0.4, 0.9]], "b": [2.0, 3.6]},
	{"l": [["Barrel_Holder", 0, 0, 0, 0, 1.0], ["Barrel", 1.15, 0, 0.1, 0.2, 1.0]], "b": [1.5, 0.8]},
	{"l": [["Prop_Crate", 0, 0, 0, 0.1, 0.9], ["Prop_Crate", 0.95, 0, 0.1, -0.2, 0.8], ["Prop_Crate", 0.3, 0.96, 0.05, 0.4, 0.62]], "b": [2.0, 1.0]},
	{"l": [["Workbench", 0, 0, 0, 0, 1.0], ["Bucket_Wooden_1", 0.5, 0.86, 0, 0.3, 0.9], ["Prop_Crate", 1.6, 0, 0.1, 0.3, 0.6]], "b": [2.0, 1.0]},
]

static var _liste := []
static var _edition := ""


static func hasard(a: int, b: int, c: int) -> int:
	return absi(hash(Vector3i(a, b, c)))


## Tous les groupes de la ville en cours (vide sur une carte sans rues).
static func liste(monde: Monde) -> Array:
	var e := Donnees.edition_carte()
	if _edition != e:
		_edition = e
		_liste = _calculer(monde) if Donnees.capitale.has("voies") else []
	return _liste


static func _calculer(monde: Monde) -> Array:
	var bats := Capitale.batiments_ville(monde)
	var res := []
	for s in bats:
		var th := Batiments.theta(s)
		var c := Vector2(float(s.x), float(s.z))
		var g := hasard(roundi(c.x * 10.0), roundi(c.y * 10.0), 3)
		if str(s.plan) == "rue_halle":
			for k in 4:
				var sg := 1.0 if k % 2 == 0 else -1.0
				var q := c + Vector2(-3.4 + 6.6 * (k / 2), -1.55 * sg).rotated(-th)
				res.append({"x": q.x, "z": q.y, "a": th + (0.0 if sg > 0.0 else PI), "sol": float(s.base_y), "l": ETALS[k], "b": [1.8, 0.9]})
			continue
		if str(s.plan).contains("halle") or str(s.plan).contains("chapelle"):
			continue
		var porte := INF
		var pans := []
		for m in s.modules:
			if int(m.get("c", -1)) != 2 or int(m.n) != 0 or int(m.get("j", 0)) != int(s.d) - 1 or Batiments.def(m.t).get("famille", "") != "mur":
				continue
			var o := str(Batiments.def(m.t).get("ouverture", ""))
			var x := (float(m.i) + 0.5) * 2.0 - float(s.w)
			if o == "porte":
				porte = x
			elif o in ["", "fenetre"]:
				pans.append(x)
		for x in pans:
			var h := hasard(g, roundi(x * 2.0), 7)
			if h % 100 >= 46 or absf(x - porte) < 1.9:
				continue
			var ecart := 0.3 * signf(x - porte)
			var q := c + Vector2(x + ecart, float(s.d)).rotated(-th)
			if _libre(q + Vector2(0, 0.45).rotated(-th), bats, s, 0.7):
				res.append({"x": q.x, "z": q.y, "a": th, "sol": NAN, "l": FACADES[(h / 100) % FACADES.size()]})
	# les cours, derrière les maisons
	var n := 0
	for k in 900:
		var h := hasard(k, 17, 5)
		var q := Capitale.centre() + Vector2.from_angle(TAU * (h % 3600) / 3600.0) * (18.0 + (h / 3600) % 360 * 0.1)
		if n >= 12:
			break
		if not Capitale.dedans(q) or Capitale.dans_mur(q) or _voie_proche(q) < 2.6 or not _libre(q, bats, {}, 2.3) or res.any(func(r): return r.has("cour") and Vector2(r.x, r.z).distance_to(q) < 11.0):
			continue
		if Capitale.centre().distance_to(q) > float(Donnees.capitale.rayon) - 9.0 or _place_proche(q):
			continue
		var C: Dictionary = COURS[n % COURS.size()]
		res.append({"x": q.x, "z": q.y, "a": TAU * ((h / 7) % 100) / 100.0, "sol": NAN, "l": C.l, "b": C.b, "cour": true})
		n += 1
	return res


static func _libre(q: Vector2, bats: Array, sauf: Dictionary, marge: float) -> bool:
	for b in bats:
		if (sauf.is_empty() or int(b.id) != int(sauf.id)) and Batiments.distance(b, q.x, q.y) < marge:
			return false
	for m in Donnees.capitale.get("monuments", []):
		if Vector2(float(m.x), float(m.z)).distance_to(q) < float(m.get("cote", 2.0)) + 1.0:
			return false
	for p in Donnees.capitale.get("postes", []):
		if Vector2(float(p.x), float(p.z)).distance_to(q) < 3.0:
			return false
	for r in Capitale.rampes():
		if Geometry2D.get_closest_point_to_segment(q, Vector2(r.centre) - Vector2(r.axe) * float(r.long) * 0.5, Vector2(r.centre) + Vector2(r.axe) * float(r.long) * 0.5).distance_to(q) < marge + 1.6:
			return false
	for t in Donnees.capitale.get("clotures", []):
		if Geometry2D.get_closest_point_to_segment(q, Vector2(float(t.a[0]), float(t.a[1])), Vector2(float(t.b[0]), float(t.b[1]))).distance_to(q) < minf(marge, 2.0):
			return false
	return true


static func _voie_proche(q: Vector2) -> float:
	var d := INF
	for v in Donnees.capitale.voies:
		for k in v.points.size() - 1:
			var a := Vector2(float(v.points[k][0]), float(v.points[k][1]))
			var b := Vector2(float(v.points[k + 1][0]), float(v.points[k + 1][1]))
			d = minf(d, Geometry2D.get_closest_point_to_segment(q, a, b).distance_to(q) - float(v.largeur) * 0.5)
	return d


static func _place_proche(q: Vector2) -> bool:
	for p in Donnees.capitale.place:
		if Vector2(float(p[0]), float(p[1])).distance_to(q) < 4.0:
			return true
	return Geometry2D.is_point_in_polygon(q, Cadastre.poly(Donnees.capitale.place))


## Les côtés de ce qui arrête le pas, pour Batiments.murs_fixes.
static func obstacles(monde: Monde) -> Array:
	var segs := []
	for r in liste(monde):
		if not r.has("b"):
			continue
		var c := Vector2(r.x, r.z)
		var d := Vector2(float(r.b[0]), float(r.b[1])) * 0.5
		var p := [Vector2(-d.x, -d.y), Vector2(d.x, -d.y), Vector2(d.x, d.y), Vector2(-d.x, d.y)].map(func(v): return c + (v as Vector2).rotated(-float(r.a)))
		for k in 4:
			segs.append([p[k], p[(k + 1) % 4]])
	return segs
