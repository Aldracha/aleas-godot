class_name Bete
extends Node3D
## Modèle d'animal fait par le code (lot 6) : quadrupèdes, oiseaux de basse-cour et poissons, d'après la « forme » de
## l'espèce (données : donnees/p8_faune.json et p12_elevage.json, écrites par outils/generer_faune.py). Des volumes à
## huit faces le long du corps, un cou et une tête articulés, des pattes en deux parties. L'animal regarde vers +Z.
##
## Forme d'un quadrupède (mètres) : L corps, H garrot, P patte, larg ; poitrail, croupe, ventre (facteurs) ;
##   cou [longueur, angle en degrés, épaisseur en bas, en haut] ; tete [longueur, largeur, hauteur] ;
##   museau [longueur, largeur, hauteur] ; oreilles [forme, longueur, largeur] ; queue [forme, longueur, épaisseur] ;
##   coul {corps, ventre, tete, museau, pattes, sabots, oreilles, queue, bout} ; options : bois, cornes, defenses, corne,
##   criniere, laine, pics, raies, masque, yeux (lumineux), saute, broute, bosse, taches.

var forme: Dictionary
var cou: Node3D
var tete: Node3D
var corps: Node3D
var pattes: Array = []             # [haut, bas, angle du haut, angle du bas, déphasage au pas, déphasage au galop]
var queue: Node3D
var ailes: Array = []
var hauteur := 1.0
var _phase := 0.0
var _amp := 0.0
var _t := 0.0
var _enroule := 0.0
var _coup := 0.0
var _broute := 0.0


static func creer(f: Dictionary) -> Bete:
	var b := Bete.new()
	b.forme = f
	b._t = randf() * 20.0
	match str(f.get("type", "quadrupede")):
		"oiseau":
			b._oiseau()
		"poisson":
			b._poisson()
		_:
			b._quadrupede()
	return b


func _c(quoi: String, defaut := "corps") -> Color:
	var k: Dictionary = forme.coul
	return Color(str(k.get(quoi, k.get(defaut, k.corps))))


static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	return st


static func _mesh(parent: Node3D, st: SurfaceTool) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = Formes.materiau()
	parent.add_child(mi)


