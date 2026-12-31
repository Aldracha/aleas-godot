class_name FormesMaison
extends RefCounted
## Les murs de maison du mode créatif : on étire un mur, il se remplit de panneaux de 2 m du kit ; le dernier est coupé à la
## longueur et refermé. Fermé en boucle, le mur devient une maison : sol, étages, et un toit ou une terrasse (FormesToit).
##
## Un mur (Creation, g = « mur », style « maison_… ») a en plus : niveaux, mat_haut (matière des étages), pans {« côté:rang:étage » :
## fenetre, vitrine, comptoir, baie, porte, vide (pas de mur), garde (garde-corps)}, sol, graine, dy, trous [{n, p: 4 points}]
## (escaliers), portes_ouvertes ; dessus : toit (« » : ouvert, toit_tuile…, terrasse), pente, pignons [côtés] (absent : deux pans
## sur un rectangle, sinon un pan par mur), toit_max (hauteur où le toit est coupé), garde (bois, muret, creneaux, « »), sol_haut.
## Un étage à part est une autre maison posée dessus : sur (numéro de celle du dessous), y (altitude de son sol).
## Morceaux du kit : pans peut aussi valoir « kit:… » (PanneauxKit) ; avance {« côté:étage » : mètres}, un étage qui avance sur la
## rue (Encorbellement), et ceux du dessus avec lui ; dessous (« » arrondi, consoles) ; angle (« » selon le mur, bois, bois_large,
## pierre, pierre_large, aucun), angles {point: le sien}.

const P := 2.0                      # un panneau
const E := 3.0                      # un étage
const Z0 := -0.31                   # le mur va de l'intérieur (Z0) à la rue (Z1), de part et d'autre du tracé
const Z1 := 0.09


static func est(e: Dictionary) -> bool:
	return e.get("g", "mur") == "mur" and str(FormesMurs.style(e).genre) == "maison"


## Comment un côté de L mètres se remplit : [{u (début), l (longueur), sx (étiré), coupe (longueur gardée, ou 0)}].
## Un reste de moins de 35 cm s'étale sur les panneaux ; sinon le dernier panneau est coupé.
static func decouper(L: float) -> Array:
	var n := int(L / P + 0.001)
	var r := L - n * P
	var res := []
	if n == 0:
		return [{"u": 0.0, "l": L, "sx": 1.0, "coupe": L}] if L > 0.05 else []
	if r < 0.35 or r > P - 0.2:
		n += 1 if r > 0.35 else 0
		for k in n:
			res.append({"u": L * k / n, "l": L / n, "sx": L / (n * P), "coupe": 0.0})
		return res
	for k in n:
		res.append({"u": P * k, "l": P, "sx": 1.0, "coupe": 0.0})
	res.append({"u": P * n, "l": r, "sx": 1.0, "coupe": r})
	return res


## « 7 m : 3 panneaux + 1 m »
static func compte(L: float) -> String:
	var l := decouper(L)
	var reste := 0.0
	var n := 0
	for q in l:
		if q.coupe > 0.0:
			reste = q.coupe
		else:
			n += 1
	var t := "%.2f m" % L if fmod(L * 10.0, 1.0) > 0.05 else "%.1f m" % L
	if n > 0:
		t += " : %d panneau%s" % [n, "x" if n > 1 else ""]
		if reste > 0.0:
			t += " + %.1f m" % reste
	return t.replace(".", ",")


static func niveaux(e: Dictionary) -> int:
	return clampi(int(e.get("niveaux", 1)), 1, 5)


## Altitude du sol fini : au-dessus du point le plus haut du terrain ; `y` fixe la hauteur d'une cloison posée dans une maison.
static func base(e: Dictionary, monde: Monde) -> float:
	if e.has("y"):
		return float(e.y)
	var h := -INF
	var p := FormesMurs.points(e)
	for s in FormesMurs.nb_cotes(e):
		var a := p[s]
		var b := p[(s + 1) % p.size()]
		for k in 5:
			var q := a.lerp(b, k / 4.0)
			h = maxf(h, monde.hauteur(q.x, q.y))
	return h + 0.15 + float(e.get("dy", 0.0))


## Altitude du dessus des murs : le sol d'une terrasse ou d'un étage à part.
static func dessus(e: Dictionary, monde: Monde) -> float:
	return base(e, monde) + E * niveaux(e)


## De combien chaque côté avance à l'étage n : ce qu'on lui a donné, et tout ce qu'ont pris les étages d'en dessous.
static func avances(e: Dictionary, n: int) -> PackedFloat32Array:
	var r := PackedFloat32Array()
	r.resize(FormesMurs.nb_cotes(e))
	for k in e.get("avance", {}):
		var x: PackedStringArray = str(k).split(":")
		if int(x[0]) < r.size() and int(x[1]) <= n and (int(x[1]) > 0 or e.has("sur")):
			r[int(x[0])] += float(e.avance[k])
	return r


