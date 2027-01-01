class_name MotifsPerso
extends RefCounted
## Les motifs que les joueurs ajoutent (couture, 1er janvier) : on dépose une image dans le dossier « mes_motifs », à côté du jeu,
## et elle apparaît dans l'atelier. N'importe quelle image carrée convient : on y cherche le fond et jusqu'à trois couleurs, que
## le couturier teindra comme il veut. Une image noire, rouge, verte et bleue (comme celles du jeu) est prise telle quelle.
## Le motif part chez le serveur quand on coud avec, et de là chez ceux qui voient le vêtement.

const COTE := 128
const TYPES := ["png", "jpg", "jpeg", "webp", "bmp"]
static var _dossier := ""
static var liste := {}                 # « p:… » -> {nom, n, s, d, fichier} : ceux de ce joueur
static var erreurs := {}               # fichier -> ce qui n'a pas marché
static var _dates := {}                # fichier -> [date, numéro]


static func dossier() -> String:
	if _dossier == "":
		_dossier = "user://mes_motifs"
		if OS.has_feature("template") and not OS.has_feature("web") and not OS.has_feature("mobile"):
			var d := OS.get_executable_path().get_base_dir().path_join("mes_motifs")
			if DirAccess.make_dir_recursive_absolute(d) == OK or DirAccess.dir_exists_absolute(d):
				_dossier = d
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dossier))
	return _dossier


static func montrer_dossier() -> void:
	OS.shell_show_in_file_manager(ProjectSettings.globalize_path(dossier()), true)


## Relit le dossier. Vrai si quelque chose a changé.
static func relire() -> bool:
	var vus := {}
	var change := false
	for f in DirAccess.get_files_at(dossier()):
		if not f.get_extension().to_lower() in TYPES:
			continue
		var c := dossier().path_join(f)
		var t := FileAccess.get_modified_time(c)
		if _dates.has(f) and int(_dates[f][0]) == t:
			vus[f] = true
			continue
		change = true
		vus[f] = true
		erreurs.erase(f)
		if _dates.has(f):
			liste.erase(_dates[f][1])
		_dates[f] = [t, ""]
		var img := Image.load_from_file(ProjectSettings.globalize_path(c))
		if img == null or img.is_empty():
			erreurs[f] = "image illisible"
			continue
		var m := convertir(img)
		if m.is_empty():
			erreurs[f] = "une seule couleur : il n'y a pas de motif"
			continue
		m.nom = f.get_basename().replace("_", " ").left(24)
		m.fichier = f
		var id: String = ranger(m)
		if id == "":
			erreurs[f] = "trop détaillée"
			continue
		liste[id] = m
		_dates[f][1] = id
	for f in _dates.keys():
		if not vus.has(f):
			liste.erase(_dates[f][1])
			_dates.erase(f)
			erreurs.erase(f)
			change = true
	return change