static func _noeud(parent: Node3D, p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = p
	parent.add_child(n)
	return n


## Volume à huit faces le long de +Z : secs = [[z, y, demi-largeur, demi-hauteur], …], dos et ventre de couleurs
## différentes ; `raie` : une bande plus sombre sur l'échine.
static func _loft(st: SurfaceTool, secs: Array, dos: Color, ventre: Color, tr := Transform3D(), raie: Variant = null) -> void:
	const N := 8
	var anneaux := []
	for s in secs:
		var a := []
		for k in N:
			var an := TAU * (k + 0.5) / N
			a.append(tr * Vector3(cos(an) * float(s[2]), float(s[1]) + sin(an) * float(s[3]), float(s[0])))
		anneaux.append(a)
	for i in secs.size() - 1:
		for k in N:
			var k2 := (k + 1) % N
			var milieu := sin(TAU * (k + 1.0) / N)
			var c := ventre if milieu < -0.35 else dos
			if raie != null and milieu > 0.8:
				c = raie
			c = c.darkened(0.05 * ((i + k) % 2))
			st.set_color(c)
			for v in [anneaux[i][k], anneaux[i + 1][k], anneaux[i + 1][k2], anneaux[i][k], anneaux[i + 1][k2], anneaux[i][k2]]:
				st.add_vertex(v)
	for bout in [0, secs.size() - 1]:
		var centre := Vector3.ZERO
		for v in anneaux[bout]:
			centre += v / N
		st.set_color(dos.darkened(0.06))
		for k in N:
			var a: Vector3 = anneaux[bout][k]
			var b: Vector3 = anneaux[bout][(k + 1) % N]
			for v in ([centre, a, b] if bout == 0 else [centre, b, a]):
				st.add_vertex(v)


# ================================================================ quadrupèdes
func _quadrupede() -> void:
	var f := forme
	var L := float(f.L)
	var H := float(f.H)
	var P := float(f.P)
	var W := float(f.larg) * 0.5
	hauteur = H
	var D := (H - P) * 0.5
	var yc := P + D
	var po := float(f.get("poitrail", 1.0))
	var cr := float(f.get("croupe", 0.95))
	var ve := float(f.get("ventre", 0.95))
	var bosse := float(f.get("bosse", 0.0)) * D
	corps = _noeud(self, Vector3.ZERO)
	var st := _st()
	var c_dos := _c("corps")
	var c_ven := _c("ventre")
	var raie: Variant = _c("raie") if f.coul.has("raie") else null
	var secs := [[-L * 0.5, yc + D * 0.12, W * 0.42 * cr, D * 0.45 * cr], [-L * 0.43, yc + D * 0.06, W * 0.8 * cr, D * 0.82 * cr], [-L * 0.27, yc, W * cr, D * cr],
		[-L * 0.02, yc - D * 0.05, W * 0.97 * ve, D * ve], [L * 0.22, yc + bosse * 0.5, W * po, D * po + bosse * 0.5], [L * 0.4, yc + bosse * 0.35, W * 0.82 * po, D * 0.88 * po + bosse * 0.3], [L * 0.5, yc + D * 0.08, W * 0.45, D * 0.5]]
	_loft(st, secs, c_dos, c_ven, Transform3D(), raie)
	if f.get("laine", false):
		# toison : des boules serrées sur le dos et les flancs
		for k in 15:
			var u := (k % 5) / 4.0 - 0.5
			var an := [-0.95, 0.0, 0.95][k / 5] as float
			Formes._prim(st, Formes._boule(D * 0.62, 6, 4), Transform3D(Basis(Vector3.UP, k * 1.3), Vector3(sin(an) * W * 0.82, yc + cos(an) * D * 0.55, u * L * 0.86)), c_dos.lightened(0.03 * (k % 3)), 0.1)
	if f.has("piquants"):
		# hérisson : un manteau de piquants serrés, clairs au bout, couchés vers l'arrière
		var fonce := Color(str(f.piquants[0]))
		var clair := Color(str(f.piquants[1]))
		for rang in 8:
			for k in 9:
				var u := lerpf(-0.46, 0.4, rang / 7.0)
				var an := lerpf(-1.5, 1.5, (k + 0.5 * (rang % 2)) / 8.5)
				var gonfle := sqrt(maxf(0.1, 1.0 - pow(u / 0.62, 2.0)))
				var p0 := Vector3(sin(an) * W * gonfle, yc + cos(an) * D * gonfle, u * L)
				var vers := Vector3(sin(an), cos(an) * 0.9, -0.55 + 0.35 * u).normalized()
				var long := D * 0.62
				var b := Basis(Quaternion(Vector3.UP, vers))
				Formes._prim(st, Formes._cyl(D * 0.055, D * 0.12, long * 0.7, 4), Transform3D(b, p0 + vers * long * 0.3), fonce, 0.05)
				Formes._prim(st, Formes._cyl(0.0, D * 0.055, long * 0.45, 4), Transform3D(b, p0 + vers * long * 0.85), clair, 0.05)
	if f.has("pics"):
		for k in 7:
			Formes._prim(st, Formes._cyl(0.0, W * 0.16, D * 0.75, 4), Transform3D(Basis(Vector3.RIGHT, -0.25), Vector3(0, yc + D * (1.15 if k in [2, 3, 4] else 1.02), -L * 0.36 + k * L * 0.12)), Color(str(f.pics)), 0.0)
	if f.has("taches"):
		var rnd := RandomNumberGenerator.new()
		rnd.seed = 7
		for k in 7:
			var an := rnd.randf_range(-1.3, 1.3)
			Formes._prim(st, Formes._boule(D * rnd.randf_range(0.28, 0.5), 6, 3), Transform3D(Basis().scaled(Vector3(0.6, 0.8, 1.0)), Vector3(sin(an) * W * 0.78, yc + cos(an) * D * 0.72, rnd.randf_range(-0.4, 0.36) * L)), Color(str(f.taches)), 0.0)
	_mesh(corps, st)
	# ---- cou et tête
	var co: Array = f.cou
	var ang := deg_to_rad(float(co[1]))
	cou = _noeud(corps, Vector3(0, yc + D * 0.42 + bosse * 0.4, L * 0.4))
	cou.rotation.x = -ang
	var lc := float(co[0])
	var sc := _st()
	_loft(sc, [[-lc * 0.25, 0, float(co[2]) * 0.5, float(co[2]) * 0.62], [lc * 0.35, 0, lerpf(float(co[2]), float(co[3]), 0.5) * 0.5, lerpf(float(co[2]), float(co[3]), 0.5) * 0.58], [lc, 0, float(co[3]) * 0.5, float(co[3]) * 0.55]],
		_c("cou"), c_ven if f.get("gorge", true) else _c("cou"))
	if f.coul.has("criniere"):
		var cc := _c("criniere")
		for k in 6:
			Formes._prim(sc, Formes._boite(Vector3(float(co[3]) * 0.22, float(co[2]) * 0.42, lc * 0.24)), Transform3D(Basis(Vector3.RIGHT, 0.15 * (k % 2)), Vector3(0, float(co[2]) * lerpf(0.62, 0.5, k / 5.0), lc * (k / 5.0) * 1.05)), cc.darkened(0.05 * (k % 2)), 0.0)
	_mesh(cou, sc)
	tete = _noeud(cou, Vector3(0, 0, lc))
	tete.rotation.x = ang + deg_to_rad(float(f.get("port", 12)))       # la tête revient presque à l'horizontale
	_tete(f)
	# ---- queue
	var q: Array = f.get("queue", ["courte", 0.1, 0.05])
	queue = _noeud(corps, Vector3(0, yc + D * 0.55, -L * 0.47))
	var sq := _st()
	var lq := float(q[1])
	var eq := float(q[2])
	var cq := _c("queue")
	var cb := _c("bout", "queue") if f.coul.has("bout") else cq
	var dq := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
	match str(q[0]):
		"touffue":
			queue.rotation.x = -0.75
			_loft(sq, [[0, 0, eq * 0.35, eq * 0.35], [lq * 0.3, 0, eq * 0.8, eq * 0.8], [lq * 0.65, 0, eq, eq]], cq, cq, dq)
			_loft(sq, [[lq * 0.65, 0, eq, eq], [lq * 0.88, 0, eq * 0.65, eq * 0.65], [lq, 0, eq * 0.1, eq * 0.1]], cb, cb, dq)
		"crins":
			queue.rotation.x = -1.2
			_loft(sq, [[0, 0, eq * 0.4, eq * 0.4], [lq * 0.25, 0, eq * 0.8, eq * 0.7], [lq * 0.8, 0, eq, eq * 0.8], [lq, 0, eq * 0.3, eq * 0.3]], cq, cq, dq)
		"fine":
			queue.rotation.x = -1.25
			_loft(sq, [[0, 0, eq * 0.5, eq * 0.5], [lq * 0.8, 0, eq * 0.3, eq * 0.3]], cq, cq, dq)
			_loft(sq, [[lq * 0.76, 0, eq * 0.4, eq * 0.4], [lq * 0.9, 0, eq * 0.95, eq * 0.95], [lq * 1.05, 0, eq * 0.1, eq * 0.1]], cb, cb, dq)
		"nue":
			queue.rotation.x = -0.35
			_loft(sq, [[0, 0, eq, eq], [lq * 0.5, 0, eq * 0.6, eq * 0.6], [lq, 0, eq * 0.15, eq * 0.15]], cq, cq, dq)
		"relevee":
			queue.rotation.x = 0.7
			_loft(sq, [[0, 0, eq * 0.8, eq * 0.8], [lq * 0.6, 0, eq * 0.7, eq * 0.7], [lq, 0, eq * 0.25, eq * 0.25]], cq, cb, dq)
		"annelee":
			queue.rotation.x = -0.45
			for k in 6:
				_loft(sq, [[lq * k / 6.0, 0, eq * (0.75 if k == 0 else 1.0), eq], [lq * (k + 1) / 6.0, 0, eq * (0.3 if k == 5 else 1.0), eq * (0.3 if k == 5 else 1.0)]], cq if k % 2 == 0 else cb, cq if k % 2 == 0 else cb, dq)
		"tirebouchon":
			for k in 7:
				var a := k * 0.95
				Formes._prim(sq, Formes._boule(eq, 5, 3), Transform3D(Basis(), Vector3(cos(a) * lq * 0.35, sin(a) * lq * 0.35, -k * lq * 0.12)), cq, 0.0)
		_:
			queue.rotation.x = -0.3
			_loft(sq, [[0, 0, eq, eq * 0.7], [lq * 0.6, 0, eq * 0.9, eq * 0.6], [lq, 0, eq * 0.25, eq * 0.2]], cq, cb, dq)
	_mesh(queue, sq)
	# ---- pattes : arrière droite, avant gauche, arrière gauche, avant droite
	var ep := float(f.get("patte", W * 0.32))
	var haut_l := P * 0.5 + D * 0.35
	var bas_l := P * 0.5
	for e in [[-1, false, 0.0, PI], [1, true, 0.0, 0.0], [1, false, PI, PI + 0.5], [-1, true, PI, 0.5]]:
		var sg: float = e[0]
		var avant: bool = e[1]
		var h := _noeud(corps, Vector3(sg * (W * 0.92 - ep * 0.55), P + D * 0.35, L * 0.33 if avant else -L * 0.36))
		var plie := 0.0 if avant else float(f.get("jarret", 0.32))
		h.rotation.x = -plie
		var s1 := _st()
		var gros := ep * (1.25 if avant else 1.7)
		_loft(s1, [[-ep * 0.6, 0, ep * 0.6, gros * 0.75], [haut_l * 0.25, 0, ep * 0.85, gros], [haut_l * 0.75, 0, ep * 0.6, ep * 0.75], [haut_l + ep * 0.15, 0, ep * 0.46, ep * 0.52]],
			c_dos if not f.get("pattes_pleines", false) else _c("pattes"), c_dos.darkened(0.06), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))
		_mesh(h, s1)
		var b := _noeud(h, Vector3(0, -haut_l, 0))
		b.rotation.x = plie * 1.9
		var s2 := _st()
		var bl := bas_l * (1.0 if avant else 1.04)
		_loft(s2, [[-ep * 0.1, 0, ep * 0.46, ep * 0.52], [bl * 0.55, 0, ep * 0.36, ep * 0.38], [bl * 0.9, 0, ep * 0.4, ep * 0.42]], _c("pattes"), _c("pattes"), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))
		var pied := _noeud(b, Vector3(0, -bl * 0.9, 0))
		pied.rotation.x = -plie * 0.9
		var s3 := _st()
		if f.get("griffu", false):
			_loft(s3, [[-ep * 0.45, -bl * 0.05, ep * 0.45, bl * 0.06], [ep * 0.35, -bl * 0.05, ep * 0.55, bl * 0.07], [ep * 0.95, -bl * 0.07, ep * 0.4, bl * 0.035]], _c("sabots", "pattes"), _c("sabots", "pattes"))
		else:
			_loft(s3, [[-bl * 0.005, 0, ep * 0.42, ep * 0.44], [bl * 0.12, 0, ep * 0.52, ep * 0.58]], _c("sabots", "pattes"), _c("sabots", "pattes"), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO))
		_mesh(b, s2)
		_mesh(pied, s3)
		pattes.append([h, b, -plie, plie * 1.9, e[2], e[3]])