## Le contour de l'étage n : le tracé, et les côtés qui avancent. Autant de points que le tracé.
static func contour(e: Dictionary, n: int) -> PackedVector2Array:
	var p := FormesMurs.points(e)
	if not e.has("avance"):
		return p
	var d := avances(e, n)
	if not Array(d).any(func(x): return x > 0.001):
		return p
	var q := _decale(e, p, d)
	for s in d.size():                                    # le tracé est devenu trop petit pour ces avancées : on y renonce
		if (q[(s + 1) % q.size()] - q[s]).dot(p[(s + 1) % p.size()] - p[s]) <= 0.0:
			return p
	return q


static func _decale(e: Dictionary, p: PackedVector2Array, d: PackedFloat32Array) -> PackedVector2Array:
	var clos := FormesMurs.ferme(e)
	var sg := FormesMurs.sens(e)
	var q := PackedVector2Array()
	for k in p.size():
		var av := k > 0 or clos
		var ap := k < p.size() - 1 or clos
		q.append(coin_decale(p, k, d[(k - 1 + p.size()) % p.size()] if av else 0.0, d[k] if ap else 0.0, sg, av, ap))
	return q


## Ces avancées tiennent-elles, sans mur qui se replie ni murs qui se croisent ?
static func avance_possible(e: Dictionary) -> bool:
	var p := FormesMurs.points(e)
	for n in niveaux(e):
		var d := avances(e, n)
		var q := _decale(e, p, d)
		for s in d.size():
			if (q[(s + 1) % q.size()] - q[s]).dot((p[(s + 1) % p.size()] - p[s]).normalized()) < 0.4:
				return false
		if FormesMurs.ferme(e) and Geometry2D.triangulate_polygon(q).is_empty():
			return false
	return true


## Les côtés dans le prolongement de s (un angle tout droit entre eux), s compris : ils avancent ensemble.
static func prolonge(e: Dictionary, s: int) -> Array:
	var p := FormesMurs.points(e)
	var nb := FormesMurs.nb_cotes(e)
	var clos := FormesMurs.ferme(e)
	var res := [s]
	for sens in [1, -1]:
		var ici := s
		for x in nb - 1:
			var suite: int = ici + sens
			if not clos and (suite < 0 or suite >= nb):
				break
			suite = posmod(suite, nb)
			if suite in res or absf((p[(ici + 1) % p.size()] - p[ici]).normalized().cross((p[(suite + 1) % p.size()] - p[suite]).normalized())) > 0.12:
				break
			res.append(suite)
			ici = suite
	return res


## Le point k quand le côté d'avant avance de d0 et celui d'après de d1.
static func coin_decale(p: PackedVector2Array, k: int, d0: float, d1: float, sg: float, av := true, ap := true) -> Vector2:
	var n0 := FormesMurs._normale(p[(k - 1 + p.size()) % p.size()], p[k], sg)
	var n1 := FormesMurs._normale(p[k], p[(k + 1) % p.size()], sg)
	if not av:
		return p[k] + n1 * d1
	if not ap:
		return p[k] + n0 * d0
	var det := n0.cross(n1)
	if absf(det) < 0.12:                                  # tout droit : les deux côtés avancent ensemble
		return p[k] + (n0 + n1).normalized() * (d0 + d1) * 0.5
	return p[k] + Vector2(d0 * n1.y - d1 * n0.y, n0.x * d1 - n1.x * d0) / det


## Le contour du haut : ce que couvrent le toit ou la terrasse.
static func sommet(e: Dictionary) -> PackedVector2Array:
	return contour(e, niveaux(e) - 1)


static func matiere(e: Dictionary, n: int) -> String:
	var m := str(e.get("mat_haut", FormesMurs.style(e).mat)) if n > 0 else str(FormesMurs.style(e).mat)
	return m if not MesModeles.est(m) or MesModeles.existe(m) else "bois"


static func ouverture(ty: String) -> String:
	return MesModeles.ouverture(ty) if MesModeles.est(ty) else FormesBatiments.ouverture(ty)


## Le genre de panneau : « mur_pierre_fenetre »… (« mur_pierre » si le jeu n'a pas ce mélange).
## Ni mur ni ouverture : « vide » (rien) ou « garde » (un garde-corps) ; « » pour un vrai panneau.
static func sans_mur(e: Dictionary, s: int, k: int, n: int) -> String:
	var o := str(e.get("pans", {}).get("%d:%d:%d" % [s, k, n], ""))
	return o if o in ["vide", "garde"] else ""


static func type_panneau(e: Dictionary, s: int, k: int, n: int) -> String:
	var mat := matiere(e, n)
	var m := "mur_" + mat
	var o := str(e.get("pans", {}).get("%d:%d:%d" % [s, k, n], ""))
	if PanneauxKit.est(o):
		var x := PanneauxKit.lire(o)
		return m if x.is_empty() else PanneauxKit.type(x, mat)
	if MesModeles.est(o):                             # un panneau fait par un joueur, posé là
		return o if MesModeles.existe(o) else m
	if MesModeles.est(mat):
		return MesModeles.variante(mat, o)
	return m + "_" + o if o != "" and Donnees.construction.modules.has(m + "_" + o) else m


