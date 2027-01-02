class_name HabitVille
extends RefCounted
## L'habit des bâtiments de la ville : les mêmes modules que partout (murs, portes, toits… de construction.json), dessinés
## avec les pièces du Medieval Village MegaKit de Quaternius. Rien ne change pour les règles : portes, serrures, étages,
## parcelles et plans restent ceux du jeu. Un module que le kit ne prévoit pas (rondins, comptoir, biais d'un toit…) garde
## sa forme d'avant et reçoit les matières du kit (Kits.habiller).
##
## Repère d'un mur : le long de x, z = +1 vers la rue. Le nu extérieur est sur le bord de la case, l'épaisseur vers l'intérieur.

const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
## Enduits des façades (multiplient la matière du kit, déjà beige) : chaque maison garde le sien.
const ENDUITS := [Color(1.12, 1.1, 1.06), Color(1.2, 1.08, 0.86), Color(1.16, 0.96, 0.84), Color(1.0, 1.02, 0.98), Color(1.26, 1.22, 1.14), Color(1.06, 1.02, 1.1)]
const TOITS := [Color(1.0, 1.0, 1.0), Color(0.82, 0.86, 0.92), Color(0.9, 0.74, 0.7), Color(1.06, 1.12, 1.05), Color(0.7, 0.68, 0.74)]
const VOLETS := [Color(0.9, 0.88, 0.85), Color(0.5, 0.88, 0.78), Color(0.55, 0.85, 1.3), Color(0.95, 0.5, 0.45), Color(0.62, 0.6, 0.6), Color(0.5, 0.75, 0.62)]
## Le bois de charpente, du plus frais au plus vieux.
const CHARPENTES := [Color(0.9, 0.86, 0.82), Color(0.72, 0.7, 0.7), Color(0.6, 0.56, 0.54), Color(0.84, 0.76, 0.66)]

## Le toit est posé un peu plus haut que le nu du mur : la sablière du kit dépasse de 12 cm.
const RELEVE := 0.17
const FER := Color(0.74, 0.7, 0.68)

static var _bois := Color.WHITE       # la charpente du bâtiment en cours
static var _formes := {}           # forme du module -> [sommets, normales, dépliage, couleurs, triangles]


static func pour(s: Dictionary) -> bool:
	return Kits.disponible() and s.has("modules") and int(s.get("id", 0)) != 0 and Capitale.est_ville(s)


static func graine(s: Dictionary) -> int:
	if int(s.get("graine", 0)) != 0:
		return int(s.graine)              # mode créatif : la maison garde ses couleurs quand on la déplace
	return absi(hash(Vector2i(roundi(float(s.x) * 10.0), roundi(float(s.z) * 10.0))))


## Le côté rue d'un mur : +1 si c'est le côté « c » de sa case, -1 si c'est l'autre, 0 entre deux pièces.
static func _dehors(m: Dictionary, cases: Dictionary) -> Vector2:
	var c := int(m.c)
	if c >= 4:
		var q: Vector2 = FormesBatiments.COIN[int(m.get("q", 0))]
		return -q.normalized()
	var d: Vector2i = DIRS[c]
	var a := Vector3i(int(m.i), int(m.j), int(m.n))
	var b := Vector3i(int(m.i) + d.x, int(m.j) + d.y, int(m.n))
	if cases.has(a) and cases.has(b):
		return Vector2.ZERO
	return Vector2(d) if cases.has(a) or not cases.has(b) else -Vector2(d)


## Les cases occupées d'un bâtiment, étage par étage.
static func cases_de(s: Dictionary) -> Dictionary:
	var r := {}
	for m in s.modules:
		if Batiments.def(m.t).get("place", "case") == "case" and Batiments.def(m.t).get("famille", "") != "toit":
			r[Vector3i(int(m.i), int(m.j), int(m.n))] = true
	return r


static func _pose_mur(s: Dictionary, m: Dictionary, dehors: Vector2) -> Transform3D:
	var k: float = float(Donnees.construction.reglages.case)
	var b := Batiments.bord_plan(int(m.i), int(m.j), int(m.c))
	var mil: Vector2 = (b[0] + b[1]) * 0.5
	var y := float(m.n) * float(Donnees.construction.reglages.etage)
	if Batiments.def(m.t).get("famille", "") == "pignon":
		y += float(Donnees.construction.reglages.etage)
	return Transform3D(Basis(Vector3.UP, atan2(dehors.x, dehors.y)), Vector3(mil.x - float(s.w) * k * 0.5, y, mil.y - float(s.d) * k * 0.5))


## Assemble des modules du bâtiment `s` ; `loin` : la version légère (vue de loin, ombres).
static func assembler(s: Dictionary, modules: Array, loin := false) -> ArrayMesh:
	var a := Kits.Assemblage.new()
	var cases := cases_de(s)
	var g := graine(s)
	_bois = CHARPENTES[(g / 17) % CHARPENTES.size()]
	var T := {Kits.ENDUIT: ENDUITS[g % ENDUITS.size()], Kits.BOIS: _bois}
	var toits := {}
	for m in s.modules:
		if Batiments.def(m.t).get("famille", "") == "toit":
			toits[Vector2i(int(m.i), int(m.j))] = (m.get("h", [0.0]) as Array).max()
	var angles := {}
	var ouverts := {}
	for m in modules:
		if str(Batiments.def(m.t).get("ouverture", "")) in ["fenetre", "vitrine"]:
			ouverts[[int(m.i), int(m.j), int(m.n), int(m.c)]] = true
	for m in modules:
		var dm := Batiments.def(m.t)
		var f: String = dm.get("famille", "")
		match f:
			"mur":
				var d := _dehors(m, cases)
				if d == Vector2.ZERO or not _mur(a, s, m, d, T, g, loin, ouverts):
					_ancien(a, s, m, loin)
				elif int(m.c) < 4 and str(m.t).begins_with("mur_"):
					_noter_angles(angles, m, d)
			"pignon":
				var d2 := _dehors_pignon(m, s)
				_pignon(a, _pose_mur(s, m, d2), m, d2, T, loin)
			"toit":
				_toit(a, Transform3D(Basis(), Vector3(0, RELEVE, 0)) * FormesBatiments.transformation(s, m), m, g, loin, _faite(m, toits))
			"sol":
				if not loin:
					_sol(a, s, m)
			"vide":
				pass
			_:
				if loin:
					pass
				elif m.t == "escalier":
					# un escalier court dans le style du kit, et un sol sous les marches
					escalier(a, FormesBatiments.transformation(s, m) * Transform3D(Basis(), Vector3(0, 0, 2.0)), Batiments.LONG_ESCALIER, 3.0, 1.6, true, _bois)
					if not s.modules.any(func(x): return int(x.i) == int(m.i) and int(x.j) == int(m.j) and int(x.n) == int(m.n) and Batiments.def(x.t).get("famille", "") == "sol"):
						_sol(a, s, {"t": _sol_voisin(s, int(m.n)), "i": m.i, "j": m.j, "n": m.n})
				else:
					_ancien(a, s, m, loin)
	if not loin:
		for cle in angles:
			_angle(a, s, cle, angles[cle])
	var atre := Atres.de(s)
	if modules.any(func(m): return Batiments.def(m.t).get("famille", "") == "toit"):
		_cheminee(a, s, g, toits)
		if not atre.is_empty() and not loin:
			_conduit_couche(a, atre, true)
	elif not atre.is_empty() and not loin and not modules.is_empty():
		var n := int(modules[0].n)
		if n < int(atre.niveaux):
			var P := _pose_atre(atre, float(n) * float(Donnees.construction.reglages.etage))
			if n == 0:
				a.forme(Kits.habiller(Formes.mesh("cheminee").surface_get_arrays(0)), P)
			elif n < int(atre.niveaux) - 1:
				a.forme(Kits.habiller(Formes.mesh("conduit").surface_get_arrays(0)), P)
			else:
				_conduit_couche(a, atre, false)
	return a.maillage()


