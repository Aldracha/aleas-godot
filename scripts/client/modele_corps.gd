class_name ModeleCorps
extends RefCounted
## Personnage modelé : les pavés deviennent un corps avec de vrais volumes (épaules, taille, mollets, visage avec nez,
## mains, pieds). Chaque pièce garde le DÉPLIAGE du gabarit Minecraft : les calques peints (docs/apparence.md) servent
## tels quels, et le squelette comme les animations ne changent pas. Tout est calculé, aucun fichier 3D.
## Unités : pixels de skin (1 px = Personnage.PX mètres). t va de 0 (haut du membre) à 1 (bas).

const TETE := 0.8              # la tête est réduite : moins « gros cube », proportions plus humaines
const HAUTEUR := 24.0 + 0.7 + 8.0 * TETE      # du sol au sommet du crâne, en pixels

## [t, demi-largeur, demi-profondeur, décalage en profondeur]
const PROFILS := {
	"corps_m": [[0.0, 2.9, 1.3, -0.15], [0.07, 3.8, 1.7, -0.1], [0.2, 4.1, 2.1, 0.0], [0.36, 3.95, 2.05, 0.0], [0.55, 3.45, 1.8, 0.0], [0.68, 3.25, 1.7, 0.05], [0.85, 3.5, 1.9, 0.0], [1.0, 3.55, 1.85, -0.05]],
	"corps_f": [[0.0, 2.8, 1.25, -0.15], [0.07, 3.55, 1.6, -0.1], [0.2, 3.75, 1.8, 0.0], [0.36, 3.5, 1.75, 0.0], [0.56, 2.85, 1.5, 0.05], [0.66, 2.95, 1.55, 0.05], [0.85, 3.7, 1.95, -0.05], [1.0, 3.95, 2.0, -0.1]],
	"bras_m": [[0.0, 0.8, 0.85, -0.05], [0.05, 1.28, 1.35, -0.05], [0.13, 1.56, 1.66, 0.0], [0.3, 1.46, 1.6, 0.05], [0.45, 1.28, 1.35, 0.0], [0.5, 1.25, 1.3, 0.0], [0.6, 1.36, 1.45, 0.05], [0.72, 1.12, 1.2, 0.05], [0.8, 0.86, 0.95, 0.05], [0.86, 0.82, 1.2, 0.15], [0.94, 0.66, 1.22, 0.15], [1.0, 0.46, 0.95, 0.1]],
	"bras_f": [[0.0, 0.7, 0.75, -0.05], [0.05, 1.06, 1.12, -0.05], [0.13, 1.26, 1.34, 0.0], [0.3, 1.2, 1.3, 0.03], [0.45, 1.1, 1.15, 0.0], [0.5, 1.08, 1.12, 0.0], [0.6, 1.15, 1.22, 0.03], [0.72, 0.96, 1.02, 0.03], [0.8, 0.74, 0.82, 0.03], [0.86, 0.7, 1.04, 0.12], [0.94, 0.56, 1.04, 0.12], [1.0, 0.4, 0.8, 0.1]],
	"jambe_m": [[0.0, 1.95, 2.0, 0.0], [0.1, 2.0, 2.1, 0.0], [0.28, 1.75, 1.85, 0.05], [0.44, 1.4, 1.5, 0.1], [0.5, 1.35, 1.45, 0.1], [0.6, 1.5, 1.62, -0.15], [0.74, 1.2, 1.28, -0.1], [0.85, 0.92, 1.02, 0.0], [0.9, 0.98, 1.35, 0.25], [0.95, 1.08, 1.95, 0.75], [1.0, 1.12, 2.15, 0.9]],
	"jambe_f": [[0.0, 2.0, 2.05, -0.05], [0.1, 2.02, 2.12, -0.05], [0.28, 1.68, 1.8, 0.0], [0.44, 1.28, 1.38, 0.08], [0.5, 1.22, 1.32, 0.08], [0.6, 1.36, 1.48, -0.15], [0.74, 1.08, 1.15, -0.1], [0.85, 0.8, 0.9, 0.0], [0.9, 0.86, 1.2, 0.2], [0.95, 0.96, 1.75, 0.65], [1.0, 1.0, 1.95, 0.8]],
	"tete_m": [[0.0, 2.55, 2.9, -0.1], [0.12, 3.05, 3.5, -0.1], [0.35, 3.2, 3.75, -0.1], [0.55, 3.12, 3.65, -0.05], [0.72, 2.9, 3.35, 0.1], [0.86, 2.45, 2.95, 0.35], [0.95, 1.95, 2.5, 0.6], [1.0, 1.55, 2.0, 0.6]],
	"tete_f": [[0.0, 2.5, 2.85, -0.1], [0.12, 3.0, 3.45, -0.1], [0.35, 3.12, 3.65, -0.1], [0.55, 3.0, 3.5, -0.05], [0.72, 2.7, 3.2, 0.1], [0.86, 2.15, 2.75, 0.35], [0.95, 1.6, 2.25, 0.55], [1.0, 1.2, 1.75, 0.55]],
}