static func graine(e: Dictionary) -> int:
	return int(e.get("graine", 1))


# ================================================================ dessin
## {groupes: {e0, e1…, toit: maillages}, battants: {e0…}, souci}. sur : les contours des étages à part posés dessus ;
## vite : pendant qu'on étire un mur, un toit sans relief.
static func assembler(e: Dictionary, monde: Monde, sur := [], vite := false) -> Dictionary:
	var g := graine(e)
	var bois: Color = HabitVille.CHARPENTES[(g / 17) % HabitVille.CHARPENTES.size()]
	HabitVille._bois = bois
	var T := {Kits.ENDUIT: HabitVille.ENDUITS[g % HabitVille.ENDUITS.size()], Kits.BOIS: bois}
	var p := FormesMurs.points(e)
	var clos := FormesMurs.ferme(e)
	var y0 := base(e, monde)
	var sg := FormesMurs.sens(e)
	var N := niveaux(e)
	var res := {"groupes": {}, "battants": {}}
	for n in N:
		var dessous := p
		p = contour(e, n)
		var trace := PackedVector2Array(p)
		var a := Kits.Assemblage.new()
		var b := Kits.Assemblage.new()
		var y := y0 + E * n
		var mat := MesModeles.angle(matiere(e, n))
		if p != dessous:
			Encorbellement.dessiner(a, e, n, dessous, p, y, MesModeles.angle(matiere(e, maxi(0, n - 1))), T, bois)
		for s in FormesMurs.nb_cotes(e):
			var p0 := p[s]
			var p1 := p[(s + 1) % p.size()]
			var L := p0.distance_to(p1)
			if L < 0.05:
				continue
			var t := (p1 - p0) / L
			var nrm := FormesMurs._normale(p0, p1, sg)
			var ang := atan2(nrm.x, nrm.y)
			var vers := 1.0 if Vector2(cos(ang), -sin(ang)).dot(t) > 0.0 else -1.0           # le x du panneau suit-il le tracé ?
			var l := decouper(L)
			for k in l.size():
				var q: Dictionary = l[k]
				var c := p0 + t * (float(q.u) + (P * 0.5 if vers > 0.0 else float(q.l) - P * 0.5)) if q.coupe > 0.0 else p0 + t * (float(q.u) + float(q.l) * 0.5)
				var M := Transform3D(Basis(Vector3.UP, ang).scaled_local(Vector3(q.sx, 1, 1)), Vector3(c.x, y, c.y))
				var sans := sans_mur(e, s, k, n)
				if sans != "":
					var M0 := Transform3D(Basis(Vector3.UP, ang), Vector3(p0.x + t.x * (float(q.u) + float(q.l) * 0.5), y, p0.y + t.y * (float(q.u) + float(q.l) * 0.5)))
					if sans == "garde":
						FormesToit.garde(a, M0, float(q.l), str(e.get("garde", "bois")) if str(e.get("garde", "")) != "" else "bois", mat, T, bois)
					a.poutre(Vector3(float(q.l) + 0.02, 0.24, 0.3), M0 * Transform3D(Basis(), Vector3(0, E - 0.12, (Z0 + Z1) * 0.5)), false, bois)      # ce qui porte le dessus
					if k > 0 and sans_mur(e, s, k - 1, n) != "":
						a.poutre(Vector3(0.2, E - 0.2, 0.2), M0 * Transform3D(Basis(), Vector3(-float(q.l) * 0.5 * vers, (E - 0.2) * 0.5, (Z0 + Z1) * 0.5)), false, bois)
					elif k > 0:
						_fermer(a, p0 + t * float(q.u), t, nrm, y, mat, T)
					if k < l.size() - 1 and sans_mur(e, s, k + 1, n) == "":
						_fermer(a, p0 + t * (float(q.u) + float(q.l)), -t, nrm, y, mat, T)
					continue
				var ty := type_panneau(e, s, k, n)
				var serre := _ouvert(type_panneau(e, s, k - 1, n)) if k > 0 else false
				serre = serre or (k < l.size() - 1 and (_ouvert(type_panneau(e, s, k + 1, n)) or l[k + 1].coupe > 0.0)) or L < 3.0
				var du_kit := PanneauxKit.lire(str(e.get("pans", {}).get("%d:%d:%d" % [s, k, n], "")))
				if ty == "mur_colombage" and du_kit.is_empty() and Encorbellement.arrondi(e, s, k, n + 1):
					du_kit = PanneauxKit.lire("kit:uni")              # sous un arrondi : ni écharpe ni poteau, comme dans le kit
				if not du_kit.is_empty() and (q.coupe == 0.0 or not PanneauxKit.ouvert(du_kit)):
					var cotes_ := [k - 1, k + 1] if vers > 0.0 else [k + 1, k - 1]
					var voisins := cotes_.map(func(x): return str(e.get("pans", {}).get("%d:%d:%d" % [s, x, n], "")).begins_with("kit:balcon") and x >= 0 and x < l.size() and l[x].coupe == 0.0)
					if q.coupe > 0.0:
						var b_ := Kits.Assemblage.new()
						PanneauxKit.dessiner(b_, Transform3D(), ty, du_kit, n > 0, T, g)
						b_.couper(-P * 0.5 + float(q.coupe))
						a.forme(b_.en_forme(), M)
					else:
						PanneauxKit.dessiner(a, M, ty, du_kit, n > 0, T, g, serre, voisins)
					var bat := PanneauxKit.battant(du_kit, g)
					if not bat.is_empty():
						b.piece(bat[0], M * Transform3D(Basis(Vector3.UP, -1.75 if e.get("portes_ouvertes", false) else 0.0), bat[1]), {Kits.FERRONNERIE: HabitVille.FER})
					continue
				_panneau(a, M, ty, {"t": ty, "i": k, "j": s, "n": n, "c": 0}, T, g, serre, q.coupe)
				if MesModeles.est(ty):
					if q.coupe == 0.0:
						for x in MesModeles.forme(ty.trim_prefix(MesModeles.PREFIXE)).get("battants", []):
							b.ajout(x.parts, M * Transform3D(Basis(Vector3.UP, -1.75 * float(x.sens) if e.get("portes_ouvertes", false) else 0.0), x.pivot))
				elif ouverture(ty) == "porte" and q.coupe == 0.0:
					_battant(b, M, ty, g, bool(e.get("portes_ouvertes", false)))
			for x in [[p0, -t, s == 0 and not clos], [p1, t, s == p.size() - 2 and not clos]]:
				if x[2]:
					_fermer(a, x[0], x[1], nrm, y, mat, T)
			if n == 0 and not e.has("y"):
				_soubassement(a, p0, p1, t, nrm, y0, monde)
		var cotes := FormesMurs.nb_cotes(e)
		for k in p.size():
			# un angle entre deux panneaux ôtés : un simple poteau
			var s0 := (k - 1 + p.size()) % p.size()
			if clos and sans_mur(e, k, 0, n) != "" and s0 < cotes and sans_mur(e, s0, decouper(p[s0].distance_to(p[k])).size() - 1, n) != "":
				var c := p[k] + (FormesMurs._normale(p[s0], p[k], sg) + FormesMurs._normale(p[k], p[(k + 1) % p.size()], sg)).normalized() * (Z0 + Z1) * 0.5
				a.poutre(Vector3(0.24, E, 0.24), Transform3D(Basis(Vector3.UP, atan2(-(p[(k + 1) % p.size()] - p[k]).y, (p[(k + 1) % p.size()] - p[k]).x)), Vector3(c.x, y + E * 0.5, c.y)), false, bois)
				continue
			var av := k > 0 or clos
			var ap := k < p.size() - 1 or clos
			var n1 := FormesMurs._normale(p[(k - 1 + p.size()) % p.size()], p[k], sg) if av else Vector2.ZERO
			var n2 := FormesMurs._normale(p[k], p[(k + 1) % p.size()], sg) if ap else Vector2.ZERO
			var genre := str(e.get("angles", {}).get(str(k), e.get("angle", "")))
			if genre == "aucun":
				continue
			var sort := av and ap and n1.dot((p[(k + 1) % p.size()] - p[k])) < 0.0          # l'angle sort vers la rue
			if genre != "" and PanneauxKit.angle(a, p[k], y, n1, n2, genre, sort, bois):
				continue
			_poteau(a, p[k], n1, n2, y, {"": mat, "bois": "colombage", "bois_large": "colombage", "pierre": "pierre", "pierre_large": "pierre"}[genre], bois)
		if clos and str(e.get("sol", "plancher")) != "":
			_sol(a, trace, y, str(e.get("sol", "plancher")) if n == 0 else "plancher", n > 0 or e.has("sur"), _trous(e, n))
		if clos and n == N - 1 and str(e.get("toit", "")) == "" and str(e.get("sol", "plancher")) != "" and e.get("plafond", false):
			_sol(a, trace, y + E, "plancher", true, _trous(e, N))
		res.groupes["e%d" % n] = a.maillage()
		if not b.vide():
			res.battants["e%d" % n] = b.maillage()
	var toit := str(e.get("toit", ""))                       # p est maintenant le contour du haut
	if clos and toit != "":
		var r := Kits.Assemblage.new()
		var mat := MesModeles.angle(matiere(e, N - 1))
		if toit == "terrasse":
			FormesToit.terrasse(r, e, p, sur, y0 + E * N, mat, T, bois, _trous(e, N))
		elif deux_pans(e, p) and sur.is_empty() and not vite:
			_toit(r, p, y0 + E * N, toit, float(e.get("pente", 40.0)), mat, T, g, bois)
		else:
			var f := e
			if deux_pans(e, p):
				f = e.duplicate()
				f.pignons = bouts(p)
			res.souci = FormesToit.toit(r, f, p, sur, y0 + E * N, toit, mat, T, g, bois, vite)
		res.groupes["toit"] = r.maillage()
	return res


