class_name CarteNeuve
extends RefCounted
## Une carte neuve pour le mode créatif : 1 km de côté, sans ville, sans arbres ni grottes, à modeler soi-même. Sa forme de départ se
## recalcule à l'ouverture du projet (forme et graine suffisent) ; ce qu'on y sculpte est gardé à part (ReliefCreation).

const FORMES := [["plaine", "Plaine", "Presque plate, des collines basses au bord"], ["collines", "Collines", "Des vallons et des buttes"], ["ile", "Île", "De la terre au milieu de la mer"],
	["montagnes", "Montagnes", "Une vallée entre des sommets"]]
const TAILLE := 1024
const EAU := 2.0
const PAS := 4                          # le relief se calcule tous les 4 m, puis s'adoucit


static func connait(t: Dictionary) -> bool:
	return FORMES.any(func(f): return f[0] == str(t.get("forme", "")))


static func monde(t: Dictionary) -> Monde:
	var m := Monde.new()
	m.taille = TAILLE
	m.espacement = 1.0
	m.niveau_eau = EAU
	m.ressources = []
	var c := TAILLE * 0.5
	m.meta = {"taille": TAILLE, "espacement": 1.0, "niveau_eau": EAU, "village": {"x": c, "z": c}, "apparition": {"x": c, "z": c}, "puits": [], "ressources": []}
	m.hauteurs = relief(str(t.get("forme", "plaine")), int(t.get("graine", 1)))
	m.bruts = {"hauteurs": m.hauteurs.to_byte_array(), "controle": sol(m.hauteurs, TAILLE), "couleur": _blanc()}
	return m


static func relief(forme: String, graine: int) -> PackedFloat32Array:
	var grand := FastNoiseLite.new()
	grand.seed = graine
	grand.frequency = 0.0042
	grand.fractal_octaves = 4
	var fin := FastNoiseLite.new()
	fin.seed = graine + 77
	fin.frequency = 0.021
	fin.fractal_octaves = 3
	var crete := FastNoiseLite.new()
	crete.seed = graine + 191
	crete.frequency = 0.006
	crete.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	crete.fractal_octaves = 4
	var n := TAILLE / PAS + 1
	var h := PackedFloat32Array()
	h.resize(n * n)
	var c := TAILLE * 0.5
	for j in n:
		for i in n:
			var x := float(i * PAS)
			var z := float(j * PAS)
			var g := grand.get_noise_2d(x, z)
			var f := fin.get_noise_2d(x, z)
			var bord := clampf(1.0 - minf(minf(x, z), minf(TAILLE - x, TAILLE - z)) / 150.0, 0.0, 1.0)       # 1 au bord de la carte
			bord = bord * bord * (3.0 - 2.0 * bord)
			var y := 12.0
			match forme:
				"collines":
					y = 16.0 + g * 24.0 + f * 2.6 + bord * (26.0 + 18.0 * f)
					y = maxf(y, 5.0 + f)
				"ile":
					var d := Vector2(x - c, z - c).length() / c + g * 0.32 + f * 0.05
					var t := clampf((0.86 - d) / 0.55, -0.4, 1.0)
					y = (EAU + 16.0 * t * t * (3.0 - 2.0 * t) + maxf(0.0, t) * (g * 14.0 + f * 1.6) + 0.6) if t > 0.0 else EAU + 0.6 + t * 26.0
				"montagnes":
					var d := Vector2(x - c, (z - c) * 1.15).length() / c + g * 0.25
					var t := clampf((d - 0.36) / 0.62, 0.0, 1.0)
					y = 11.0 + g * 5.0 + f * 1.4 + t * t * (70.0 + 75.0 * maxf(0.0, crete.get_noise_2d(x, z) + 0.35))
				_:
					y = 12.0 + g * 2.2 + f * 0.5 + bord * (17.0 + 12.0 * f)
			h[j * n + i] = y
	# une image réduite, agrandie en douceur : bien plus vite que point par point
	var im := Image.create_from_data(n, n, false, Image.FORMAT_RF, h.to_byte_array())
	im.resize(TAILLE + PAS, TAILLE + PAS, Image.INTERPOLATE_CUBIC)
	im.crop(TAILLE, TAILLE)
	return im.get_data().to_float32_array()


## Le sol naturel d'un relief entier (carte « contrôle » de Terrain3D), calculé par tous les cœurs à la fois.
static func sol(h: PackedFloat32Array, T: int) -> PackedByteArray:
	var nb := 16
	var parts := []
	parts.resize(nb)
	var f := func(k: int) -> void:
		var r := PackedInt32Array()
		var z0 := T * k / nb
		var z1 := T * (k + 1) / nb
		r.resize((z1 - z0) * T)
		for z in range(z0, z1):
			for x in T:
				r[(z - z0) * T + x] = naturel(h, T, x, z, EAU)
		parts[k] = r
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(f, nb))
	var o := PackedByteArray()
	for r: PackedInt32Array in parts:
		o.append_array(r.to_byte_array())
	return o


## Herbe, roche sur les pentes, sable au bord de l'eau.
static func naturel(h: PackedFloat32Array, T: int, x: int, z: int, eau: float) -> int:
	var i := z * T + x
	var y := h[i]
	if y < eau + 0.55:
		return 3 << 27
	var gx := h[i + 1 if x < T - 1 else i] - h[i - 1 if x > 0 else i]
	var gz := h[i + T if z < T - 1 else i] - h[i - T if z > 0 else i]
	var p2 := (gx * gx + gz * gz) * 0.25                              # pente au carré
	if y < eau + 1.15:
		return (3 << 22) | (int((eau + 1.15 - y) / 0.6 * 200.0) << 14)
	if p2 < 0.1325:                                                    # moins de 20°
		return 0
	return (1 << 22) | (int(clampf((rad_to_deg(atan(sqrt(p2))) - 20.0) / 16.0, 0.0, 1.0) * 255.0) << 14)


static func _blanc() -> PackedByteArray:
	var im := Image.create_empty(TAILLE, TAILLE, false, Image.FORMAT_RGBA8)
	im.fill(Color8(228, 232, 218, 255))
	return im.get_data()
