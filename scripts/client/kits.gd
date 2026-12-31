class_name Kits
extends RefCounted
## Pièces et matières des kits de Quaternius (CC0), préparées par outils/kits_quaternius.py : un seul matériau pour tout.
## Une forme est un tableau [sommets, normales, dépliage, couleurs, triangles] ; la matière est dans la transparence des couleurs.
##   Kits.piece("Barrel")                        une pièce du kit
##   var a := Kits.Assemblage.new()              plusieurs pièces en un seul modèle
##   a.piece("Prop_Crate", Transform3D(...)); a.boite(...); a.maillage()

const DOSSIER := "res://modeles/kits/"
enum { UNI, BOIS, PIERRE_TAILLEE, APPAREIL, BRIQUE, MOELLONS, ENDUIT, TUILES, FERRONNERIE, VIGNE, PLANCHES, CHAUME, MEUBLE, METAL, TOILE, POTERIE }

static var _P := {}                 # nom -> {v, n, u, c, i, s}
static var _octets := PackedByteArray()
static var _tete := {}
static var _moyennes := []
static var _mat: ShaderMaterial
static var _ombre: StandardMaterial3D
static var _maillages := {}


static func disponible() -> bool:
	return FileAccess.file_exists(DOSSIER + "pieces.gz")


static func _lire() -> void:
	if not _tete.is_empty() or not disponible():
		return
	var b := FileAccess.get_file_as_bytes(DOSSIER + "pieces.gz").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var n := b.decode_u32(0)
	var d: Dictionary = JSON.parse_string(b.slice(4, 4 + n).get_string_from_utf8())
	_octets = b.slice(4 + n)
	_tete = d.pieces
	_moyennes = d.moyennes.map(func(c): return Color8(int(c[0]), int(c[1]), int(c[2])))


static func moyenne(couche: int) -> Color:
	_lire()
	return _moyennes[couche]


static func existe(nom: String) -> bool:
	_lire()
	return _tete.has(nom)


static func piece(nom: String) -> Dictionary:
	if not _P.has(nom):
		_lire()
		var e: Dictionary = _tete[nom]
		var tr := func(k: String) -> PackedByteArray: return _octets.slice(int(e[k][0]), int(e[k][1]))
		var v: PackedVector3Array = tr.call("v").to_vector3_array()
		var seg: Array = e.s.map(func(s): return [int(s[0]), int(s[1]), int(s[2])])
		var c := PackedColorArray()
		if e.has("c"):
			c = tr.call("c").to_color_array()
		_P[nom] = {"v": v, "n": tr.call("n").to_vector3_array(), "u": tr.call("u").to_vector2_array(), "c": c, "i": tr.call("i").to_int32_array(), "s": seg}
	return _P[nom]


## La couleur d'un sommet : sa teinte (à moitié, pour pouvoir aussi éclaircir : jusqu'à 2), et sa matière dans la transparence.
static func couleur(teinte: Color, couche: int) -> Color:
	return Color(teinte.r * 0.5, teinte.g * 0.5, teinte.b * 0.5, couche * 16.0 / 255.0)


static func materiau() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load(DOSSIER + "kits.gdshader")
		_mat.set_shader_parameter("matieres", load(DOSSIER + "matieres.webp"))
		_mat.set_shader_parameter("reliefs", load(DOSSIER + "reliefs.webp"))
	return _mat


## Pour ce qui ne sert qu'aux ombres.
static func materiau_ombre() -> StandardMaterial3D:
	if _ombre == null:
		_ombre = StandardMaterial3D.new()
		_ombre.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _ombre


## Une pièce seule, en maillage partagé (tonneau, caisse…).
static func maillage(nom: String, teintes := {}) -> Mesh:
	var cle := nom + str(teintes)
	if not _maillages.has(cle):
		var a := Assemblage.new()
		a.piece(nom, Transform3D(), teintes)
		_maillages[cle] = a.maillage()
	return _maillages[cle]