## Un toit à deux pans, faîtage dans la longueur (ce que donne un rectangle tant qu'on n'a pas touché aux pignons) ?
static func deux_pans(e: Dictionary, p: PackedVector2Array) -> bool:
	if not rectangle(p) or float(e.get("toit_max", 0.0)) > 0.0:
		return false
	if not e.get("pignons") is Array:
		return true
	var l := FormesToit.pignons(e)
	l.sort()
	return l == bouts(p) or (l.size() == 2 and l[1] - l[0] == 2 and absf(p[0].distance_to(p[1]) - p[1].distance_to(p[2])) < 0.05)


## Les deux petits côtés d'un rectangle.
static func bouts(p: PackedVector2Array) -> Array:
	return [1, 3] if p[0].distance_to(p[1]) >= p[1].distance_to(p[2]) else [0, 2]


## Les côtés où le mur monte en pignon, tels qu'on les voit.
static func pignons_vus(e: Dictionary) -> Array:
	var p := sommet(e)
	return bouts(p) if not e.get("pignons") is Array and rectangle(p) else FormesToit.pignons(e)


static func _ouvert(t: String) -> bool:
	return ouverture(t) in ["fenetre", "vitrine"]


static func _panneau(a: Kits.Assemblage, M: Transform3D, ty: String, m: Dictionary, T: Dictionary, g: int, serre: bool, coupe: float) -> void:
	if coupe <= 0.0:
		_dessin(a, M, ty, m, T, g, serre)
		return
	var b := Kits.Assemblage.new()
	if MesModeles.est(ty):
		ty = MesModeles.plein(ty) if ouverture(ty) != "" else ty
		ty = "mur_" + str(Creation.D().murs[ty].mat) if ty.begins_with("maison_") and Creation.D().murs.has(ty) else ty
	if MesModeles.est(ty):
		_dessin(b, Transform3D(), ty, m, T, g, true)
		b.couper(-P * 0.5 + coupe)
		a.absorber(b, M)
		return
	_dessin(b, Transform3D(), "mur_" + FormesBatiments.matiere(ty) if FormesBatiments.ouverture(ty) != "porte" or coupe < 1.5 else ty, m, T, g, true)
	b.couper(-P * 0.5 + coupe)
	a.forme(b.en_forme(), M)