## Le soubassement de pierre, sous le sol fini.
static func fondation(s: Dictionary, profondeur: float) -> ArrayMesh:
	var a := Kits.Assemblage.new()
	a.forme(Kits.habiller(FormesBatiments._fondation(s, profondeur).commit_to_arrays()))
	return a.maillage()


static func _ancien(a: Kits.Assemblage, s: Dictionary, m: Dictionary, loin: bool) -> void:
	FormesBatiments._simple = loin
	var cle := FormesBatiments._cle(m)
	if not _formes.has(cle):
		_formes[cle] = Kits.habiller(FormesBatiments.en_memoire(m).tableaux)
	FormesBatiments._simple = false
	a.forme(_formes[cle], FormesBatiments.transformation(s, m))


# ================================================================ murs
static func _echanges(t: String, etage: bool) -> Dictionary:
	match FormesBatiments.matiere(t):
		"brique": return {Kits.MOELLONS: Kits.BRIQUE}
		"pierre_taille": return {Kits.MOELLONS: Kits.APPAREIL}
		"bois": return {Kits.MOELLONS: Kits.PLANCHES}
		"colombage": return {Kits.APPAREIL: Kits.ENDUIT, Kits.PIERRE_TAILLEE: Kits.ENDUIT} if etage else {}
	return {}


static func _mur(a: Kits.Assemblage, s: Dictionary, m: Dictionary, d: Vector2, T: Dictionary, g: int, loin: bool, ouverts: Dictionary) -> bool:
	if not du_kit(m.t) and not m.has("kit"):
		return false
	var p := _pose_mur(s, m, d)
	if int(m.c) >= 4:
		p = p * Transform3D(Basis().scaled(Vector3(sqrt(2.0), 1, 1)), Vector3.ZERO)
	panneau(a, p, m, T, g, loin, _voisin_ouvert(m, ouverts))
	return true


## Le kit a-t-il un panneau pour ce mur ?
static func du_kit(t: String) -> bool:
	return t.begins_with("mur_") and FormesBatiments.matiere(t) in ["colombage", "brique", "pierre", "pierre_taille", "bois"] and not FormesBatiments.ouverture(t) in ["baie", "comptoir"]


## Un panneau de 2 m posé en `p` (le long de x, la rue vers +z). m : {t, i, j, n, c}. serre : son voisin a une ouverture.
static func panneau(a: Kits.Assemblage, p: Transform3D, m: Dictionary, T: Dictionary, g: int, loin := false, serre := false, vigne := true) -> void:
	var mat := FormesBatiments.matiere(m.t)
	var o := FormesBatiments.ouverture(m.t)
	var etage := int(m.n) > 0
	var x := _echanges(m.t, etage)
	var teintes := T.duplicate()
	if mat == "bois":
		teintes[Kits.MOELLONS] = Color(1.25, 1.15, 1.05)
	elif mat == "pierre_taille":
		teintes[Kits.MOELLONS] = Color(1.16, 1.12, 1.05)
	if loin:
		_mur_loin(a, p, mat, o, teintes, x, etage)
		return
	if m.has("kit"):                                   # une forme choisie dans le mode créatif
		var q := PanneauxKit.lire(str(m.kit))
		if not q.is_empty():
			PanneauxKit.dessiner(a, p, m.t, q, etage, T, g, serre)
			return
	var corps := "Wall_Plaster_" if mat == "colombage" else "Wall_UnevenBrick_"
	var v := posmod(g / 7 + int(m.i) * 3 + int(m.j) * 5 + int(m.c), 3)
	var rond := (g / 11) % 4 == 0 and mat != "bois"           # une maison sur quatre a des ouvertures en plein cintre
	match o:
		"":
			if vigne and int(m.c) < 4 and mat != "bois":
				_vigne(a, p, m, g)
			if mat != "colombage":
				a.piece("Wall_UnevenBrick_Straight", p, teintes, x)
			elif etage:
				a.piece(["Wall_Plaster_Straight", "Wall_Plaster_Straight_L", "Wall_Plaster_Straight_R"][v], p, teintes, x)
			else:
				a.piece(["Wall_Plaster_Straight_Base", "Wall_Plaster_Straight_L", "Wall_Plaster_Straight_R"][v], p, teintes, x)
		"porte":
			a.piece(corps + ("Door_Round" if rond else "Door_Flat"), p, teintes, x)
			a.piece("DoorFrame_Round_WoodDark" if rond else "DoorFrame_Flat_WoodDark", p, teintes)
		"fenetre", "vitrine":
			# les volets débordent sur le mur d'à côté : seulement s'il est plein
			if o == "fenetre" and serre and int(m.c) < 4 and not rond and g % 3 == 0:
				a.piece(corps + "Window_Thin_Round", p, teintes, x)
				a.piece("Window_Thin_Round1", p, teintes)
			elif rond:
				a.piece(corps + "Window_Wide_Round", p, teintes, x)
				a.piece("Window_Wide_Round1", p, teintes)
				if not serre and o == "fenetre":
					a.piece("WindowShutters_Wide_Round_Open", p * Transform3D(Basis().scaled(Vector3(0.82, 1, 1)), Vector3.ZERO), {Kits.BOIS: VOLETS[(g / 5) % VOLETS.size()]})
			else:
				a.piece("Wall_Plaster_Window_Wide_Flat2" if mat == "colombage" and etage else corps + "Window_Wide_Flat", p, teintes, x)
				a.piece("Window_Wide_Flat1", p, teintes)
				if not serre and o == "fenetre":
					a.piece("WindowShutters_Wide_Flat_Open", p * Transform3D(Basis().scaled(Vector3(0.8, 1, 1)), Vector3.ZERO), {Kits.BOIS: VOLETS[(g / 5) % VOLETS.size()]})
			if o == "vitrine":
				a.piece("Window_Roof_Wide", p * Transform3D(Basis().scaled(Vector3(1.25, 1, 1)), Vector3(-0.06, 0.14, 0.1)), {Kits.BOIS: VOLETS[(g / 5) % VOLETS.size()]})
				a.poutre(Vector3(1.7, 0.06, 0.46), p * Transform3D(Basis(), Vector3(0, 0.98, 0.36)), false)