## Une image ordinaire → {n, s, d} : le fond, et jusqu'à trois couleurs ; {} s'il n'y a rien dedans.
static func convertir(img: Image) -> Dictionary:
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var c := mini(img.get_width(), img.get_height())
	if c < 4:
		return {}
	if img.get_width() != img.get_height():                  # pas carrée : on garde le milieu
		img = img.get_region(Rect2i((img.get_width() - c) / 2, (img.get_height() - c) / 2, c, c))
	var fin := COTE * 2
	img.resize(fin, fin, Image.INTERPOLATE_LANCZOS if c > fin else Image.INTERPOLATE_NEAREST if c <= 64 else Image.INTERPOLATE_BILINEAR)
	var d := img.get_data()
	# les couleurs les plus présentes
	var compte := {}
	for i in range(0, d.size(), 4):
		var k := -1 if d[i + 3] < 110 else (d[i] >> 4) << 8 | (d[i + 1] >> 4) << 4 | (d[i + 2] >> 4)
		compte[k] = int(compte.get(k, 0)) + 1
	var l := compte.keys()
	l.sort_custom(func(a, b): return compte[a] > compte[b])
	var pal := []                                            # [couleur (Vector3) ou null si transparent, nombre]
	for k in l:
		var v: Variant = null if k < 0 else Vector3((k >> 8) & 15, (k >> 4) & 15, k & 15) / 15.0
		var pres := false
		for p in pal:
			if (p[0] == null) == (v == null) and (v == null or (p[0] as Vector3).distance_to(v) < 0.30):
				p[1] += compte[k]
				pres = true
				break
		if not pres and pal.size() < 24:
			pal.append([v, compte[k]])
	pal.sort_custom(func(a, b): return a[1] > b[1])
	pal = pal.filter(func(p): return p[1] > fin * fin * 0.004)
	if pal.size() < 2:
		return {}
	pal = pal.slice(0, 4)
	for i in pal.size():                                     # une image noire, rouge, verte, bleue : chacune à sa place
		if pal[i][0] != null and (pal[i][0] as Vector3).length() < 0.2:
			var p: Array = pal[i]
			if pal.all(func(q): return q[0] != null and (q[0] as Vector3).distance_to(Vector3(roundf(q[0].x), roundf(q[0].y), roundf(q[0].z))) < 0.25 and q[0].x + q[0].y + q[0].z < 1.5):
				pal.remove_at(i)
				pal.sort_custom(func(a, b): return a[0].x * 4 + a[0].y * 2 + a[0].z > b[0].x * 4 + b[0].y * 2 + b[0].z)
				pal.push_front(p)
			break
	var n := pal.size() - 1
	# chaque point au plus proche, puis deux fois moins large : les bords s'adoucissent
	var b := PackedByteArray()
	b.resize(COTE * COTE)
	var sorte := PackedByteArray()
	sorte.resize(fin * fin)
	var garde := {}
	for i in fin * fin:
		var o := i * 4
		var clair := d[o + 3] < 110
		var cle := -1 if clair else (d[o] >> 3) << 10 | (d[o + 1] >> 3) << 5 | (d[o + 2] >> 3)
		if not garde.has(cle):
			var m := INF
			var q := 0
			var v := Vector3(d[o], d[o + 1], d[o + 2]) / 255.0
			for k in pal.size():
				var e: float = (0.0 if clair else 9.0) if pal[k][0] == null else (9.0 if clair else (pal[k][0] as Vector3).distance_squared_to(v))
				if e < m:
					m = e
					q = k
			garde[cle] = q
		sorte[i] = garde[cle]
	for y in COTE:
		for x in COTE:
			var t := [0, 0, 0, 0]
			for z in 4:
				t[sorte[(y * 2 + z / 2) * fin + x * 2 + z % 2]] += 1
			var r := 0
			for k in 3:
				r |= mini(3, roundi(t[k + 1] * 0.75)) << (k * 2)
			b[y * COTE + x] = r
	return {"n": n, "s": COTE, "d": Marshalls.raw_to_base64(b.compress(FileAccess.COMPRESSION_DEFLATE))}


## La texture d'un motif (reçu ou converti). null s'il est illisible.
static func texture(m: Dictionary) -> ImageTexture:
	var b := Couture.lire_motif(m)
	if b.is_empty():
		return null
	var s := int(m.s)
	var d := PackedByteArray()
	d.resize(s * s * 3)
	for i in b.size():
		for k in 3:
			d[i * 3 + k] = ((b[i] >> (k * 2)) & 3) * 85
	var img := Image.create_from_data(s, s, false, Image.FORMAT_RGB8, d)
	img.resize(256, 256, Image.INTERPOLATE_CUBIC)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Connu de ce jeu-ci : on peut s'en servir dans un patron. Rend son numéro, ou "" s'il ne passe pas.
static func ranger(m: Dictionary) -> String:
	var b := Couture.lire_motif(m)
	if b.is_empty():
		return ""
	var id := Couture.numero_motif(b)
	Patrons.motifs_perso[id] = {"nom": str(m.nom), "couleurs": int(m.n), "tex": texture(m) if DisplayServer.get_name() != "headless" else null}
	return id


# ================================================================ ce qui arrive du serveur
static var _patrons_bloques := {}      # motif -> [[numéro, patron]…]


## Un patron arrive : s'il porte un motif qu'on n'a pas, on attend l'image avant de montrer le vêtement.
static func patron_recu(id: String, p: Dictionary, demander: Callable) -> void:
	for t in p.get("tissus", []):
		var m := str(t.get("motif", {}).get("id", ""))
		if m.begins_with("p:") and not Patrons.motifs_perso.has(m):
			if not _patrons_bloques.has(m):
				_patrons_bloques[m] = []
			_patrons_bloques[m].append([id, p])
			demander.call(m)
			return
	Patrons.recevoir(id, Patrons.valider(p))


static func motif_recu(id: String, m: Dictionary, demander: Callable) -> void:
	if ranger(m) != id:
		return
	var l: Array = _patrons_bloques.get(id, [])
	_patrons_bloques.erase(id)
	for x in l:
		patron_recu(x[0], x[1], demander)