static func _dessin(a: Kits.Assemblage, M: Transform3D, ty: String, m: Dictionary, T: Dictionary, g: int, serre: bool) -> void:
	if MesModeles.est(ty):
		a.ajout(MesModeles.forme(ty.trim_prefix(MesModeles.PREFIXE)).get("parts", []), M)
	elif HabitVille.du_kit(ty):
		HabitVille.panneau(a, M, m, T, g, false, serre, false)
	else:                                             # rondins, clayonnage, cloison, comptoirs : le modèle du jeu, avec les matières du kit
		a.forme(Kits.habiller(FormesBatiments.en_memoire({"t": ty, "n": m.n, "i": m.i, "j": m.j, "c": 2}).tableaux), M * Transform3D(Basis(), Vector3(0, 0, (Z0 + Z1) * 0.5)))


static func couche_de(mat: String) -> int:
	return {"colombage": Kits.ENDUIT, "brique": Kits.BRIQUE, "pierre": Kits.MOELLONS, "pierre_taille": Kits.APPAREIL}.get(mat, Kits.PLANCHES)


static func _demi_epaisseur(mat: String) -> Vector2:
	if mat in ["colombage", "brique", "pierre", "pierre_taille", "bois"]:
		return Vector2(Z0, Z1)
	var ep := FormesBatiments.epaisseur("mur_" + mat) * 0.5
	return Vector2((Z0 + Z1) * 0.5 - ep, (Z0 + Z1) * 0.5 + ep)


## Le bout du mur, refermé : une face pleine en travers de l'épaisseur.
static func _fermer(a: Kits.Assemblage, q: Vector2, vers: Vector2, nrm: Vector2, y: float, mat: String, T: Dictionary) -> void:
	var z := _demi_epaisseur(mat)
	var A := q + nrm * z.x + vers * 0.004
	var B := q + nrm * z.y + vers * 0.004
	FormesMurs._face(a, [Vector3(A.x, y + E, A.y), Vector3(B.x, y + E, B.y), Vector3(B.x, y, B.y), Vector3(A.x, y, A.y)], Vector3(vers.x, 0, vers.y), Vector3(nrm.x, 0, nrm.y), Vector3.DOWN, couche_de(mat), T.get(couche_de(mat), Color.WHITE))