static func _voisin_ouvert(m: Dictionary, ouverts: Dictionary) -> bool:
	var t: Vector2i = Vector2i(1, 0) if int(m.c) in [0, 2] else Vector2i(0, 1)
	for sg in [-1, 1]:
		if ouverts.has([int(m.i) + t.x * sg, int(m.j) + t.y * sg, int(m.n), int(m.c)]):
			return true
	return false


## De loin : un pan, une poutre en haut, un rectangle sombre pour l'ouverture.
static func _mur_loin(a: Kits.Assemblage, p: Transform3D, mat: String, o: String, T: Dictionary, x: Dictionary, etage: bool) -> void:
	var r := func(x0: float, x1: float, y0: float, y1: float, z: float) -> Array:
		return [p * Vector3(x0, y1, z), p * Vector3(x1, y1, z), p * Vector3(x1, y0, z), p * Vector3(x0, y0, z)]
	var uv := func(x0: float, x1: float, y0: float, y1: float) -> Array:
		return [Vector2(x0, -y1) * 0.5, Vector2(x1, -y1) * 0.5, Vector2(x1, -y0) * 0.5, Vector2(x0, -y0) * 0.5]
	var couche: int = Kits.ENDUIT if mat == "colombage" else int(x.get(Kits.MOELLONS, Kits.MOELLONS))
	var c: Color = T.get(Kits.ENDUIT if mat == "colombage" else Kits.MOELLONS, Color.WHITE)
	a.quad(r.call(-1.0, 1.0, 0.0, 3.0, 0.0), uv.call(-1.0, 1.0, 0.0, 3.0), couche, c)
	var bois := func(x0: float, x1: float, y0: float, y1: float, z: float, sombre: bool) -> void:
		var h := 0.33 if sombre else 0.03
		a.quad(r.call(x0, x1, y0, y1, z), [Vector2(x0 * 0.5, h), Vector2(x1 * 0.5, h), Vector2(x1 * 0.5, h + 0.12), Vector2(x0 * 0.5, h + 0.12)], Kits.BOIS, _bois)
	bois.call(-1.0, 1.0, 2.85, 3.1, 0.06, false)
	if mat == "colombage":
		if not etage:
			a.quad(r.call(-1.0, 1.0, 0.0, 0.7, 0.02), uv.call(-1.0, 1.0, 0.0, 0.7), Kits.APPAREIL)
		bois.call(-1.0, 1.0, 0.66, 0.86, 0.05, false)
	match o:
		"porte": bois.call(-0.62, 0.62, 0.0, 2.2, 0.04, true)
		"fenetre", "vitrine":
			bois.call(-0.76, 0.76, 0.9, 2.45, 0.05, false)
			a.quad(r.call(-0.55, 0.55, 1.05, 2.3, 0.08), uv.call(0.0, 1.0, 0.0, 1.0), Kits.UNI, Color("2a2a30"))


static func _noter_angles(angles: Dictionary, m: Dictionary, d: Vector2) -> void:
	var b := Batiments.bord_plan(int(m.i), int(m.j), int(m.c))
	for q: Vector2 in b:
		var cle := Vector3i(roundi(q.x), int(m.n), roundi(q.y))
		if not angles.has(cle):
			angles[cle] = {"d": [], "mat": FormesBatiments.matiere(m.t)}
		if not d in angles[cle].d:
			angles[cle].d.append(d)


## Le poteau (ou les pierres d'angle) à la rencontre de deux façades.
static func _angle(a: Kits.Assemblage, s: Dictionary, cle: Vector3i, e: Dictionary) -> void:
	if e.d.size() != 2:
		return
	var k: float = float(Donnees.construction.reglages.case)
	var p := Vector3(cle.x - float(s.w) * k * 0.5, cle.y * 3.0, cle.z - float(s.d) * k * 0.5)
	var d: Vector2 = (e.d[0] as Vector2) + e.d[1]
	if e.mat in ["pierre", "pierre_taille", "brique"]:
		# harpe : une pierre longue d'un côté, puis de l'autre
		var teinte := Color(1.22, 1.18, 1.1)
		for n in 7:
			var h := 0.415
			var l := Vector3(0.52, h - 0.015, 0.34) if n % 2 == 0 else Vector3(0.34, h - 0.015, 0.52)
			var c := Vector3(p.x + d.x * (0.05 - l.x * 0.5), p.y + 0.01 + (n + 0.5) * h, p.z + d.y * (0.05 - l.z * 0.5))
			a.boite(l, Transform3D(Basis(), c), Kits.APPAREIL, teinte.darkened(0.06 * ((n * 3) % 4)), true)
	else:
		a.poutre(Vector3(0.24, 3.02, 0.24), Transform3D(Basis(), p + Vector3(-d.x * 0.04, 1.5, -d.y * 0.04)), false, _bois, 0.13 * (cle.x + cle.z))


# ================================================================ sols
## Le sol le plus courant de cet étage.
static func _sol_voisin(s: Dictionary, n: int) -> String:
	for m in s.modules:
		if int(m.n) == n and Batiments.def(m.t).get("famille", "") == "sol" and m.t != "trappe":
			return str(m.t)
	return "plancher"