func _tete(f: Dictionary) -> void:
	var t: Array = f.tete
	var mu: Array = f.museau
	var lt := float(t[0])
	var wt := float(t[1]) * 0.5
	var ht := float(t[2]) * 0.5
	var lm := float(mu[0])
	var wm := float(mu[1]) * 0.5
	var hm := float(mu[2]) * 0.5
	var ct := _c("tete")
	var cm := _c("museau", "tete")
	var bas := _c("menton", "museau") if f.coul.has("menton") else cm
	var st := _st()
	_loft(st, [[-lt * 0.3, 0, wt * 0.55, ht * 0.6], [-lt * 0.05, ht * 0.08, wt * 0.95, ht * 0.98], [lt * 0.3, ht * 0.05, wt, ht], [lt * 0.6, -ht * 0.08, wt * 0.82, ht * 0.8], [lt * 0.75, -ht * 0.2, (wt * 0.6 + wm) * 0.5 + wm * 0.1, (ht * 0.6 + hm) * 0.5]], ct, ct if not f.coul.has("menton") else bas)
	_loft(st, [[lt * 0.72, -ht * 0.2, (wt * 0.6 + wm) * 0.5 + wm * 0.1, (ht * 0.6 + hm) * 0.5], [lt * 0.75 + lm * 0.6, -ht * 0.28, wm, hm], [lt * 0.75 + lm, -ht * 0.3, wm * 0.75, hm * 0.72]], cm, bas)
	var bout := Vector3(0, -ht * 0.3, lt * 0.75 + lm)
	if f.get("groin", false):
		Formes._prim(st, Formes._cyl(wm * 0.95, wm * 0.95, 0.03, 9), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), bout + Vector3(0, 0, 0.01)), Color(str(f.coul.get("truffe", "c98a84"))), 0.0)
		for sg in [-1.0, 1.0]:
			Formes._prim(st, Formes._boite(Vector3(wm * 0.22, wm * 0.4, 0.012)), Transform3D(Basis(), bout + Vector3(sg * wm * 0.36, 0, 0.028)), Color("3a2420"), 0.0)
	else:
		Formes._prim(st, Formes._boite(Vector3(wm * 1.0, hm * 0.6, wm * 0.45)), Transform3D(Basis(), bout + Vector3(0, hm * 0.4, -wm * 0.05)), Color(str(f.coul.get("truffe", "1d1714"))), 0.0)
	# masque du raton et raies du blaireau
	if f.has("masque"):
		_loft(st, [[lt * 0.18, ht * 0.03, wt * 1.03, ht * 0.42], [lt * 0.5, -ht * 0.02, wt * 0.98, ht * 0.4]], Color(str(f.masque)), Color(str(f.masque)))
	if f.has("raies"):
		for sg in [-1.0, 1.0]:
			_loft(st, [[-lt * 0.25, 0, wt * 0.16, ht * 0.34], [lt * 0.3, 0, wt * 0.24, ht * 0.4], [lt * 0.75 + lm * 0.5, -ht * 0.35, wm * 0.3, hm * 0.4]], Color(str(f.raies)), Color(str(f.raies)), Transform3D(Basis(), Vector3(sg * wt * 0.86, ht * 0.12, 0)))
	# yeux
	var oy := Vector3(wt * 0.86, ht * 0.28, lt * 0.42)
	var lum := f.has("yeux")
	var ry := maxf(ht * float(f.get("oeil", 0.2)), 0.008)
	if lum:
		var my := StandardMaterial3D.new()
		my.albedo_color = Color(str(f.yeux))
		my.emission_enabled = true
		my.emission = Color(str(f.yeux))
		my.emission_energy_multiplier = 2.5
		for sg in [-1.0, 1.0]:
			var o := MeshInstance3D.new()
			var oeil := SphereMesh.new()
			oeil.radius = ry * 1.2
			oeil.height = ry * 2.4
			oeil.radial_segments = 6
			oeil.rings = 4
			o.mesh = oeil
			o.material_override = my
			o.position = Vector3(oy.x * sg, oy.y, oy.z)
			tete.add_child(o)
	else:
		for sg in [-1.0, 1.0]:
			Formes._prim(st, Formes._boule(ry, 6, 4), Transform3D(Basis(), Vector3(oy.x * sg, oy.y, oy.z)), Color("15100d"), 0.0)
			Formes._prim(st, Formes._boule(ry * 0.35, 4, 2), Transform3D(Basis(), Vector3((oy.x + ry * 0.7) * sg, oy.y + ry * 0.45, oy.z + ry * 0.45)), Color.WHITE, 0.0)
	# oreilles
	var o: Array = f.get("oreilles", ["rondes", ht * 0.8, ht * 0.6])
	var lo := float(o[1])
	var eo := float(o[2])
	var co := _c("oreilles", "tete")
	for sg in [-1.0, 1.0]:
		var base := Vector3(sg * wt * 0.62, ht * 0.75, lt * 0.02)
		match str(o[0]):
			"longues":
				Formes._prim(st, Formes._cyl(eo * 0.25, eo * 0.5, lo, 6), Transform3D(Basis(Vector3.BACK, -sg * 0.16) * Basis(Vector3.RIGHT, -0.28) * Basis().scaled(Vector3(1, 1, 0.45)), base + Vector3(sg * lo * 0.05, lo * 0.46, -lo * 0.12)), co, 0.0)
				Formes._prim(st, Formes._cyl(eo * 0.1, eo * 0.3, lo * 0.75, 4), Transform3D(Basis(Vector3.BACK, -sg * 0.16) * Basis(Vector3.RIGHT, -0.28) * Basis().scaled(Vector3(1, 1, 0.3)), base + Vector3(sg * lo * 0.05, lo * 0.42, -lo * 0.12 + eo * 0.2)), Color("d8a898"), 0.0)
			"pointues":
				Formes._prim(st, Formes._cyl(0.0, eo * 0.6, lo, 4), Transform3D(Basis(Vector3.BACK, -sg * 0.18) * Basis(Vector3.UP, PI / 4.0) * Basis().scaled(Vector3(1, 1, 0.8)), base + Vector3(0, lo * 0.42, 0)), co, 0.0)
			"feuille":
				Formes._prim(st, Formes._boule(1.0, 6, 4), Transform3D(Basis(Vector3.BACK, sg * -1.0) * Basis().scaled(Vector3(eo * 0.5, lo * 0.55, eo * 0.22)), base + Vector3(sg * lo * 0.42, lo * 0.2, -lt * 0.08)), co, 0.0)
			"tombantes":
				Formes._prim(st, Formes._boule(1.0, 6, 4), Transform3D(Basis(Vector3.BACK, sg * 0.35) * Basis().scaled(Vector3(eo * 0.25, lo * 0.55, eo * 0.55)), base + Vector3(sg * wt * 0.42, -lo * 0.4, 0)), co, 0.0)
			_:
				Formes._prim(st, Formes._boule(lo * 0.5, 7, 4), Transform3D(Basis().scaled(Vector3(1, 1, 0.5)), base + Vector3(0, lo * 0.28, 0)), co, 0.0)
	# bois, cornes, défenses
	if f.get("bois", false):
		for sg in [-1.0, 1.0]:
			var p := Vector3(sg * wt * 0.45, ht * 0.85, lt * 0.05)
			var dirs := [Vector3(sg * 0.5, 0.8, -0.35), Vector3(sg * 0.55, 0.85, 0.1), Vector3(sg * 0.12, 1.0, 0.3)]
			var ep := 0.032
			for d in dirs:
				var q: Vector3 = p + d.normalized() * 0.25
				_branche(st, p, q, ep, ep * 0.75, Color("cbb48a"))
				_branche(st, q, q + Vector3(-sg * 0.03, 0.09, 0.17), ep * 0.7, 0.004, Color("e0d0ac"))
				p = q
				ep *= 0.75
			_branche(st, p, p + Vector3(sg * 0.06, 0.16, 0.05), ep, 0.004, Color("e0d0ac"))
	if f.has("cornes"):
		var K: Array = {"vache": [Vector3(1.0, 0.25, 0.1), Vector3(0.45, 0.9, 0.3), 0.16], "chevre": [Vector3(0.2, 1.0, -0.3), Vector3(0.25, 0.5, -0.9), 0.14], "belier": [Vector3(0.7, 0.4, -0.6), Vector3(0.5, -0.8, -0.2), 0.12]}[str(f.cornes)]
		for sg in [-1.0, 1.0]:
			var p := Vector3(sg * wt * 0.6, ht * 0.8, -lt * 0.02)
			var d1: Vector3 = (K[0] as Vector3).normalized()
			var d2: Vector3 = (K[1] as Vector3).normalized()
			var e1 := float(K[2])
			var ep := wt * 0.24
			var q := p
			for k in 4:
				var d := d1.lerp(d2, k / 3.0).normalized()
				var q2 := q + Vector3(d.x * sg, d.y, d.z) * e1 * 0.62
				_branche(st, q, q2, ep, ep * 0.72, Color("d8ccb0").lerp(Color("5a4a3a"), k / 3.5))
				q = q2
				ep *= 0.72
			if str(f.cornes) == "belier":
				_branche(st, q, q + Vector3(sg * 0.02, -0.02, 0.09), ep, 0.004, Color("5a4a3a"))
	if f.get("defenses", false):
		for sg in [-1.0, 1.0]:
			var p := bout + Vector3(sg * wm * 0.85, -hm * 0.4, -lm * 0.3)
			_branche(st, p, p + Vector3(sg * 0.03, 0.05, 0.05), 0.014, 0.01, Color("efe6d2"))
			_branche(st, p + Vector3(sg * 0.03, 0.05, 0.05), p + Vector3(sg * 0.02, 0.13, 0.05), 0.01, 0.002, Color("efe6d2"))
	if f.has("corne"):
		_branche(st, Vector3(0, ht * 0.8, lt * 0.35), Vector3(0, ht * 0.8 + ht * 2.3, lt * 0.35 + ht * 1.9), ht * 0.3, 0.005, Color(str(f.corne)))
	if f.get("barbiche", false):
		_branche(st, Vector3(0, -ht * 0.7, lt * 0.75 + lm * 0.35), Vector3(0, -ht * 0.7 - lm * 0.9, lt * 0.75 + lm * 0.2), wm * 0.35, 0.004, _c("ventre"))
	if f.coul.has("toupet"):
		Formes._prim(st, Formes._boule(wt * 0.6, 6, 3), Transform3D(Basis().scaled(Vector3(1, 0.7, 1)), Vector3(0, ht * 0.95, lt * 0.15)), _c("toupet"), 0.1)
	_mesh(tete, st)