## À chaque angle et à chaque bout : un poteau, ou une chaîne de pierres.
static func _poteau(a: Kits.Assemblage, q: Vector2, n1: Vector2, n2: Vector2, y: float, mat: String, bois: Color) -> void:
	if n1 != Vector2.ZERO and n2 != Vector2.ZERO and n1.dot(n2) > 0.995:
		return                                          # tout droit : rien à cacher
	var u := (n1 + n2)
	if mat == "cloison" and (n1 == Vector2.ZERO or n2 == Vector2.ZERO):
		return
	var bis := u.normalized() if u.length() > 0.1 else n1
	var ref := n1 if n1 != Vector2.ZERO else n2
	var milieu := (Z0 + Z1) * 0.5
	var bout := n1 == Vector2.ZERO or n2 == Vector2.ZERO
	var b := Basis(Vector3.UP, atan2(ref.x, ref.y))
	if bout:
		if mat in ["pierre", "pierre_taille", "brique"]:
			_harpe(a, q + ref * milieu, b, y, Vector2(0.3, Z1 - Z0 + 0.06))
		else:
			a.poutre(Vector3(0.22, E + 0.02, Z1 - Z0 + 0.02 if mat != "clayonnage" else 0.22), Transform3D(b, Vector3(q.x + ref.x * milieu, y + E * 0.5, q.y + ref.y * milieu)), false, bois, 0.13 * roundf(q.x + q.y))
		return
	var rentrant := n1.cross(n2) * 1.0
	var c := q + bis * (milieu / maxf(0.4, bis.dot(n1)))
	var l := (Z1 - Z0) / maxf(0.5, bis.dot(n1)) * 0.86 + 0.04
	if mat in ["pierre", "pierre_taille", "brique"]:
		_harpe(a, c, b, y, Vector2(l + 0.06, l + 0.06))
	else:
		a.poutre(Vector3(l, E + 0.02, l), Transform3D(b, Vector3(c.x, y + E * 0.5, c.y)), false, bois, 0.13 * roundf(q.x + q.y + rentrant))


static func _harpe(a: Kits.Assemblage, c: Vector2, b: Basis, y: float, l: Vector2) -> void:
	for k in 7:
		var plus := 0.16 if k % 2 == 0 else 0.0
		var moins := 0.16 - plus
		a.boite(Vector3(l.x + plus, 0.415, l.y + moins * 0.4), Transform3D(b, Vector3(c.x, y + 0.43 * k + 0.215, c.y)), Kits.APPAREIL, Color(1.22, 1.18, 1.1).darkened(0.06 * ((k * 3) % 4)), true)


static func _battant(b: Kits.Assemblage, M: Transform3D, ty: String, g: int, ouvert: bool) -> void:
	var kit := HabitVille.du_kit(ty)
	var ch := M * Transform3D(Basis(Vector3.UP, -1.75 if ouvert else 0.0), Vector3(-0.51 if kit else -0.48, 0, 0.0 if kit else (Z0 + Z1) * 0.5))
	if kit:
		var rond := (g / 11) % 4 == 0 and FormesBatiments.matiere(ty) != "bois"
		b.piece(["Door_1", "Door_4", "Door_8"][(g / 13) % 3] + ("_Round" if rond else "_Flat"), ch, {Kits.FERRONNERIE: HabitVille.FER})
	else:
		b.forme(Kits.habiller(FormesBatiments._battant_en_memoire().tableaux), ch)


static func _soubassement(a: Kits.Assemblage, p0: Vector2, p1: Vector2, t: Vector2, nrm: Vector2, y: float, monde: Monde) -> void:
	var L := p0.distance_to(p1)
	var nb := maxi(1, roundi(L / 2.0))
	for k in nb:
		var qa := p0 + t * L * k / nb - (t * 0.05 if k == 0 else Vector2.ZERO)
		var qb := p0 + t * L * (k + 1) / nb + (t * 0.05 if k == nb - 1 else Vector2.ZERO)
		FormesMurs._bloc(a, qa + nrm * 0.16, qa - nrm * 0.33, qb + nrm * 0.16, qb - nrm * 0.33, minf(monde.hauteur(qa.x, qa.y), y) - 0.5, minf(monde.hauteur(qb.x, qb.y), y) - 0.5, y - 0.004, y - 0.004, t, nrm, Kits.APPAREIL, Color(1.0, 0.97, 0.93), k == 0, k == nb - 1)


# ---------------------------------------------------------------- sols
static func _trous(e: Dictionary, n: int) -> Array:
	var r := []
	for x in e.get("trous", []):
		if int(x.n) == n:
			var q := PackedVector2Array()
			for v in x.p:
				q.append(Vector2(float(v[0]), float(v[1])))
			r.append(q)
	return r


## Ce polygone privé de rectangles : des morceaux sans trou.
static func percer(poly: PackedVector2Array, trous: Array) -> Array:
	var res := [poly]
	for r in trous:
		var o: Vector2 = r[0]
		var u: Vector2 = (r[1] - o).normalized()
		var v := Vector2(-u.y, u.x)
		if (r[2] - o).dot(v) < 0.0:
			v = -v
		var lu: float = r[0].distance_to(r[1])
		var lv: float = r[1].distance_to(r[2])
		var G := 200.0
		var suite := []
		for zone in [[-G, 0.0, -G, G], [lu, G, -G, G], [0.0, lu, -G, 0.0], [0.0, lu, lv, G]]:
			var z := PackedVector2Array([o + u * zone[0] + v * zone[2], o + u * zone[1] + v * zone[2], o + u * zone[1] + v * zone[3], o + u * zone[0] + v * zone[3]])
			for m in res:
				suite.append_array(Geometry2D.intersect_polygons(m, z))
		res = suite
	return res