static func _sol(a: Kits.Assemblage, s: Dictionary, m: Dictionary) -> void:
	if m.has("q"):
		_ancien(a, s, m, false)
		return
	var t := FormesBatiments.transformation(s, m)
	t.basis = Basis()
	var couche: int = {"plancher": Kits.PLANCHES, "sol_dalles": Kits.APPAREIL, "sol_paves": Kits.MOELLONS, "sol_terre": Kits.ENDUIT, "trappe": Kits.PLANCHES}.get(m.t, -1)
	if couche < 0 or m.t == "trappe":
		_ancien(a, s, m, false)
		return
	var teinte := Color(1.3, 1.5, 1.7) if couche == Kits.PLANCHES else (Color(0.62, 0.5, 0.38) if m.t == "sol_terre" else Color.WHITE)
	var h := 0.12 if m.t == "plancher" else 0.3
	a.pan([t * Vector3(-1, 0, -1), t * Vector3(1, 0, -1), t * Vector3(1, 0, 1), t * Vector3(-1, 0, 1)], Vector3.RIGHT, Vector3.BACK, couche, teinte)
	if m.t == "plancher" and int(m.n) > 0:
		a.pan([t * Vector3(1, -h, -1), t * Vector3(-1, -h, -1), t * Vector3(-1, -h, 1), t * Vector3(1, -h, 1)], Vector3.RIGHT, Vector3.BACK, couche, teinte.darkened(0.25))
		for z in [-0.66, 0.0, 0.66]:           # les solives du plafond
			a.poutre(Vector3(1.94, 0.14, 0.13), t * Transform3D(Basis(), Vector3(0, -h - 0.07, z)), true)
	for d in 4:                                # la tranche
		var b := Basis(Vector3.UP, d * PI * 0.5)
		var z1 := 1.0 if int(m.n) == 0 else 0.97          # à l'étage, elle reste derrière la façade
		a.pan([t * (b * Vector3(-1, 0, z1)), t * (b * Vector3(1, 0, z1)), t * (b * Vector3(1, -h, z1)), t * (b * Vector3(-1, -h, z1))], b * Vector3.RIGHT, Vector3.DOWN, couche, teinte.darkened(0.2))


# ================================================================ escaliers
## Un escalier de bois dans le style du kit, à la longueur et à la hauteur voulues : il part de l'origine et monte vers -z.
## Marches épaisses qui débordent, deux limons sombres, et une rampe à balustres de chaque côté.
static func escalier(a: Kits.Assemblage, t: Transform3D, long: float, haut: float, larg: float, rampe := true, bois := Color.WHITE) -> void:
	var nb := maxi(2, roundi(haut / clampf(0.216 * 4.35 / long * haut / 3.0, 0.2, 0.27)))
	var h := haut / nb
	var p := long / nb
	var sombre := bois * Color(0.78, 0.74, 0.72)
	for k in nb:
		a.poutre(Vector3(larg, 0.075, p + 0.07), t * Transform3D(Basis(), Vector3(0, h * (k + 1) - 0.0375, -p * (k + 0.5) + 0.03)), false, bois * (1.0 if k % 2 else 0.93), 0.23 * k)
	var ang := atan2(haut, long)
	var incline := Basis(Vector3.RIGHT, ang)
	var l := Vector2(long, haut).length()
	var bas := Vector3(0, -0.13 * cos(ang), 0.06)          # le limon passe sous le nez des marches
	for sg in [-1.0, 1.0]:
		var x: float = sg * (larg * 0.5 - 0.17)
		a.poutre(Vector3(0.11, 0.24, l - 0.1), t * Transform3D(incline, Vector3(x, haut * 0.5, -long * 0.5) + bas), true, sombre)
		if not rampe:
			continue
		var xr: float = sg * (larg * 0.5 - 0.055)
		for e in [[0.02, 1.08], [long - 0.09, haut + 0.94]]:           # les deux poteaux
			var pied := 0.0 if e[0] < 0.1 else haut - 0.12
			a.poutre(Vector3(0.12, e[1] - pied, 0.12), t * Transform3D(Basis(), Vector3(xr, (e[1] + pied) * 0.5, -e[0])), false, bois)
			a.poutre(Vector3(0.17, 0.05, 0.17), t * Transform3D(Basis(), Vector3(xr, e[1] + 0.02, -e[0])), false, bois)
		a.poutre(Vector3(0.09, 0.09, l - 0.12), t * Transform3D(incline, Vector3(xr, haut * 0.5 + 0.93, -long * 0.5 - 0.03)), false, bois)
		for k in range(1, nb - 1):
			var y := h * (k + 1)
			var haut_b := 0.93 + haut * (p * (k + 0.5)) / long - y
			a.poutre(Vector3(0.05, haut_b, 0.05), t * Transform3D(Basis(), Vector3(xr, y + haut_b * 0.5 - 0.02, -p * (k + 0.5))), false, bois)


# ================================================================ pignons et toits
static func _dehors_pignon(m: Dictionary, s: Dictionary) -> Vector2:
	var c := int(m.c)
	if c >= 4:
		return -(FormesBatiments.COIN[int(m.get("q", 0))] as Vector2).normalized()
	# un pignon est sur le bord du plan : dehors, c'est du côté sans toit
	var d: Vector2i = DIRS[c]
	for q in s.modules:
		if int(q.i) == int(m.i) + d.x and int(q.j) == int(m.j) + d.y and int(q.n) == int(m.n) and Batiments.def(q.t).get("famille", "") == "toit":
			return -Vector2(d)
	return Vector2(d)