## Plusieurs pièces et formes simples en un seul modèle.
class Assemblage:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var u := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()
	var autres := {}                # matière (Material) -> Assemblage : les surfaces des modèles ajoutés par les joueurs (MesModeles)

	## teintes : {matière: couleur} ; echanges : {matière: autre matière} (des moellons deviennent des briques…).
	func piece(nom: String, t: Transform3D, teintes := {}, echanges := {}) -> void:
		var p := Kits.piece(nom)
		var base := v.size()
		v.append_array(t * (p.v as PackedVector3Array))
		var b := t.basis
		if b.determinant() < 0.0 or not is_equal_approx(b.x.length_squared(), b.y.length_squared()) or not is_equal_approx(b.x.length_squared(), b.z.length_squared()):
			b = b.inverse().transposed()
		n.append_array(Transform3D(b.orthonormalized() if b.is_conformal() else b, Vector3.ZERO) * (p.n as PackedVector3Array))
		u.append_array(p.u)
		var propres := (p.c as PackedColorArray)
		for s in p.s:
			var couche: int = echanges.get(s[0], s[0])
			var col := Kits.couleur(teintes.get(s[0], Color.WHITE), couche)
			var bloc := PackedColorArray()
			bloc.resize(s[2] - s[1])
			bloc.fill(col)
			if not propres.is_empty():
				for k in bloc.size():
					var q := propres[s[1] + k]
					bloc[k] = Color(col.r * q.r, col.g * q.g, col.b * q.b, col.a)
			c.append_array(bloc)
		_triangles(p.i, base, t.basis.determinant() < 0.0)

	func _triangles(idx: PackedInt32Array, base: int, retourne := false) -> void:
		var d := i.size()
		i.resize(d + idx.size())
		for k in idx.size():
			i[d + k] = idx[k] + base
		if retourne:
			for k in range(d, i.size(), 3):
				var q := i[k]
				i[k] = i[k + 1]
				i[k + 1] = q

	## Une forme déjà faite : [sommets, normales, dépliage, couleurs, triangles].
	func forme(f: Array, t := Transform3D()) -> void:
		var base := v.size()
		v.append_array(t * (f[0] as PackedVector3Array))
		n.append_array(Transform3D(t.basis, Vector3.ZERO) * (f[1] as PackedVector3Array))
		u.append_array(f[2])
		c.append_array(f[3])
		_triangles(f[4], base)

	## Les morceaux d'un modèle ajouté : [{mat: Material ou null (matières du jeu), f: forme}, …]
	func ajout(parts: Array, t := Transform3D()) -> void:
		for p in parts:
			if p.mat == null:
				forme(p.f, t)
			else:
				if not autres.has(p.mat):
					autres[p.mat] = Assemblage.new()
				autres[p.mat].forme(p.f, t)

	## Tout le contenu d'un autre assemblage.
	func absorber(b: Assemblage, t := Transform3D()) -> void:
		if not b.v.is_empty():
			forme(b.en_forme(), t)
		for m in b.autres:
			if not autres.has(m):
				autres[m] = Assemblage.new()
			autres[m].forme(b.autres[m].en_forme(), t)

	func vide() -> bool:
		return v.is_empty() and autres.is_empty()

	func triangles() -> int:
		var nb := i.size() / 3
		for m in autres:
			nb += autres[m].i.size() / 3
		return nb

	func boite_englobante() -> AABB:
		var b := AABB()
		var premier := true
		for a in [self] + autres.values():
			for q in a.v:
				b = AABB(q, Vector3.ZERO) if premier else b.expand(q)
				premier = false
		return b

	## Coupe tout ce qui dépasse x = xmax (les triangles à cheval sont taillés, matière et relief compris).
	func couper(xmax: float) -> void:
		tailler([Vector4(1, 0, 0, xmax)])

	## Ne garde que ce qui est du bon côté de tous ces plans (x, y, z : la normale ; w : la distance ; gardé si n·p <= w).
	func tailler(plans: Array) -> void:
		for m in autres:
			autres[m].tailler(plans)
		var nb := v.size()
		var dehors := PackedByteArray()                # un bit par plan
		dehors.resize(nb)
		for q in plans.size():
			var P: Vector4 = plans[q]
			var no := Vector3(P.x, P.y, P.z)
			var bit := 1 << q
			for s in nb:
				if no.dot(v[s]) > P.w:
					dehors[s] |= bit
		var neuf := PackedInt32Array()
		neuf.resize(nb)
		neuf.fill(-1)
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var U := PackedVector2Array()
		var C := PackedColorArray()
		var I := PackedInt32Array()
		for f in range(0, i.size(), 3):
			var a := i[f]
			var b := i[f + 1]
			var d := i[f + 2]
			if dehors[a] & dehors[b] & dehors[d]:
				continue
			if dehors[a] | dehors[b] | dehors[d] == 0:
				for s in [a, b, d]:
					if neuf[s] < 0:
						neuf[s] = V.size()
						V.append(v[s])
						N.append(n[s])
						U.append(u[s])
						C.append(c[s])
					I.append(neuf[s])
				continue
			var garde := [[v[a], n[a], u[a]], [v[b], n[b], u[b]], [v[d], n[d], u[d]]]
			for P: Vector4 in plans:
				var no := Vector3(P.x, P.y, P.z)
				var suite := []
				for k in garde.size():
					var g0: Array = garde[k]
					var g1: Array = garde[(k + 1) % garde.size()]
					var d0: float = no.dot(g0[0]) - P.w
					var d1: float = no.dot(g1[0]) - P.w
					if d0 <= 0.0:
						suite.append(g0)
					if (d0 <= 0.0) != (d1 <= 0.0):
						var r := d0 / (d0 - d1)
						suite.append([(g0[0] as Vector3).lerp(g1[0], r), (g0[1] as Vector3).lerp(g1[1], r).normalized(), (g0[2] as Vector2).lerp(g1[2], r)])
				garde = suite
				if garde.size() < 3:
					break
			if garde.size() < 3:
				continue
			var base := V.size()
			for g in garde:
				V.append(g[0])
				N.append(g[1])
				U.append(g[2])
				C.append(c[a])
			for k in range(1, garde.size() - 1):
				I.append_array([base, base + k, base + k + 1])
		v = V
		n = N
		u = U
		c = C
		i = I

	func en_forme() -> Array:
		return [v, n, u, c, i]

	## Quadrilatère p0 p1 p2 p3 (dans le sens des aiguilles, vu de devant), dépliage uv de chaque coin.
	func quad(p: Array, uv: Array, couche: int, teinte := Color.WHITE) -> void:
		var base := v.size()
		var o: Vector3 = p[0]
		var nor: Vector3 = (p[2] - o).cross(p[1] - o)
		if nor.length_squared() < 1e-10:
			nor = (p[3] - o).cross(p[2] - o)
		nor = nor.normalized()
		var col := Kits.couleur(teinte, couche)
		for k in 4:
			v.append(p[k])
			n.append(nor)
			u.append(uv[k])
			c.append(col)
		for k in [0, 1, 2, 0, 2, 3]:
			i.append(base + k)

	## Quadrilatère d'un mur ou d'un sol : la matière garde partout la même échelle (2 m par image).
	func pan(p: Array, axe_u: Vector3, axe_v: Vector3, couche: int, teinte := Color.WHITE, ech := 0.5) -> void:
		quad(p, p.map(func(q: Vector3): return Vector2(q.dot(axe_u), q.dot(axe_v)) * ech), couche, teinte)

	## Une pièce de bois équarrie : le fil suit sa longueur. sombre : la bande de bois foncé.
	func poutre(taille: Vector3, t: Transform3D, sombre := false, teinte := Color.WHITE, decal := 0.0) -> void:
		var d := taille * 0.5
		var axes := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
		var L := 0 if taille.x >= taille.y and taille.x >= taille.z else (1 if taille.y >= taille.z else 2)
		var v0 := 0.32 if sombre else 0.02
		for a in 3:
			for sg in [-1.0, 1.0]:
				var na: Vector3 = axes[a] * sg
				var e1: Vector3 = axes[(a + 1) % 3]
				var e2: Vector3 = na.cross(e1)
				var h1: float = d[(a + 1) % 3]
				var h2: float = absf(d.dot(e2.abs()))
				var o: Vector3 = na * d[a]
				var p := [o - e1 * h1 - e2 * h2, o - e1 * h1 + e2 * h2, o + e1 * h1 + e2 * h2, o + e1 * h1 - e2 * h2]
				var uv := []
				var long := (a + 1) % 3 == L
				var bout := a == L
				for q: Vector3 in p:
					var x := q.dot(e1) + h1
					var y := q.dot(e2) + h2
					if bout:
						uv.append(Vector2(0.17 + 0.14 * x / maxf(h1 * 2.0, 0.01), 0.635 + 0.14 * y / maxf(h2 * 2.0, 0.01)))
					elif long:
						uv.append(Vector2(x * 0.5 + decal, v0 + minf(y * 0.5, 0.27)))
					else:
						uv.append(Vector2(y * 0.5 + decal, v0 + minf(x * 0.5, 0.27)))
				quad(p.map(func(q): return t * q), uv, Kits.BOIS, teinte)

	## Une boîte de pierre, de brique ou d'enduit : la matière est posée d'après la place dans le monde, donc sans raccord.
	func boite(taille: Vector3, t: Transform3D, couche: int, teinte := Color.WHITE, dessous := false) -> void:
		var d := taille * 0.5
		for f in [[Vector3.RIGHT, Vector3.FORWARD, d.x, d.z, d.y], [Vector3.LEFT, Vector3.BACK, d.x, d.z, d.y], [Vector3.BACK, Vector3.RIGHT, d.z, d.x, d.y], [Vector3.FORWARD, Vector3.LEFT, d.z, d.x, d.y]]:
			var na: Vector3 = f[0]
			var e: Vector3 = f[1]
			var p := [na * f[2] - e * f[3] + Vector3.UP * f[4], na * f[2] + e * f[3] + Vector3.UP * f[4], na * f[2] + e * f[3] - Vector3.UP * f[4], na * f[2] - e * f[3] - Vector3.UP * f[4]]
			var w: Array = p.map(func(q): return t * q)
			pan(w, (t.basis * e).normalized(), -(t.basis * Vector3.UP).normalized(), couche, teinte)
		for sg in ([1.0, -1.0] if dessous else [1.0]):
			var p2 := [Vector3(-d.x, d.y * sg, -d.z * sg), Vector3(d.x, d.y * sg, -d.z * sg), Vector3(d.x, d.y * sg, d.z * sg), Vector3(-d.x, d.y * sg, d.z * sg)]
			pan(p2.map(func(q): return t * q), (t.basis * Vector3.RIGHT).normalized(), (t.basis * Vector3.BACK).normalized(), couche, teinte)

	## Un seul matériau (Kits.materiau()) ; avec des matières de joueurs, chaque surface porte la sienne (méta « matieres »).
	func maillage() -> ArrayMesh:
		var m := ArrayMesh.new()
		if not v.is_empty():
			_surface(m)
		if not autres.is_empty():
			m.set_meta("matieres", true)
			if not v.is_empty():
				m.surface_set_material(0, Kits.materiau())
			for mat in autres:
				if autres[mat].v.is_empty():
					continue
				autres[mat]._surface(m, mat is BaseMaterial3D and (mat as BaseMaterial3D).normal_enabled)
				m.surface_set_material(m.get_surface_count() - 1, mat)
		return m

	func _surface(m: ArrayMesh, tangentes := false) -> void:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = u
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = i
		if tangentes:
			var st := SurfaceTool.new()
			st.create_from_arrays(a)
			st.generate_tangents()
			a = st.commit_to_arrays()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