static func _sol(a: Kits.Assemblage, poly: PackedVector2Array, y: float, genre: String, plafond: bool, trous: Array) -> void:
	var couche: int = {"dalles": Kits.APPAREIL, "paves": Kits.MOELLONS, "terre": Kits.ENDUIT}.get(genre, Kits.PLANCHES)
	var teinte := Color(1.3, 1.5, 1.7) if couche == Kits.PLANCHES else (Color(0.62, 0.5, 0.38) if genre == "terre" else Color.WHITE)
	var axe := (poly[1] - poly[0]).normalized()
	var U := Vector3(axe.x, 0, axe.y)
	var V := Vector3(-axe.y, 0, axe.x)
	for m in percer(poly, trous):
		var idx := Geometry2D.triangulate_polygon(m)
		for k in range(0, idx.size(), 3):
			var t := [m[idx[k]], m[idx[k + 1]], m[idx[k + 2]]].map(func(q): return Vector3(q.x, y, q.y))
			FormesMurs._face(a, [t[0], t[1], t[2], t[2]], Vector3.UP, U, V, couche, teinte)
			if plafond:
				var d := t.map(func(q): return q + Vector3.DOWN * 0.14)
				FormesMurs._face(a, [d[0], d[1], d[2], d[2]], Vector3.DOWN, U, V, couche, teinte.darkened(0.25))
	for r in trous:                                      # la tranche du plancher autour de l'escalier
		for k in 4:
			var q0: Vector2 = r[k]
			var q1: Vector2 = r[(k + 1) % 4]
			var t := (q1 - q0).normalized()
			var c := (q0 + q1) * 0.5
			a.poutre(Vector3(q0.distance_to(q1) + 0.08, 0.2, 0.09), Transform3D(Basis(Vector3.UP, atan2(-t.y, t.x)), Vector3(c.x, y - 0.095, c.y)), true)


# ---------------------------------------------------------------- toit
## Quatre angles droits (à 6 degrés près) ?
static func rectangle(p: PackedVector2Array) -> bool:
	if p.size() != 4:
		return false
	for k in 4:
		if absf((p[(k + 1) % 4] - p[k]).normalized().dot((p[(k + 2) % 4] - p[(k + 1) % 4]).normalized())) > 0.1:
			return false
	return true