## Le haut du mur sous la pente : panneau, sablière qui suit la pente, poinçon.
static func _pignon(a: Kits.Assemblage, p: Transform3D, m: Dictionary, d: Vector2, T: Dictionary, loin: bool) -> void:
	var mat := FormesBatiments.matiere(m.t)
	var h: Array = (m.get("h", [0.0, 0.0, 0.0]) as Array).map(func(v): return float(v) + RELEVE)
	# l'axe x du module, vu de dehors, peut être retourné
	var ax: Vector3 = p.basis * Vector3.RIGHT
	var ref := Vector3.RIGHT if int(m.c) in [0, 2] else Vector3.BACK
	if int(m.c) in [1, 3]:
		ref = Basis(Vector3.UP, -PI / 2.0) * Vector3.RIGHT
	if int(m.c) >= 4:
		ref = Basis(Vector3.UP, -PI / 4.0 if int(m.c) == 4 else PI / 4.0) * Vector3.RIGHT
	if ax.dot(ref) < 0.0:
		h.reverse()
	var demi := sqrt(2.0) if int(m.c) >= 4 else 1.0
	var couche: int = {"colombage": Kits.ENDUIT, "brique": Kits.BRIQUE, "pierre": Kits.MOELLONS, "pierre_taille": Kits.APPAREIL}.get(mat, Kits.PLANCHES)
	var teinte: Color = T[Kits.ENDUIT] if couche == Kits.ENDUIT else (Color(1.25, 1.15, 1.05) if couche == Kits.PLANCHES else (Color(1.16, 1.12, 1.05) if couche == Kits.APPAREIL else Color.WHITE))
	for k in 2:
		var x0 := (-1.0 + k) * demi
		var x1 := (0.0 + k) * demi
		var y0: float = h[k]
		var y1: float = h[k + 1]
		if y0 < 0.01 and y1 < 0.01:
			continue
		for z in ([0.0] if loin else [0.0, -0.22]):
			var q := [Vector3(x0, y0, z), Vector3(x1, y1, z), Vector3(x1, 0, z), Vector3(x0, 0, z)]
			if z < 0.0:
				q = [q[1], q[0], q[3], q[2]]
			a.quad(q.map(func(v): return p * v), q.map(func(v): return Vector2(v.x, -v.y) * 0.5), couche, teinte if z == 0.0 else (T[Kits.ENDUIT] as Color))
		if couche == Kits.ENDUIT:
			var long := Vector2(x1 - x0, y1 - y0).length()
			var ang := atan2(y1 - y0, x1 - x0)
			var mil := Vector3((x0 + x1) * 0.5, (y0 + y1) * 0.5 - 0.16, 0.02)
			if loin:
				continue
			a.poutre(Vector3(long + 0.04, 0.2, 0.14), p * Transform3D(Basis(Vector3.BACK, ang), mil), false, _bois, x0)
	if loin or couche != Kits.ENDUIT:
		return
	if maxf(h[0], maxf(h[1], h[2])) > 0.6:
		if h[1] > h[0] + 0.01 and h[1] > h[2] + 0.01:                 # le poinçon et ses deux liens
			a.poutre(Vector3(0.2, h[1] - 0.1, 0.13), p * Transform3D(Basis(), Vector3(0, (h[1] - 0.1) * 0.5, 0.02)), false, _bois)
			for sg in [-1.0, 1.0]:
				a.poutre(Vector3(0.95, 0.13, 0.1), p * Transform3D(Basis(Vector3.BACK, sg * 0.75), Vector3(sg * 0.38, maxf(h[1] - 1.0, 0.35), 0.03)), false, _bois)
		else:
			var bas_x := -demi if h[0] < h[2] else demi
			var hv: float = h[1]
			a.poutre(Vector3(0.16, hv, 0.12), p * Transform3D(Basis(), Vector3(0, hv * 0.5, 0.02)), false, _bois)
			if maxf(h[0], h[2]) > 1.6:
				a.poutre(Vector3(demi, 0.16, 0.12), p * Transform3D(Basis(), Vector3(-bas_x * 0.5, 0.95, 0.02)), false, _bois)
	a.poutre(Vector3(2.0 * demi, 0.2, 0.16), p * Transform3D(Basis(), Vector3(0, 0.2, 0.02)), false, _bois)


## Un pan de toit : du bord bas (z = +1) au bord haut (z = -1), comme FormesBatiments._toit.
## Le faîte est-il au bord haut de cette case ? Pas si le toit continue de monter sur la case d'à côté.
static func _faite(m: Dictionary, toits: Dictionary) -> bool:
	if int(m.get("c", 0)) >= 4:
		return true
	var d: Vector2i = DIRS[int(m.get("c", 0))]
	var h: Array = m.get("h", [0.0, 0.0, 0.0])
	var v := Vector2i(int(m.i) + d.x, int(m.j) + d.y)
	if not toits.has(v):
		return true
	return float(toits[v]) <= float(h[2]) + 0.01 and int(m.c) in [0, 1]        # une seule fois pour les deux versants


static func _toit(a: Kits.Assemblage, p: Transform3D, m: Dictionary, g: int, loin: bool, faite := true) -> void:
	if m.has("q") or m.has("r"):
		FormesBatiments._simple = loin
		var cle := FormesBatiments._cle(m)
		if not _formes.has(cle):
			_formes[cle] = Kits.habiller(FormesBatiments.en_memoire(m).tableaux)
		FormesBatiments._simple = false
		a.forme(_formes[cle], p)
		return
	var h: Array = m.get("h", [0.0, 0.0, 0.0])
	var b: Array = m.get("b", [0.0, 0.0])
	var coupe := int(m.get("e", 1)) == 0
	var genre := str(m.t).trim_prefix("toit_")
	var teinte: Color = TOITS[(g / 3) % TOITS.size()] if genre == "tuile" else Color.WHITE
	var cle2 := "%s %s %s %s %s %s %d %s" % [genre, h, b, coupe, loin, faite, (g / 3) % TOITS.size() if genre == "tuile" else 0, _bois.to_html()]
	if not _formes.has(cle2):
		var f := Kits.Assemblage.new()
		_pan_de_toit(f, genre, float(h[0]), float(h[1]), float(h[2]), float(b[0]), float(b[1]), coupe, teinte, loin, faite)
		_formes[cle2] = f.en_forme()
	a.forme(_formes[cle2], p)