static func _branche(st: SurfaceTool, a: Vector3, b: Vector3, ra: float, rb: float, c: Color) -> void:
	var d := b - a
	var l := d.length()
	var y := d / l
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	Formes._prim(st, Formes._cyl(rb, ra, l, 5), Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5), c, 0.0)


# ================================================================ oiseaux de basse-cour
func _oiseau() -> void:
	var f := forme
	var L := float(f.L)
	var P := float(f.P)
	var W := float(f.larg) * 0.5
	var D := float(f.get("D", W * 1.05))
	hauteur = P + D * 2.0 + float(f.cou[0]) * 0.8
	corps = _noeud(self, Vector3.ZERO)
	var yc := P + D
	var st := _st()
	_loft(st, [[-L * 0.5, yc + D * 0.45, W * 0.35, D * 0.25], [-L * 0.28, yc + D * 0.15, W * 0.8, D * 0.7], [0, yc, W, D], [L * 0.28, yc + D * 0.05, W * 0.85, D * 0.9], [L * 0.45, yc + D * 0.3, W * 0.45, D * 0.5]], _c("corps"), _c("ventre"))
	_mesh(corps, st)
	queue = _noeud(corps, Vector3(0, yc + D * 0.5, -L * 0.42))
	var sq := _st()
	var q: Array = f.queue
	if str(q[0]) == "roue":
		for k in 9:
			var a := lerpf(-1.25, 1.25, k / 8.0)
			Formes._prim(sq, Formes._boite(Vector3(float(q[1]) * 0.28, float(q[1]), 0.02)), Transform3D(Basis(Vector3.BACK, -a) * Basis(Vector3.RIGHT, -0.35), Vector3(sin(a), cos(a), 0) * float(q[1]) * 0.5), _c("queue").lightened(0.06 * (k % 2)), 0.0)
			Formes._prim(sq, Formes._boite(Vector3(float(q[1]) * 0.28, float(q[1]) * 0.12, 0.024)), Transform3D(Basis(Vector3.BACK, -a) * Basis(Vector3.RIGHT, -0.35), Vector3(sin(a), cos(a), 0) * float(q[1]) * 0.94), _c("bout", "queue"), 0.0)
	else:
		for k in 3:
			Formes._prim(sq, Formes._boite(Vector3(0.03 + W * 0.25, float(q[1]), 0.025)), Transform3D(Basis(Vector3.BACK, (k - 1) * 0.3) * Basis(Vector3.RIGHT, -float(q[2])), Vector3((1 - k) * W * 0.2, float(q[1]) * 0.35, -float(q[1]) * 0.25)), _c("queue").darkened(0.05 * k), 0.0)
	_mesh(queue, sq)
	for sg in [-1.0, 1.0]:
		var a := _noeud(corps, Vector3(sg * W * 0.86, yc + D * 0.45, L * 0.12))
		var sa := _st()
		_loft(sa, [[-L * 0.5, -D * 0.5, 0.01, D * 0.12], [-L * 0.3, -D * 0.45, W * 0.16, D * 0.42], [0, -D * 0.35, W * 0.2, D * 0.55], [L * 0.1, -D * 0.25, W * 0.08, D * 0.3]], _c("ailes"), _c("ailes").darkened(0.1))
		_mesh(a, sa)
		ailes.append(a)
		var h := _noeud(corps, Vector3(sg * W * 0.45, P + D * 0.2, 0))
		var sp := _st()
		var ep := float(f.get("patte", 0.014))
		Formes._prim(sp, Formes._cyl(ep * 1.6, ep, D * 0.45, 5), Transform3D(Basis(), Vector3(0, -D * 0.15, 0)), _c("ventre"), 0.0)
		_mesh(h, sp)
		var b := _noeud(h, Vector3(0, -D * 0.2, 0))
		var sb := _st()
		Formes._prim(sb, Formes._cyl(ep, ep, P, 5), Transform3D(Basis(), Vector3(0, -P * 0.5, 0)), _c("pattes"), 0.0)
		if f.get("palme", false):
			Formes._prim(sb, Formes._boite(Vector3(ep * 7.0, ep * 0.7, ep * 7.0)), Transform3D(Basis(Vector3.UP, PI / 4.0), Vector3(0, -P + ep * 0.4, ep * 3.0)), _c("pattes"), 0.0)
		else:
			for k in 4:
				var an := [-0.5, 0.0, 0.5, PI][k] as float
				Formes._prim(sb, Formes._boite(Vector3(ep, ep, ep * 6.0)), Transform3D(Basis(Vector3.UP, an), Vector3(sin(an), 0, cos(an)) * ep * 3.0 + Vector3(0, -P + ep * 0.5, 0)), _c("pattes"), 0.0)
		_mesh(b, sb)
		pattes.append([h, b, 0.0, 0.0, 0.0 if sg > 0 else PI, 0.0 if sg > 0 else PI])
	var co: Array = f.cou
	cou = _noeud(corps, Vector3(0, yc + D * 0.45, L * 0.36))
	cou.rotation.x = -deg_to_rad(float(co[1]))
	var sc := _st()
	_loft(sc, [[-float(co[0]) * 0.2, 0, float(co[2]) * 0.55, float(co[2]) * 0.6], [float(co[0]) * 0.5, 0, lerpf(float(co[2]), float(co[3]), 0.6) * 0.5, lerpf(float(co[2]), float(co[3]), 0.6) * 0.5], [float(co[0]), 0, float(co[3]) * 0.5, float(co[3]) * 0.5]], _c("cou"), _c("cou"))
	if f.coul.has("collier"):
		_loft(sc, [[float(co[0]) * 0.5, 0, float(co[3]) * 0.62, float(co[3]) * 0.62], [float(co[0]) * 0.6, 0, float(co[3]) * 0.6, float(co[3]) * 0.6]], _c("collier"), _c("collier"))
	_mesh(cou, sc)
	tete = _noeud(cou, Vector3(0, 0, float(co[0])))
	tete.rotation.x = deg_to_rad(float(co[1]))
	var rt := float(f.tete)
	var s := _st()
	Formes._prim(s, Formes._boule(rt, 7, 5), Transform3D(Basis().scaled(Vector3(0.9, 1, 1.15)), Vector3(0, rt * 0.25, rt * 0.2)), _c("tete"), 0.0)
	var bec: Array = f.bec
	if str(bec[0]) == "plat":
		_loft(s, [[rt * 1.0, rt * 0.15, rt * 0.5, rt * 0.3], [rt * 1.0 + float(bec[1]) * 0.6, rt * 0.02, rt * 0.55, rt * 0.16], [rt * 1.0 + float(bec[1]), 0, rt * 0.5, rt * 0.1]], _c("bec"), _c("bec"))
	else:
		_branche(s, Vector3(0, rt * 0.2, rt * 1.1), Vector3(0, rt * 0.02, rt * 1.1 + float(bec[1])), rt * 0.35, 0.003, _c("bec"))
	for sg in [-1.0, 1.0]:
		Formes._prim(s, Formes._boule(rt * 0.17, 5, 3), Transform3D(Basis(), Vector3(sg * rt * 0.82, rt * 0.45, rt * 0.55)), Color("15100d"), 0.0)
	if f.coul.has("crete"):
		for k in 4:
			Formes._prim(s, Formes._boite(Vector3(rt * 0.22, rt * [0.6, 0.9, 0.75, 0.5][k], rt * 0.36)), Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(0, rt * 1.3, rt * (0.75 - k * 0.38))), _c("crete"), 0.0)
		for sg in [-1.0, 1.0]:
			Formes._prim(s, Formes._boule(rt * 0.28, 5, 3), Transform3D(Basis().scaled(Vector3(0.6, 1.4, 0.7)), Vector3(sg * rt * 0.25, -rt * 0.65, rt * 1.0)), _c("crete"), 0.0)
	if f.coul.has("caroncule"):
		_branche(s, Vector3(0, rt * 0.5, rt * 1.1), Vector3(rt * 0.2, -rt * 1.1, rt * 1.5), rt * 0.24, rt * 0.1, _c("caroncule"))
		Formes._prim(s, Formes._boule(rt * 0.6, 6, 4), Transform3D(Basis().scaled(Vector3(0.6, 1.5, 0.6)), Vector3(0, -rt * 1.2, rt * 0.6)), _c("caroncule"), 0.0)
	_mesh(tete, s)