static var _cache := {}


static func _lire(profil: Array, t: float) -> Vector3:
	for k in range(1, profil.size()):
		var a: Array = profil[k - 1]
		var b: Array = profil[k]
		if t <= b[0]:
			var f: float = (t - a[0]) / (b[0] - a[0])
			f = f * f * (3.0 - 2.0 * f) * 0.5 + f * 0.5
			return Vector3(lerpf(a[1], b[1], f), lerpf(a[2], b[2], f), lerpf(a[3], b[3], f))
	var d: Array = profil[-1]
	return Vector3(d[1], d[2], d[3])


static func _bosse(d: Vector2, larg: Vector2) -> float:
	return exp(-(d.x * d.x) / (larg.x * larg.x) - (d.y * d.y) / (larg.y * larg.y))


## nom : boîte de Personnage.BOITES ; partie : 0 haut, 1 bas, 2 articulation, -1 entier.
## loin : version allégée, pour les personnages à plus de 25 m.
static func piece(nom: String, partie: int, sexe: String, gonfle: float, loin := false) -> ArrayMesh:
	var cle := "%s|%d|%s|%s|%s" % [nom, partie, sexe, gonfle, loin]
	if not _cache.has(cle):
		_cache[cle] = _modeler(nom, partie, sexe, gonfle, loin)
	return _cache[cle]


static func _modeler(nom: String, partie: int, sexe: String, gonfle: float, loin: bool) -> ArrayMesh:
	var genre: String = {"tete": "tete", "capuche": "tete", "corps": "corps", "veste": "corps"}.get(nom, nom.left(-2))
	var b: Array = Personnage.BOITES[nom]
	var u: float = b[0]
	var v: float = b[1]
	var w: float = b[2]
	var h: float = b[3]
	var d: float = b[4]
	var t0: float = {-1: 0.0, 0: 0.0, 1: 0.5, 2: 0.36}[partie]
	var t1: float = {-1: 1.0, 0: 0.5, 1: 1.0, 2: 0.64}[partie]
	var centre: float = {-1: 0.5, 0: 0.25, 1: 0.75, 2: 0.5}[partie]
	var forme := func(a: float, t: float, c: float, bout: int) -> Vector3: return _point(genre, sexe, gonfle, h, partie, centre, a, t, c, bout)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var nx := 16 if genre == "tete" else 10 if genre == "corps" else 5
	var nz := 12 if genre == "tete" else 6 if genre == "corps" else 5
	var ny := 18 if genre == "tete" else 16 if genre == "corps" else 5 if partie == 2 else 8
	if loin:
		nx = 6 if genre == "tete" else 4 if genre == "corps" else 2
		nz = 5 if genre == "tete" else 3 if genre == "corps" else 2
		ny = 8 if genre == "tete" else 7 if genre == "corps" else 2 if partie == 2 else 4
	# le tour : droite (-X), face (+Z), gauche (+X), dos (-Z), comme dans la skin
	var cotes := [[u, d, nz], [u + d, w, nx], [u + d + w, d, nz], [u + 2 * d + w, w, nx]]
	for cote in 4:
		var c: Array = cotes[cote]
		var n: int = c[2]
		_nappe(st, n, ny, Rect2(c[0], v + d + h * t0, c[1], h * (t1 - t0)), func(i: float, j: float) -> Vector3:
			var q := i * 2.0 - 1.0
			var t := lerpf(t0, t1, j)
			match cote:
				0: return forme.call(-1.0, t, q, 0)
				1: return forme.call(q, t, 1.0, 0)
				2: return forme.call(1.0, t, -q, 0)
			return forme.call(-q, t, -1.0, 0))
	if partie != 1 and partie != 2:       # dessus : bas de l'image du côté de la face
		_nappe(st, nx, nz, Rect2(u + d, v, w, d), func(i: float, j: float) -> Vector3: return forme.call(i * 2.0 - 1.0, 0.0, j * 2.0 - 1.0, 1))
	if partie != 0 and partie != 2:       # dessous
		_nappe(st, nx, nz, Rect2(u + d + w, v, w, d), func(i: float, j: float) -> Vector3: return forme.call(i * 2.0 - 1.0, 1.0, 1.0 - j * 2.0, -1))
	st.generate_normals()
	return st.commit()