static func _pan_de_toit(a: Kits.Assemblage, genre: String, h0: float, h1: float, h2: float, bg: float, bd: float, coupe: bool, teinte: Color, loin: bool, faite: bool) -> void:
	var gx := -1.0 - (bg if bg > 0.0 else 0.0)
	var dx := 1.0 + (bd if bd > 0.0 else 0.0)
	var egout: bool = h0 <= 0.001 and h1 > h0 and not coupe
	var ep := 0.3 if genre == "chaume" else 0.1
	for k in 2:
		var z0 := 1.0 - k
		var z1 := -float(k)
		var y0: float = [h0, h1][k]
		var y1: float = [h1, h2][k]
		var haut_en_bas := y1 < y0 - 0.001              # l'autre versant d'une case de faîtage
		if haut_en_bas:
			var t := z0
			z0 = z1
			z1 = t
			t = y0
			y0 = y1
			y1 = t
		if (egout and k == 0) or (haut_en_bas and y0 <= 0.001 and not coupe):
			var pente := (y1 - y0) / absf(z0 - z1)
			z0 += 0.42 * signf(z0 - z1)
			y0 -= 0.42 * pente
		var bas := Vector3(0, y0, z0)
		var mont := Vector3(0, y1 - y0, z1 - z0)
		var long := mont.length()
		mont /= long
		# x va vers la droite quand on regarde le toit depuis l'égout
		var dr := Vector3.RIGHT if z0 > z1 else Vector3.LEFT
		var nor := dr.cross(mont) if z0 > z1 else mont.cross(Vector3.RIGHT)
		if nor.y < 0.0:
			nor = -nor
		var x0 := gx if z0 > z1 else -dx
		var x1 := dx if z0 > z1 else -gx
		var pt := func(x: float, l: float, n: float) -> Vector3: return bas + dr * x + mont * l + nor * n
		if loin:
			var cu := {"tuile": Kits.TUILES, "chaume": Kits.CHAUME}.get(genre, Kits.PLANCHES) as int
			var q := [pt.call(x0, long + ep * 0.9, ep), pt.call(x1, long + ep * 0.9, ep), pt.call(x1, 0.0, ep), pt.call(x0, 0.0, ep)]
			var uv := [Vector2(x0, -long), Vector2(x1, -long), Vector2(x1, 0), Vector2(x0, 0)]
			if cu == Kits.TUILES:
				uv = uv.map(func(v): return Vector2(v.x * 2.5 / 6.0, 0.39 + v.y * 0.4))
			elif cu == Kits.PLANCHES:
				uv = uv.map(func(v): return Vector2(v.y, v.x) * 0.5)
			else:
				uv = uv.map(func(v): return v * Vector2(0.5, 0.62))
			a.quad(q, uv, cu, teinte if genre == "tuile" else (Color(1.0, 0.93, 0.82) if cu == Kits.CHAUME else _bardeau(2)))
			continue
		match genre:
			"tuile": _tuiles(a, pt, x0, x1, long, teinte)
			"chaume": _chaume(a, pt, x0, x1, long, egout and k == 0)
			_: _bardeaux(a, pt, x0, x1, long)
		# la volige, vue de dessous, et ses chevrons
		a.quad([pt.call(x1, long, 0.0), pt.call(x0, long, 0.0), pt.call(x0, 0.0, 0.0), pt.call(x1, 0.0, 0.0)],
			[Vector2(x1, -long) * 0.5, Vector2(x0, -long) * 0.5, Vector2(x0, 0), Vector2(x1, 0)], Kits.PLANCHES, Color(1.15, 1.05, 0.95))
		var base_x := Basis(dr, nor, dr.cross(nor))
		for q in 3:
			a.poutre(Vector3(0.1, 0.12, long), Transform3D(base_x, pt.call(-0.67 + 0.67 * q, long * 0.5, -0.07)), false)
		if egout and k == 0:
			a.poutre(Vector3(x1 - x0, 0.16, 0.07), Transform3D(Basis(dr, Vector3.UP, dr.cross(Vector3.UP)), pt.call((x0 + x1) * 0.5, -0.02, 0.0)), false)
		# les planches de rive, au pignon
		for r in [[bg if z0 > z1 else bd, x0], [bd if z0 > z1 else bg, x1]]:
			if r[0] > 0.0:
				a.poutre(Vector3(0.09, 0.26, long + 0.06), Transform3D(base_x, pt.call(r[1], long * 0.5, 0.0)), false, _bois)
	# le faîtage
	var fh := maxf(h1, h2)
	var fz := 0.0 if h1 > h0 + 0.01 and h1 > h2 + 0.01 else (-1.0 if h2 >= h1 and h2 > h0 and faite else 9.0)
	if fz > 5.0:
		return
	if loin:
		return
	if genre == "tuile":
		_faitieres(a, Vector3(0, fh + 0.05, fz), gx, dx, teinte)
	elif genre == "chaume":
		for sg in [-1.0, 1.0]:                       # un bourrelet de paille à cheval sur le faîte
			var q := [Vector3(gx, fh + 0.5, fz), Vector3(dx, fh + 0.5, fz), Vector3(dx, fh + 0.02, fz + sg * 0.42), Vector3(gx, fh + 0.02, fz + sg * 0.42)]
			if sg < 0.0:
				q = [q[1], q[0], q[3], q[2]]
			a.quad(q, q.map(func(v): return Vector2(v.x * 0.5, 0.02 + (fh + 0.5 - v.y) * 0.45)), Kits.CHAUME, Color(1.02, 0.94, 0.82))
			a.quad([Vector3(gx if sg < 0.0 else dx, fh + 0.5, fz), Vector3(gx if sg < 0.0 else dx, fh + 0.02, fz - 0.42), Vector3(gx if sg < 0.0 else dx, fh + 0.02, fz + 0.42), Vector3(gx if sg < 0.0 else dx, fh + 0.5, fz)],
				[Vector2(0, 0), Vector2(0.2, 0.2), Vector2(0.4, 0.2), Vector2(0, 0)], Kits.CHAUME, Color(0.8, 0.74, 0.62))
	else:
		for sg in [-1.0, 1.0]:
			a.poutre(Vector3(dx - gx, 0.05, 0.3), Transform3D(Basis(Vector3.RIGHT, sg * 0.75), Vector3((gx + dx) * 0.5, fh + 0.12, fz + sg * 0.1)), true, _bardeau(1))


static func _bardeau(k: int) -> Color:
	return [Color(1.12, 1.4, 1.85), Color(0.95, 1.18, 1.5), Color(1.25, 1.55, 2.05), Color(1.1, 1.3, 1.6)][k % 4]


## Des tuiles rondes : chacune est une petite voûte, posée sur le rang du dessous.
static func _tuiles(a: Kits.Assemblage, pt: Callable, x0: float, x1: float, long: float, teinte: Color, rang := 0) -> void:
	var nx := maxi(1, roundi((x1 - x0) / 0.4))
	var nr := maxi(1, roundi(long / 0.62))
	var l := (x1 - x0) / nx
	var hr := long / nr
	var arc := [0.0, 0.22, 0.5, 0.78, 1.0]
	var bombe := arc.map(func(f): return sin(PI * f) * 0.1)
	for r in nr:
		for q in nx:
			var alea := ((r + rang) * 7 + q * 5 + roundi(long * 10.0)) % 12
			var cu := float(alea % 6)
			var cv := 0.14 + 0.25 * float(alea / 3 % 3)
			var c := teinte.darkened(0.05 * (((r + rang) * 3 + q * 2) % 4))
			var bas := []
			var haut := []
			for k in 5:
				var x := x0 + l * (q + float(arc[k]))
				bas.append(pt.call(x, r * hr - 0.03, 0.075 + bombe[k]))
				haut.append(pt.call(x, (r + 1) * hr, 0.02 + bombe[k] * 0.86))
			# une seule bande lissée : la voûte tourne doucement
			var base := a.v.size()
			var col := Kits.couleur(c, Kits.TUILES)
			for k in 5:
				var f: float = arc[k]
				var p0: Vector3 = bas[k]
				var tang: Vector3 = (bas[mini(k + 1, 4)] as Vector3) - bas[maxi(k - 1, 0)]
				var nn := ((haut[k] as Vector3) - p0).cross(tang).normalized()
				if nn.y < 0.0:
					nn = -nn
				for s in 2:
					a.v.append(haut[k] if s == 0 else p0)
					a.n.append(nn)
					a.u.append(Vector2((cu + 0.04 + f * 0.92) / 6.0, cv if s == 0 else cv + 0.25))
					a.c.append(col)
			for k in 4:
				var i0 := base + k * 2
				a.i.append_array([i0, i0 + 2, i0 + 1, i0 + 2, i0 + 3, i0 + 1])
			# le bout de la tuile, visible au-dessus du rang d'en dessous
			var som := Kits.couleur(c.darkened(0.3), Kits.TUILES)
			var b2 := a.v.size()
			for k in 5:
				var x2 := x0 + l * (q + float(arc[k]))
				var dev: Vector3 = (pt.call(0.0, 0.0, 0.0) as Vector3) - pt.call(0.0, 1.0, 0.0)
				for s in 2:
					a.v.append(bas[k] if s == 0 else pt.call(x2, r * hr - 0.03, 0.0))
					a.n.append(dev)
					a.u.append(Vector2((cu + float(arc[k])) / 6.0, cv + 0.02 + 0.04 * s))
					a.c.append(som)
			for k in 4:
				var j0 := b2 + k * 2
				a.i.append_array([j0, j0 + 2, j0 + 1, j0 + 2, j0 + 3, j0 + 1])


