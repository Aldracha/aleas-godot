class_name CarteNeuve
extends RefCounted
## Une carte neuve pour le mode créatif : 1 km de côté, sans ville ni grottes, à modeler soi-même. Son relief de départ et ses bois se
## recalculent à l'ouverture du projet (forme, graine, biome et densité des bois suffisent) ; ce qu'on y sculpte est gardé à part
## (ReliefCreation), et les arbres qu'on ôte aussi.

const FORMES := [["plaine", "Plaine", "Presque plate, des collines basses au bord"], ["collines", "Collines", "Des vallons et des buttes"], ["ile", "Île", "De la terre au milieu de la mer"],
	["montagnes", "Montagnes", "Une vallée entre des sommets"]]
## Climat et végétation. sol : la matière du sol plat (matières du terrain) ; aspect : la saison qu'on voit toute l'année (« » : celle du
## calendrier) ; chaleur : degrés en plus ; bois : part de pins, de chênes, de rochers, de buissons.
const BIOMES := {
	"tempere": {"nom": "Tempéré", "aide": "Prés et bois, quatre saisons", "sol": 0, "aspect": "", "chaleur": 0.0, "bois": [0.35, 0.45, 0.08, 0.12]},
	"froid": {"nom": "Grand froid", "aide": "Neige toute l'année, sapins", "sol": 0, "aspect": "hiver", "chaleur": -14.0, "bois": [0.82, 0.0, 0.16, 0.02]},
	"aride": {"nom": "Aride", "aide": "Sable et rochers, chaleur, peu d'arbres", "sol": 3, "aspect": "ete", "chaleur": 11.0, "bois": [0.0, 0.14, 0.72, 0.14]},
}
const BOIS := [[0, "Aucun arbre"], [1, "Arbres épars"], [2, "Des bois"], [3, "Forêt épaisse"]]
const GRILLE := 7                        # un arbre au plus par carré de 7 m : son numéro ne dépend que de sa place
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
	m.herbe = int(biome(t).sol)
	m.bruts = {"hauteurs": m.hauteurs.to_byte_array(), "controle": sol(m.hauteurs, TAILLE, m.herbe), "couleur": _blanc()}
	m.ressources = bois(t, m)
	return m


static func biome(t: Dictionary) -> Dictionary:
	return BIOMES.get(str(t.get("biome", "tempere")), BIOMES.tempere)


## Les arbres, rochers et buissons de départ : [numéro, type, x, z, rotation, échelle]. Changer la densité n'en déplace aucun.
static func bois(t: Dictionary, m: Monde) -> Array:
	var d := int(t.get("bois", 0))
	var res := []
	if d <= 0:
		return res
	var tache := FastNoiseLite.new()
	tache.seed = int(t.get("graine", 1)) + 5
	tache.frequency = 0.009
	tache.fractal_octaves = 3
	var parts: Array = biome(t).bois
	var seuil: float = [1.0, 0.42, 0.12, -0.18][clampi(d, 0, 3)]
	var plein: float = [0.0, 0.5, 0.62, 0.8][clampi(d, 0, 3)]
	if parts[2] > 0.5:                                  # un désert n'a pas de bois
		plein *= 0.35
	var n := TAILLE / GRILLE
	var al := RandomNumberGenerator.new()
	for j in range(1, n - 1):
		for i in range(1, n - 1):
			al.seed = hash([int(t.get("graine", 1)), i, j])
			var x := (i + al.randf_range(0.15, 0.85)) * GRILLE
			var z := (j + al.randf_range(0.15, 0.85)) * GRILLE
			var epars := al.randf()
			var quoi := al.randf()
			var rot := al.randf() * TAU
			var ech := al.randf_range(0.8, 1.25)
			var ici := tache.get_noise_2d(x, z)
			if epars > (plein if ici > seuil else 0.02 * d):
				continue
			var h := m.hauteur(x, z)
			if h < EAU + 1.0 or h > 150.0:
				continue
			var pente := Vector2(m.hauteur(x + 1.5, z) - m.hauteur(x - 1.5, z), m.hauteur(x, z + 1.5) - m.hauteur(x, z - 1.5)).length() / 3.0
			if pente > 0.75:
				continue
			var genre := "pin"
			var s := 0.0
			for k in 4:
				s += float(parts[k])
				if quoi < s:
					genre = ["pin", "chene", "rocher", "buisson_baies"][k]
					break
			if genre == "chene" and h > 48.0:                # là-haut, des pins
				genre = "pin"
			res.append([j * n + i + 1, genre, snappedf(x, 0.01), snappedf(z, 0.01), snappedf(rot, 0.001), snappedf(ech, 0.01)])
	return res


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
static func sol(h: PackedFloat32Array, T: int, herbe := 0) -> PackedByteArray:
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
				r[(z - z0) * T + x] = naturel(h, T, x, z, EAU, herbe)
		parts[k] = r
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(f, nb))
	var o := PackedByteArray()
	for r: PackedInt32Array in parts:
		o.append_array(r.to_byte_array())
	return o


## Herbe (ou la matière du biome), roche sur les pentes, sable au bord de l'eau.
static func naturel(h: PackedFloat32Array, T: int, x: int, z: int, eau: float, herbe := 0) -> int:
	var i := z * T + x
	var y := h[i]
	if y < eau + 0.55:
		return 3 << 27
	var gx := h[i + 1 if x < T - 1 else i] - h[i - 1 if x > 0 else i]
	var gz := h[i + T if z < T - 1 else i] - h[i - T if z > 0 else i]
	var p2 := (gx * gx + gz * gz) * 0.25                              # pente au carré
	if y < eau + 1.15:
		return (herbe << 27) | (3 << 22) | (int((eau + 1.15 - y) / 0.6 * 200.0) << 14)
	if p2 < 0.1325:                                                    # moins de 20°
		return herbe << 27
	return (herbe << 27) | (1 << 22) | (int(clampf((rad_to_deg(atan(sqrt(p2))) - 20.0) / 16.0, 0.0, 1.0) * 255.0) << 14)


static func _blanc() -> PackedByteArray:
	var im := Image.create_empty(TAILLE, TAILLE, false, Image.FORMAT_RGBA8)
	im.fill(Color8(228, 232, 218, 255))
	return im.get_data()