## Toit à deux pans sur un rectangle, faîtage dans la longueur, et ses pignons dans la matière du mur.
static func _toit(a: Kits.Assemblage, p: PackedVector2Array, y: float, genre: String, pente: float, mat: String, T: Dictionary, g: int, bois: Color) -> void:
	var c := (p[0] + p[1] + p[2] + p[3]) * 0.25
	var A := p[1] - p[0]
	var B := p[2] - p[1]
	var longs := A if A.length() >= B.length() else B
	var W := (maxf(A.length(), B.length())) * 0.5 + Z1
	var D := (minf(A.length(), B.length())) * 0.5 + Z1
	var r := Kits.Assemblage.new()
	var pe := deg_to_rad(clampf(pente, 15.0, 60.0))
	var debord := 0.45
	var riv := 0.35
	var long := (D + debord) / cos(pe)
	var H := D * tan(pe)
	var dx := W + riv
	var teinte: Color = HabitVille.TOITS[(g / 3) % HabitVille.TOITS.size()] if genre == "toit_tuile" else Color.WHITE
	var haut := HabitVille.RELEVE
	for sg in [1.0, -1.0]:
		var dr: Vector3 = Vector3.RIGHT * sg
		var mont: Vector3 = Vector3(0, sin(pe), -cos(pe) * sg)
		var nor: Vector3 = Vector3(0, cos(pe), sin(pe) * sg)
		var bas: Vector3 = Vector3(0, haut - debord * tan(pe), sg * (D + debord))
		var pt := func(x: float, l: float, n: float) -> Vector3: return bas + dr * x + mont * l + nor * n
		match genre:
			"toit_tuile": HabitVille._tuiles(r, pt, -dx, dx, long, teinte)
			"toit_chaume": HabitVille._chaume(r, pt, -dx, dx, long, true)
			_: HabitVille._bardeaux(r, pt, -dx, dx, long)
		r.quad([pt.call(dx, long, 0.0), pt.call(-dx, long, 0.0), pt.call(-dx, 0.0, 0.0), pt.call(dx, 0.0, 0.0)], [Vector2(dx, -long) * 0.5, Vector2(-dx, -long) * 0.5, Vector2(-dx, 0) * 0.5, Vector2(dx, 0) * 0.5], Kits.PLANCHES, Color(1.15, 1.05, 0.95))
		var bx := Basis(dr, nor, dr.cross(nor))
		var nc := maxi(2, roundi(dx * 2.0 / 0.8))
		for k in nc + 1:
			r.poutre(Vector3(0.1, 0.12, long), Transform3D(bx, pt.call(lerpf(-dx + 0.12, dx - 0.12, float(k) / nc), long * 0.5, -0.07)), false, bois)
		for x in [-dx, dx]:
			r.poutre(Vector3(0.09, 0.26, long + 0.06), Transform3D(bx, pt.call(x, long * 0.5, 0.0)), false, bois)
	var fh := H + haut
	match genre:
		"toit_tuile": HabitVille._faitieres(r, Vector3(0, fh + 0.05, 0), -dx, dx, teinte)
		"toit_chaume":
			for sg in [1.0, -1.0]:
				r.quad([Vector3(-dx * sg, fh + 0.5, 0), Vector3(dx * sg, fh + 0.5, 0), Vector3(dx * sg, fh + 0.02, sg * 0.42), Vector3(-dx * sg, fh + 0.02, sg * 0.42)],
					[Vector2(-dx * 0.5, 0.02), Vector2(dx * 0.5, 0.02), Vector2(dx * 0.5, 0.24), Vector2(-dx * 0.5, 0.24)], Kits.CHAUME, Color(1.02, 0.94, 0.82))
		_:
			for sg in [-1.0, 1.0]:
				r.poutre(Vector3(dx * 2.0, 0.05, 0.3), Transform3D(Basis(Vector3.RIGHT, sg * 0.75), Vector3(0, fh + 0.12, sg * 0.1)), true, HabitVille._bardeau(1))
	# pignons : le mur continue jusqu'au toit
	var co := couche_de(mat)
	for sg in [1.0, -1.0]:
		var x0: float = sg * W
		var x1: float = sg * (W - (Z1 - Z0))
		var tp := [Vector3(0, H + haut, 0), Vector3(0, haut, D), Vector3(0, haut, -D)]
		var bas_ := 0.0
		for x in [[x0, sg], [x1, -sg]]:
			var X := Vector3(x[0], 0, 0)
			FormesMurs._face(r, [tp[0] + X, tp[1] + X, Vector3(0, bas_, D) + X, Vector3(0, bas_, 0) + X], Vector3.RIGHT * float(x[1]), Vector3.BACK, Vector3.DOWN, co, T.get(co, Color.WHITE))
			FormesMurs._face(r, [tp[0] + X, tp[2] + X, Vector3(0, bas_, -D) + X, Vector3(0, bas_, 0) + X], Vector3.RIGHT * float(x[1]), Vector3.BACK, Vector3.DOWN, co, T.get(co, Color.WHITE))
		if co in [Kits.ENDUIT, Kits.PLANCHES]:              # pans de bois du pignon
			r.poutre(Vector3(0.14, 0.2, D * 2.0), Transform3D(Basis(), Vector3(x0 + sg * 0.02, 0.1, 0)), false, bois)
			r.poutre(Vector3(0.14, H + haut, 0.18), Transform3D(Basis(), Vector3(x0 + sg * 0.02, (H + haut) * 0.5, 0)), false, bois)
			for z in [-1.0, 1.0]:
				r.poutre(Vector3(0.12, H * 0.5, 0.15), Transform3D(Basis(), Vector3(x0 + sg * 0.02, H * 0.25 + haut * 0.5, z * D * 0.5)), false, bois)
	a.forme(r.en_forme(), Transform3D(Basis(Vector3.UP, atan2(-longs.y, longs.x)), Vector3(c.x, y, c.y)))


# ================================================================ viser un panneau
## Le panneau sous ce point du monde : {s, k, n, q (découpe), p0, t, nrm, y}, ou {}.
static func panneau_en(e: Dictionary, monde: Monde, p: Vector3) -> Dictionary:
	var court := 0.9
	var res := {}
	var y := base(e, monde)
	var n := floori((p.y - y) / E)
	if n < 0 or n > niveaux(e) or (n == niveaux(e) and str(e.get("toit", "")) != "terrasse"):       # le garde-corps d'une terrasse compte comme un étage
		return {}
	var pts := contour(e, mini(n, niveaux(e) - 1))
	for s in FormesMurs.nb_cotes(e):
		var a := pts[s]
		var b := pts[(s + 1) % pts.size()]
		var c := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), a, b)
		var d := c.distance_to(Vector2(p.x, p.z))
		if d >= court:
			continue
		court = d
		var u := a.distance_to(c)
		var l := decouper(a.distance_to(b))
		for k in l.size():
			if u <= float(l[k].u) + float(l[k].l) + 0.001:
				res = {"s": s, "k": k, "n": n, "q": l[k], "p0": a, "t": (b - a).normalized(), "nrm": FormesMurs._normale(a, b, FormesMurs.sens(e)), "y": y + E * n}
				break
	return res


## Le contour où l'on marche à l'intérieur : dans la maison ?
static func dedans(e: Dictionary, monde: Monde, p: Vector3) -> bool:
	if not est(e) or not FormesMurs.ferme(e):
		return false
	var y := base(e, monde)
	return p.y > y - 0.35 and p.y < y + E * niveaux(e) + 4.0 and Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), contour(e, clampi(floori((p.y - y + 0.35) / E), 0, niveaux(e) - 1)))