## Une nappe de n x m carreaux ; image(i, j) donne le point, i et j de 0 à 1 dans le sens de l'image peinte.
static func _nappe(st: SurfaceTool, n: int, m: int, r: Rect2, image: Callable) -> void:
	r = r.grow(-0.06)
	var pts := []
	for j in m + 1:
		for i in n + 1:
			pts.append((image.call(float(i) / n, float(j) / m) as Vector3 * Personnage.PX).snapped(Vector3.ONE * 0.00002))
	for j in m:
		for i in n:
			for e in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				st.set_uv((r.position + r.size * Vector2(float(i + e[0]) / n, float(j + e[1]) / m)) / 64.0)
				st.add_vertex(pts[(j + e[1]) * (n + 1) + i + e[0]])


## Point du volume : a (gauche-droite) et c (arrière-avant) de -1 à 1 sur le pavé, t le long du membre.
static func _point(genre: String, sexe: String, gonfle: float, h: float, partie: int, centre: float, a: float, t: float, c: float, bout: int) -> Vector3:
	var P := _lire(PROFILS["%s_%s" % [genre, sexe]], t)
	var rond := 0.96 if genre in ["bras", "jambe"] else 0.8 if genre == "tete" else 0.72
	var disque := Vector2(a * sqrt(1.0 - c * c / 2.0), c * sqrt(1.0 - a * a / 2.0))      # du carré au disque
	var q := Vector2(a, c).lerp(disque * lerpf(1.0, 1.06, rond), rond)
	var rx := P.x + gonfle
	var rz := P.y + gonfle
	var y := h * (centre - t)
	if partie == 2:                         # articulation : une boule, un peu plus fine que le membre
		var k := sqrt(maxf(0.0, 1.0 - pow((t - 0.5) / 0.14, 2.0)))
		rx = (P.x - 0.06) * maxf(k, 0.02)
		rz = (P.y - 0.06) * maxf(k, 0.02)
		y = (0.5 - t) / 0.14 * P.y * 0.94
	var p := Vector3(q.x * rx, y, q.y * rz + P.z)
	var r2 := clampf(disque.length_squared(), 0.0, 1.0)
	match genre:
		"tete":
			if bout == 1:
				p.y += gonfle + 1.05 * (1.0 - r2)
			elif bout == -1:
				p.y -= gonfle * 0.4
				p.z -= 0.2 * (1.0 - r2)
			elif t < 0.12:
				p.y += gonfle * (1.0 - t / 0.12)
			if bout == 0:
				p = _visage(p, a, c, t, sexe, gonfle)
		"corps":
			if bout == 1:
				p.y += gonfle * 0.6 + 0.75 * (1.0 - absf(a)) * (1.0 - 0.5 * c * c)       # les trapèzes montent vers le cou
			if bout == 0:
				var face := smoothstep(0.1, 0.8, c)
				var dos := smoothstep(0.1, 0.8, -c)
				for s in [-1.0, 1.0]:
					if sexe == "f":
						p.z += face * 1.25 * _bosse(Vector2(p.x - s * 1.65, p.y - 1.9), Vector2(1.3, 1.45))
					else:
						p.z += face * 0.42 * _bosse(Vector2(p.x - s * 1.8, p.y - 2.6), Vector2(1.7, 1.25))
					p.z -= dos * (0.85 if sexe == "f" else 0.6) * _bosse(Vector2(p.x - s * 1.6, p.y + 5.0), Vector2(1.5, 1.7))
					p.z -= dos * 0.3 * _bosse(Vector2(p.x - s * 2.0, p.y - 3.0), Vector2(1.4, 1.8))
				p.z += dos * 0.35 * _bosse(Vector2(p.x, p.y - 0.5), Vector2(0.6, 4.0))      # creux de la colonne
		"bras":
			p.y -= 0.6 * (1.0 - smoothstep(0.0, 0.45, t))             # l'épaule est plus basse que la base du cou
			if bout == 1:
				p.y += 0.3 * (1.0 - r2)
			elif bout == -1:
				p.y -= 0.3 * (1.0 - r2)
			elif t > 0.8:
				p.z += 0.6 * _bosse(Vector2(q.x, (t - 0.87) * 12.0), Vector2(0.8, 0.55)) * smoothstep(0.3, 1.0, c)      # le pouce
		"jambe":
			if bout == 0 and t > 0.4 and t < 0.6:
				p.z += 0.14 * _bosse(Vector2(q.x, (t - 0.49) * 12.0), Vector2(0.7, 0.7)) * smoothstep(0.3, 1.0, c)      # le genou
	return p