static func _bardeaux(a: Kits.Assemblage, pt: Callable, x0: float, x1: float, long: float, rang := 0) -> void:
	var nr := maxi(1, roundi(long / 0.38))
	var hr := long / nr
	for r in nr:
		var x := x0
		var k := 0
		while x < x1 - 0.01:
			var l: float = [0.27, 0.34, 0.22, 0.3, 0.25][(k * 2 + (r + rang) * 3) % 5]
			if x1 - x - l < 0.12:
				l = x1 - x
			var xa := x + 0.006
			var xb := x + l - 0.006
			var bas: float = r * hr - 0.02 - 0.03 * ((k * 3 + r + rang) % 3)
			var c := _bardeau(k * 3 + r + rang)
			var du := 0.31 * k + 0.17 * (r + rang)
			var A: Vector3 = pt.call(xa, bas, 0.085)
			var B: Vector3 = pt.call(xb, bas, 0.085)
			a.quad([pt.call(xa, (r + 1) * hr, 0.03), pt.call(xb, (r + 1) * hr, 0.03), B, A], [Vector2(du + 0.2, du), Vector2(du + 0.2, du + l * 0.5), Vector2(du, du + l * 0.5), Vector2(du, du)], Kits.PLANCHES, c)
			a.quad([A, B, pt.call(xb, bas, 0.02), pt.call(xa, bas, 0.02)], [Vector2(du, du), Vector2(du, du + l * 0.5), Vector2(du + 0.03, du + l * 0.5), Vector2(du + 0.03, du)], Kits.PLANCHES, c.darkened(0.35))
			x += l
			k += 1


static func _chaume(a: Kits.Assemblage, pt: Callable, x0: float, x1: float, long: float, egout: bool) -> void:
	var nr := maxi(1, roundi(long / 0.5))
	var hr := long / nr
	var c := Color(1.15, 1.08, 0.95)
	for r in nr:
		var y0 := r * hr
		var v0 := -y0 / 2.0
		var v1 := -(y0 + hr) / 2.0
		a.quad([pt.call(x0, y0 + hr, 0.24), pt.call(x1, y0 + hr, 0.24), pt.call(x1, y0, 0.32), pt.call(x0, y0, 0.32)], [Vector2(x0 * 0.5, v1), Vector2(x1 * 0.5, v1), Vector2(x1 * 0.5, v0), Vector2(x0 * 0.5, v0)], Kits.CHAUME, c.darkened(0.05 * (r % 2)))
		a.quad([pt.call(x0, y0, 0.32), pt.call(x1, y0, 0.32), pt.call(x1, y0, 0.0 if egout and r == 0 else 0.2), pt.call(x0, y0, 0.0 if egout and r == 0 else 0.2)], [Vector2(x0 * 0.5, 0.05), Vector2(x1 * 0.5, 0.05), Vector2(x1 * 0.5, 0.2), Vector2(x0 * 0.5, 0.2)], Kits.CHAUME, c.darkened(0.3))
	for x in [x0, x1]:
		a.quad([pt.call(x, long, 0.3), pt.call(x, 0.0, 0.32), pt.call(x, 0.0, 0.0), pt.call(x, long, 0.0)], [Vector2(0, 0.0), Vector2(long * 0.5, 0.0), Vector2(long * 0.5, 0.15), Vector2(0, 0.15)], Kits.CHAUME, c.darkened(0.2))


## Les tuiles du faîtage, à cheval sur les deux pans.
static func _faitieres(a: Kits.Assemblage, c: Vector3, gx: float, dx: float, teinte: Color) -> void:
	var n := maxi(1, roundi((dx - gx) / 0.55))
	var l := (dx - gx) / n
	for k in n:
		var xa := gx + k * l - 0.02
		var xb := gx + (k + 1) * l
		var col := Kits.couleur(teinte.darkened(0.06 * (k % 3)), Kits.TUILES)
		var base := a.v.size()
		for q in 7:
			var an := PI * (q / 6.0) * 1.1 - PI * 0.05
			var d := Vector3(0, sin(an), cos(an))
			for s in 2:
				var r := 0.215 if s == 0 else 0.18
				a.v.append(c + Vector3(xa if s == 0 else xb, 0, 0) + d * r)
				a.n.append(d)
				a.u.append(Vector2((k % 6 + 0.05 + 0.9 * q / 6.0) / 6.0, 0.39 - 0.22 * s))
				a.c.append(col)
		for q in 6:
			var j := base + q * 2
			a.i.append_array([j, j + 2, j + 1, j + 2, j + 3, j + 1])


## Le pied de la cheminée à la hauteur y : x le long du mur, z vers la pièce.
static func _pose_atre(t: Dictionary, y: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, atan2(t.d.x, t.d.y)), Vector3(t.o.x, y, t.o.y))