## Un modèle du jeu fait par le code (Formes), avec les matières des kits.
static func habille(m: Mesh, cle: String) -> Mesh:
	if not _maillages.has("jeu " + cle):
		var a := Assemblage.new()
		a.forme(habiller(m.surface_get_arrays(0)))
		_maillages["jeu " + cle] = a.maillage()
	return _maillages["jeu " + cle]


# ================================================================ habiller une forme simple
## Une forme dessinée par le code (couleurs de sommets, sans dépliage) reçoit la matière qui ressemble à sa couleur :
## le bois prend du bois, la pierre de la pierre… et sa teinte d'origine est gardée.
static func habiller(t: Array) -> Array:
	var v: PackedVector3Array = t[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = t[Mesh.ARRAY_NORMAL]
	var col: PackedColorArray = t[Mesh.ARRAY_COLOR]
	var idx := PackedInt32Array()
	if t[Mesh.ARRAY_INDEX] != null:
		idx = t[Mesh.ARRAY_INDEX]
	else:
		idx.resize(v.size())
		for k in v.size():
			idx[k] = k
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var U := PackedVector2Array()
	var C := PackedColorArray()
	var nb := idx.size()
	V.resize(nb)
	N.resize(nb)
	U.resize(nb)
	C.resize(nb)
	var I := PackedInt32Array()
	I.resize(nb)
	var memo := {}
	for k in range(0, nb, 3):
		var p := [v[idx[k]], v[idx[k + 1]], v[idx[k + 2]]]
		var c0 := col[idx[k]]
		var cle := c0.to_rgba32()
		if not memo.has(cle):
			memo[cle] = matiere_de(c0)
		var mt: Array = memo[cle]
		var couche: int = mt[0]
		var nor: Vector3 = n[idx[k]]
		# la plus longue des arêtes à angle droit donne le fil du bois
		var fil := Vector3.RIGHT
		var au_droit: Vector3 = p[0]
		var pire := 2.0
		for a in 3:
			var e1: Vector3 = (p[(a + 1) % 3] - p[a])
			var e2: Vector3 = (p[(a + 2) % 3] - p[a])
			var droit := absf(e1.normalized().dot(e2.normalized()))
			if droit < pire:
				pire = droit
				fil = e1 if e1.length_squared() >= e2.length_squared() else e2
				au_droit = p[a]
		fil = fil.normalized()
		var trav := nor.cross(fil).normalized()
		for a in 3:
			var q: Vector3 = p[a]
			var uv: Vector2
			if couche == BOIS:
				uv = Vector2(q.dot(fil) * 0.5, 0.03 + minf(absf((q - au_droit).dot(trav)) * 0.5, 0.26))
			elif couche == PLANCHES:
				uv = Vector2(q.dot(fil), q.dot(trav)) * 0.5
			elif absf(nor.y) > 0.75:
				uv = Vector2(q.x, q.z) * 0.5
			else:
				var hz := Vector3(-nor.z, 0.0, nor.x).normalized()
				uv = Vector2(-q.dot(hz), -q.dot(nor.cross(hz).normalized() * signf(nor.cross(hz).y))) * 0.5
			V[k + a] = q
			N[k + a] = n[idx[k + a]]
			U[k + a] = uv
			C[k + a] = mt[1]
			I[k + a] = k + a
	return [V, N, U, C, I]


static func matiere_de(c: Color) -> Array:
	_lire()
	var s := c.s
	var h := c.h
	var couche := UNI
	if s < 0.2 and c.v > 0.3 and c.v < 0.78:
		couche = APPAREIL
	elif h > 0.015 and h < 0.12 and s >= 0.2 and c.v < 0.72:
		couche = BRIQUE if (h < 0.045 and s > 0.5 and c.v > 0.5) else BOIS
	elif h >= 0.1 and h < 0.16 and s > 0.4:
		couche = CHAUME
	elif s < 0.3 and c.v >= 0.78 and h < 0.17 and h > 0.05:
		couche = ENDUIT
	if couche == UNI:
		return [UNI, couleur(c, UNI)]
	var m: Color = _moyennes[couche]
	return [couche, couleur(Color(minf(c.r / m.r, 1.9), minf(c.g / m.g, 1.9), minf(c.b / m.b, 1.9)), couche)]