## Relief du visage, calé sur le gabarit peint : yeux à la rangée 17, nez 21, bouche 26 (sur 32).
static func _visage(p: Vector3, a: float, c: float, t: float, sexe: String, gonfle: float) -> Vector3:
	var x := a * 4.0                        # position peinte sur la face, en pixels de skin depuis le milieu
	var y := t * 8.0                        # rangée peinte
	var face := smoothstep(0.55, 1.0, c)
	var doux := 0.8 if sexe == "f" else 1.0
	if gonfle < 0.1 and face > 0.0:
		var nez := clampf((y - 3.7) / 1.5, 0.0, 1.0) * (1.0 - smoothstep(5.25, 5.75, y))
		p.z += face * 1.05 * doux * nez * exp(-pow((x + 0.05) / 0.52, 2.0))
		p.z += face * 0.3 * doux * exp(-pow((x + 0.05) / 0.95, 2.0)) * _bosse(Vector2(0, y - 5.2), Vector2(1, 0.45))
		for s in [-1.95, 1.8]:
			p.z -= face * 0.34 * _bosse(Vector2(x - s, y - 4.2), Vector2(1.0, 0.62))
			p.z += face * 0.16 * _bosse(Vector2(x - s, y - 5.4), Vector2(1.1, 0.8))
		p.z += face * 0.2 * doux * _bosse(Vector2(x, y - 3.1), Vector2(2.6, 0.4))
		p.z += face * (0.24 if sexe == "f" else 0.16) * _bosse(Vector2(x + 0.05, y - 6.65), Vector2(1.0, 0.38))
		p.z += face * 0.3 * _bosse(Vector2(x, y - 7.6), Vector2(1.0, 0.5))
	# les oreilles, là où elles sont peintes (plus en avant sur le corps masculin d'Arthy)
	var cote := smoothstep(0.7, 1.0, absf(a))
	var zo := 2.05 if sexe == "m" else -0.05
	if gonfle < 0.1:
		p.x += signf(a) * cote * 0.55 * _bosse(Vector2(c * 4.0 - zo, y - 4.45), Vector2(0.62, 0.95))
	return p


## Le cou, entre le buste et la tête (peau prise sous le menton).
static func cou(sexe: String) -> ArrayMesh:
	var cle := "cou|" + sexe
	if not _cache.has(cle):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(0)
		var r := 1.5 if sexe == "m" else 1.2
		_nappe(st, 12, 3, Rect2(16.5, 0.5, 7, 7), func(i: float, j: float) -> Vector3:
			var an := TAU * i
			var k := r * (1.0 + 0.28 * j * j)
			return Vector3(sin(an) * k, 2.4 - 3.4 * j, cos(an) * k * 1.05 + 0.1 * (1.0 - j)))
		st.generate_normals()
		_cache[cle] = st.commit()
	return _cache[cle]


## Jupe d'une robe ou bas d'une tunique : une seule cloche autour des deux jambes, peinte avec le calque des jambes.
static func jupe(longueur: float, sexe: String) -> ArrayMesh:
	var cle := "jupe|%s|%s" % [longueur, sexe]
	if not _cache.has(cle):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(0)
		var hanche := _lire(PROFILS["corps_" + sexe], 1.0)
		var evase := 0.10 + 0.045 * longueur
		var point := func(a: float, j: float, c: float) -> Vector3:
			var disque := Vector2(a * sqrt(1.0 - c * c / 2.0), c * sqrt(1.0 - a * a / 2.0))
			var q := Vector2(a, c).lerp(disque, 0.8)
			var an := atan2(disque.y, disque.x)
			var k := 1.0 + evase * j + 0.05 * j * sin(an * 9.0)          # plis qui s'ouvrent vers le bas
			return Vector3(q.x * (hanche.x + 0.22) * k, 0.9 - (longueur + 0.9) * j, q.y * (hanche.y + 0.32) * (k + 0.25 * evase * j) + hanche.z)
		# [u du calque, largeur, a de, a à, c de, c à] ; jambe droite : (0,16), jambe gauche : (16,48)
		for m in [[0, 20, 4, -1, -1, -1, 1], [4, 20, 4, -1, 0, 1, 1], [20, 52, 4, 0, 1, 1, 1], [24, 52, 4, 1, 1, 1, -1], [28, 52, 4, 1, 0, -1, -1], [12, 20, 4, 0, -1, -1, -1]]:
			_nappe(st, 5, 10, Rect2(m[0], m[1], m[2], longueur), func(i: float, j: float) -> Vector3: return point.call(lerpf(m[3], m[4], i), j, lerpf(m[5], m[6], i)))
		st.generate_normals()
		_cache[cle] = st.commit()
	return _cache[cle]