## Le conduit sous les combles : il quitte le mur et se couche vers la souche. `haut` : la part au-dessus des murs, rangée avec le
## toit (on la cache avec lui quand on est dans la maison) ; sinon celle du dernier étage.
static func _conduit_couche(a: Kits.Assemblage, t: Dictionary, haut: bool) -> void:
	var et: float = float(Donnees.construction.reglages.etage)
	var sol := (int(t.niveaux) - 1) * et
	var P := _pose_atre(t, 0.0)
	var q: Vector3 = P.affine_inverse() * Vector3(t.sortie.x, 0, t.sortie.y)
	var coude: float = float(t.ye) - (0.62 if int(t.niveaux) == 1 else 1.3)
	var fin: float = float(t.yf) - 0.35
	var rect := func(y: float) -> Array:
		var u := clampf((y - coude) / (fin - coude), 0.0, 1.0)
		var x := lerpf(0.0, q.x, u)
		var z := lerpf(Atres.PROFOND_C * 0.5, q.z, u)
		return [x - 0.40, x + 0.40, z - 0.21, z + 0.21]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := Color("8f8b82")
	if haut:
		Formes._prim(st, Formes._tronc(rect.call(t.ye), rect.call(fin), t.ye, fin), Transform3D(), c)
	else:
		if coude > sol + 0.01:
			Formes._prim(st, Formes._tronc(rect.call(sol), rect.call(coude), sol, coude), Transform3D(), c)
			Formes._prim(st, Formes._boite(Vector3(0.90, 0.16, 0.47)), Transform3D(Basis(), Vector3(0, sol + 0.08, 0.235)), Color("a19d93"), 0.02)
		Formes._prim(st, Formes._tronc(rect.call(coude), rect.call(t.ye), coude, t.ye), Transform3D(), c)
	st.generate_normals()
	a.forme(Kits.habiller(st.commit_to_arrays()), P)


## Une cheminée au faîte, vers un pignon (ni sur les halles, ni sur les granges, ni sur la chapelle).
static func _cheminee(a: Kits.Assemblage, s: Dictionary, g: int, toits: Dictionary) -> void:
	var c := _ou_cheminee(s, g, toits)
	if not c.is_empty():
		a.piece(c[0], c[1], {Kits.PIERRE_TAILLEE: Color(0.95, 0.92, 0.88)})


## [pièce, place] ou [].
static func _ou_cheminee(s: Dictionary, g: int, toits: Dictionary) -> Array:
	var L: Array = s.modules.filter(func(m): return Batiments.def(m.t).get("famille", "") == "toit" and not m.has("q") and not m.has("r"))
	if L.is_empty() or L.any(func(m): return m.t == "toit_chaume") or s.modules.any(func(m): return str(m.t).begins_with("portique")) or str(s.get("plan", "")).contains("chapelle"):
		return []
	var haut: float = toits.values().max()
	var atre := Atres.de(s)                     # au-dessus de son foyer
	if not atre.is_empty():
		var T := FormesBatiments.transformation(s, atre.toit)
		return ["Prop_Chimney" if (g / 5) % 2 == 0 else "Prop_Chimney2", Transform3D(T.basis * Basis(Vector3.UP, PI * 0.5).scaled(Vector3(0.78, 0.8, 0.78)), Vector3(atre.sortie.x, atre.yf - 1.25, atre.sortie.y))]
	var au_faite := L.filter(func(m): return absf(float(toits[Vector2i(int(m.i), int(m.j))]) - haut) < 0.01)
	if au_faite.is_empty():
		return []
	var m: Dictionary = au_faite[0 if g % 2 == 0 else -1]
	var h: Array = m.h
	var z := 0.0 if float(h[1]) > float(h[0]) + 0.01 and float(h[1]) > float(h[2]) + 0.01 else -1.0
	var p := FormesBatiments.transformation(s, m) * Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3(0.78, 0.8, 0.78)), Vector3(0.35 if g % 2 == 0 else -0.35, haut - 1.25, z + 0.42))
	return ["Prop_Chimney" if (g / 5) % 2 == 0 else "Prop_Chimney2", p]


## Là où sort la fumée, dans le repère du bâtiment ; Vector3.INF s'il n'a pas de cheminée.
static func sortie_cheminee(s: Dictionary) -> Vector3:
	var toits := {}
	for m in s.modules:
		if Batiments.def(m.t).get("famille", "") == "toit" and Batiments.bati(m):
			toits[Vector2i(int(m.i), int(m.j))] = (m.get("h", [0.0]) as Array).max()
	if toits.is_empty():
		return Vector3.INF
	var c := _ou_cheminee(s, graine(s), toits)
	if c.is_empty():
		return Vector3.INF
	var haut := Vector3.ZERO
	for v in Kits.piece(c[0]).v:
		if v.y > haut.y:
			haut.y = v.y
	return (c[1] as Transform3D) * haut


## De la vigne vierge sur une façade de la rue, une maison sur quatre.
static func _vigne(a: Kits.Assemblage, p: Transform3D, m: Dictionary, g: int) -> void:
	if (g / 19) % 4 != 0 or (g + int(m.i) * 3 + int(m.j) * 7 + int(m.c) * 5) % 5 > 1:
		return
	var v: String = ["Prop_Vine1", "Prop_Vine2", "Prop_Vine4"][(g + int(m.i)) % 3]
	a.piece(v, p * Transform3D(Basis().scaled(Vector3(1.15, 1.2, 1.0)), Vector3(0.0, 2.55, 0.1)), {Kits.VIGNE: [Color(0.3, 0.44, 0.16), Color(0.38, 0.46, 0.15), Color(0.26, 0.4, 0.2)][g % 3]})


# ================================================================ étal de la marchande
static func etal() -> Mesh:
	var a := Kits.Assemblage.new()
	for e in [["Stall_Empty", -0.95, 0, 0.35, 0, 1.0], ["Stall_Empty", 0.95, 0, 0.35, 0, 1.0], ["FarmCrate_Apple", -1.4, 0.86, 0.4, 0.05, 0.85], ["FarmCrate_Carrot", -0.6, 0.86, 0.4, -0.05, 0.85],
			["Vase_4", 0.5, 0.86, 0.45, 0, 0.9], ["Vase_2", 0.95, 0.86, 0.4, 0.4, 0.65], ["Bag", 1.45, 0.84, 0.4, 0.9, 0.5], ["Barrel_Apples", 2.2, 0, 0.35, 0.3, 0.9]]:
		a.piece(e[0], Transform3D(Basis(Vector3.UP, e[4]).scaled(Vector3.ONE * float(e[5])), Vector3(e[1], e[2], e[3])))
	return a.maillage()


# ================================================================ battants
## Le battant d'une porte de la ville, avec sa charnière à x = 0.
static func battant(s: Dictionary, m: Dictionary) -> Mesh:
	var g := graine(s)
	var q := PanneauxKit.lire(str(m.get("kit", "")))
	if not q.is_empty():
		var b := PanneauxKit.battant(q, g)
		if b.is_empty():
			return null
		var a := Kits.Assemblage.new()
		a.piece(b[0], Transform3D(Basis(), b[1] + Vector3(0.51, 0, 0)), {Kits.FERRONNERIE: FER})
		return a.maillage()
	var rond := (g / 11) % 4 == 0 and FormesBatiments.matiere(m.t) != "bois"
	var nom: String = ["Door_1", "Door_4", "Door_8"][(g / 13) % 3]
	return Kits.maillage(nom + ("_Round" if rond else "_Flat"), {Kits.FERRONNERIE: FER})