# ================================================================ poissons
func _poisson() -> void:
	var f := forme
	var L := float(f.L)
	var W := float(f.larg) * 0.5
	var D := float(f.get("D", W * 1.7))
	hauteur = D * 2.0
	corps = _noeud(self, Vector3.ZERO)
	var st := _st()
	_loft(st, [[L * 0.5, 0, W * 0.2, D * 0.18], [L * 0.38, 0, W * 0.7, D * 0.65], [L * 0.12, D * 0.05, W, D], [-L * 0.15, 0, W * 0.75, D * 0.78], [-L * 0.38, 0, W * 0.25, D * 0.28]], _c("corps"), _c("ventre"))
	Formes._prim(st, Formes._boite(Vector3(0.006, D * 0.8, L * 0.22)), Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0, D * 1.05, -L * 0.02)), _c("nageoires"), 0.0)
	for sg in [-1.0, 1.0]:
		Formes._prim(st, Formes._boite(Vector3(D * 0.7, 0.006, L * 0.12)), Transform3D(Basis(Vector3.BACK, -sg * 0.6), Vector3(sg * W * 1.1, -D * 0.4, L * 0.16)), _c("nageoires"), 0.0)
		Formes._prim(st, Formes._boule(maxf(0.006, D * 0.13), 5, 3), Transform3D(Basis(), Vector3(sg * W * 0.62, D * 0.15, L * 0.38)), Color("15100d"), 0.0)
	_mesh(corps, st)
	queue = _noeud(corps, Vector3(0, 0, -L * 0.37))
	var sq := _st()
	for sg in [-1.0, 1.0]:
		Formes._prim(sq, Formes._boite(Vector3(0.006, D * 0.95, L * 0.1)), Transform3D(Basis(Vector3.RIGHT, sg * 0.6), Vector3(0, sg * D * 0.4, -L * 0.08)), _c("nageoires"), 0.0)
	_mesh(queue, sq)


# ================================================================ animation
## allure : 0 arrêt, 1 marche, 2 course, 3 nage, 4 en boule (hérisson) ; `coup` : coup de tête (morsure, bec).
func animer(delta: float, allure: int, coup := false) -> void:
	_t += delta
	var type := str(forme.get("type", "quadrupede"))
	if type == "poisson":
		_phase += delta * (5.0 + 9.0 * int(allure > 0))
		corps.rotation.y = sin(_phase) * 0.12
		queue.rotation.y = -sin(_phase - 0.8) * 0.55
		return
	if forme.has("piquants"):
		_enroule = move_toward(_enroule, 1.0 if allure == 4 else 0.0, delta * 3.0)
		corps.scale = Vector3(1.0, 1.0, 1.0).lerp(Vector3(1.12, 1.18, 0.74), _enroule)
		cou.scale = Vector3.ONE * lerpf(1.0, 0.05, _enroule)
		for p in pattes:
			(p[0] as Node3D).visible = _enroule < 0.6
		allure = 0 if allure == 4 else allure
	var cadence := [0.0, 7.0, 13.0, 8.0][allure] as float
	_phase += delta * cadence / sqrt(maxf(hauteur, 0.2))
	_amp = move_toward(_amp, [0.0, 0.42, 0.8, 0.5][allure], delta * 3.0)
	var galop := allure == 2
	var saute: bool = forme.get("saute", false) and allure > 0
	for i in pattes.size():
		var p: Array = pattes[i]
		var ph := _phase + (float(p[5]) if galop or saute else float(p[4]))
		if saute:
			ph = _phase + (0.0 if i in [1, 3] else PI * 0.8)
		var s := sin(ph)
		(p[0] as Node3D).rotation.x = float(p[2]) + s * _amp
		(p[1] as Node3D).rotation.x = float(p[3]) + maxf(0.0, cos(ph)) * _amp * 1.1
	var lev := absf(sin(_phase)) * _amp * hauteur
	corps.position.y = lev * (0.35 if saute else 0.045)
	corps.rotation.x = sin(_phase + 0.6) * _amp * (0.16 if galop or saute else 0.02)
	# tête : broute ou picore de temps en temps à l'arrêt, balance en marchant
	var cycle := fmod(_t + float(get_instance_id() % 7), 11.0)
	var veut: bool = allure == 0 and forme.get("broute", false) and cycle < 6.0
	_broute = move_toward(_broute, 1.0 if veut else 0.0, delta * 1.6)
	if coup and _coup <= 0.0:
		_coup = 0.5
	_coup = maxf(0.0, _coup - delta)
	var c := sin((1.0 - _coup / 0.5) * PI) if _coup > 0.0 else 0.0
	var ang := deg_to_rad(float(forme.cou[1]))
	var bas := _broute * (ang + float(forme.get("descend", 0.75)))
	var pic := absf(sin(_t * 5.0)) * 0.25 * _broute if type == "oiseau" else sin(_t * 3.0) * 0.05 * _broute
	cou.rotation.x = -ang + bas + pic + c * 0.6 + sin(_phase * (2.0 if type == "oiseau" else 1.0)) * _amp * 0.12
	tete.rotation.x = ang + deg_to_rad(float(forme.get("port", 12 if type != "oiseau" else 0))) - bas * 0.55 + c * 0.3
	tete.rotation.y = sin(_t * 0.7) * 0.35 * (1.0 - _broute) * (1.0 if allure == 0 else 0.25)
	corps.position.z = c * 0.22 * hauteur
	if queue:
		queue.rotation.y = sin(_t * (9.0 if forme.get("remue", false) else 2.2)) * (0.45 if forme.get("remue", false) else 0.22)
	for i in ailes.size():
		var bat := sin(_t * 26.0) * 0.8 + 0.7 if galop else 0.0
		(ailes[i] as Node3D).rotation.z = bat * (1.0 if i == 1 else -1.0)
