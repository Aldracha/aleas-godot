class_name MesModeles
extends RefCounted
## Les modèles 3D ajoutés par les joueurs au mode créatif : un fichier .glb (Blender) par modèle et ses réglages à côté (.json),
## dans le dossier « mes_modeles » posé près du jeu. Un modèle se nomme « perso:<nom du fichier> » dans le catalogue et les projets.
##
## Réglages : nom, genre (voir GENRES), taille (1 = celle du fichier), tourne (degrés), releve (couché dans le fichier), centrer,
##   dur (exact, boite, non), flamme ([x, y, z] ou absent), famille (le mur auquel va une fenêtre ou une porte), angle (matière
##   des angles d'un mur), origine (modèle du jeu dont il part), remplace (il prend sa place partout).
## Dans le fichier : une matière nommée « aleas_planches » prend la matière du jeu (« aleas_planches_auto » : dépliage fait ici) ;
## un objet « battant… » s'ouvre autour de son origine ; un vide « flamme… » s'allume la nuit ; les objets « repere… » sont ignorés.

const PREFIXE := "perso:"
const PARTAGES := "res://modeles/ajouts"            # ceux du dépôt : dans le jeu de tout le monde
const GENRES := [["objet", "Objet à poser"], ["mural", "Objet accroché au mur"], ["plafond", "Objet suspendu au plafond"], ["main", "Objet tenu en main"], ["mur", "Mur de maison : panneau plein"],
	["fenetre", "Mur de maison : fenêtre"], ["vitrine", "Mur de maison : vitrine"], ["comptoir", "Mur de maison : comptoir"], ["baie", "Mur de maison : grande ouverture"], ["porte", "Mur de maison : porte"],
	["cloture", "Clôture ou muret : un tronçon"]]
const OUVERTURES := ["fenetre", "vitrine", "comptoir", "baie", "porte"]
const MATIERES := ["uni", "bois", "pierre_taillee", "appareil", "brique", "moellons", "enduit", "tuiles", "fer", "vigne", "planches", "chaume", "meuble", "metal", "toile", "poterie"]
const DEFAUT := {"genre": "objet", "taille": 1.0, "tourne": 0.0, "releve": false, "centrer": true, "dur": "exact", "famille": "", "angle": "bois", "origine": "", "remplace": false}
const LOURD := 20000                                   # triangles
const LOURD_PANNEAU := 4000

static var _dossier := ""                              # les essais en choisissent un autre
static var _liste := {}                                # nom -> {chemin, date, fiche, partage, forme (lue à la demande)}
static var remplacants := {}                           # clé du catalogue -> « perso:nom »
static var erreurs := {}                               # nom -> ce qui n'a pas marché


# ================================================================ le dossier
static func dossier() -> String:
	if _dossier == "":
		_dossier = "user://mes_modeles"
		if OS.has_feature("template") and not OS.has_feature("web") and not OS.has_feature("mobile"):
			var d := OS.get_executable_path().get_base_dir().path_join("mes_modeles")
			if DirAccess.make_dir_recursive_absolute(d) == OK or DirAccess.dir_exists_absolute(d):
				_dossier = d
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dossier))
	return _dossier


static func montrer_dossier(nom := "") -> void:
	var ch := chemin(nom) if nom != "" else dossier()
	OS.shell_show_in_file_manager(ProjectSettings.globalize_path(ch), true)


static func chemin(nom: String) -> String:
	return str(_liste[nom].chemin) if _liste.has(nom) else dossier().path_join(nom + ".glb")


static func est(c: String) -> bool:
	return c.begins_with(PREFIXE)


static func existe(c: String) -> bool:
	return _liste.has(c.trim_prefix(PREFIXE))


static func noms() -> Array:
	var l := _liste.keys()
	l.sort_custom(func(a, b): return str(fiche(a).nom).naturalnocasecmp_to(str(fiche(b).nom)) < 0)
	return l


static func partage(nom: String) -> bool:
	return bool(_liste.get(nom, {}).get("partage", false))


static func fiche(nom: String) -> Dictionary:
	return _liste[nom].fiche if _liste.has(nom) else DEFAUT.merged({"nom": nom})


## Relit le dossier. Rend les noms des modèles neufs, changés ou retirés.
static func lire() -> Array:
	var vus := {}
	var change := []
	for d in [PARTAGES, dossier()]:
		var res: bool = d == PARTAGES
		for f in (ResourceLoader.list_directory(d) if res else DirAccess.get_files_at(d)):
			if str(f).get_extension().to_lower() != "glb":
				continue
			var nom := str(f).get_basename()
			var ch: String = str(d).path_join(f)
			var j: String = str(d).path_join(nom + ".json")
			var date := 0 if res else int(FileAccess.get_modified_time(ch))
			var date_j := 0 if res else int(FileAccess.get_modified_time(j))
			vus[nom] = true
			var a: Dictionary = _liste.get(nom, {})
			if a.get("chemin", "") == ch and a.date == date and a.date_j == date_j:
				continue
			var x := {"chemin": ch, "date": date, "date_j": date_j, "partage": res}
			var lu: Variant = JSON.parse_string(FileAccess.get_file_as_string(j)) if FileAccess.file_exists(j) else null
			x.fiche = DEFAUT.merged({"nom": nom.replace("_", " ").capitalize() if nom.to_lower() == nom else nom})
			if lu is Dictionary:
				x.fiche.merge(lu, true)
			x.neuf = not lu is Dictionary
			_liste[nom] = x
			erreurs.erase(nom)
			change.append(nom)
	for nom in _liste.keys():
		if not vus.has(nom):
			_liste.erase(nom)
			erreurs.erase(nom)
			change.append(nom)
	if not change.is_empty():
		for nom in change:
			if _liste.has(nom) and _liste[nom].neuf and not _liste[nom].partage:
				_deviner(nom)
		_inscrire()
	return change


## Les ajoute au catalogue, aux murs à tracer et aux objets tenus.
static func _inscrire() -> void:
	var D := Creation.D()
	for k in D.catalogue.keys():
		if est(str(k)):
			D.catalogue.erase(k)
	for k in D.murs.keys():
		if est(str(k)):
			D.murs.erase(k)
	D.mains = D.mains.filter(func(x): return not est(str(x[0])))
	remplacants.clear()
	for nom in noms():
		var F := fiche(nom)
		var c: String = PREFIXE + str(nom)
		var g := str(F.genre)
		if g in ["objet", "mural", "plafond", "main"]:
			var x := {"nom": str(F.nom), "rayon": "perso"}
			if g in ["mural", "plafond"]:
				x[{"mural": "mur"}.get(g, g)] = true
			if F.get("flamme") is Array:
				x.flammes = [F.flamme]
			D.catalogue[c] = x
			if g == "main":
				D.mains.append([c, str(F.nom)])
			if bool(F.remplace) and str(F.origine) != "":
				remplacants[str(F.origine)] = c
		elif g == "mur":
			D.murs[c] = {"nom": str(F.nom), "genre": "maison", "haut": 3.0, "ep": 0.4, "mat": c}
		elif g == "cloture":
			D.murs[c] = {"nom": str(F.nom), "genre": "perso", "haut": maxf(0.1, snappedf(mesures(nom).end.y, 0.01)), "ep": 0.2, "modele": nom}


## Change des réglages (et les écrit à côté du modèle).
static func regler(nom: String, champs: Dictionary) -> void:
	if not _liste.has(nom):
		return
	var x: Dictionary = _liste[nom]
	x.fiche = (x.fiche as Dictionary).merged(champs, true)
	x.erase("forme")
	x.neuf = false
	if not x.partage:
		var j: String = str(x.chemin).get_basename() + ".json"
		var f := FileAccess.open(j, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify(x.fiche, " ", false))
			f.close()
		x.date_j = int(FileAccess.get_modified_time(j))
	_inscrire()


static func supprimer(nom: String) -> bool:
	if not _liste.has(nom) or partage(nom):
		return false
	var ch := ProjectSettings.globalize_path(chemin(nom))
	if OS.move_to_trash(ch) != OK:
		DirAccess.remove_absolute(ch)
	var j := ch.get_basename() + ".json"
	if FileAccess.file_exists(j) and OS.move_to_trash(j) != OK:
		DirAccess.remove_absolute(j)
	lire()
	return true


## Un nom de fichier libre, sans signe qui gêne.
static func nom_libre(t: String) -> String:
	var s := ""
	for ch in t.strip_edges():
		s += ch if not ch in "\\/:*?\"<>|@,;%#&" and ch.unicode_at(0) >= 32 else " "
	s = " ".join(s.split(" ", false)).left(48)
	if s == "":
		s = "Modele"
	var n := s
	var k := 2
	while _liste.has(n) or FileAccess.file_exists(dossier().path_join(n + ".glb")):
		n = "%s %d" % [s, k]
		k += 1
	return n


## Range un fichier 3D (.glb, .gltf ou .fbx) dans le dossier. Rend son nom, ou "" (voir erreurs[""]).
static func recevoir(fichier: String) -> String:
	erreurs.erase("")
	var ext := fichier.get_extension().to_lower()
	if not ext in ["glb", "gltf", "fbx"]:
		erreurs[""] = "« %s » n'est pas un modèle que je sais lire. Dans Blender : Fichier, Exporter, glTF 2.0 (.glb)." % fichier.get_file()
		return ""
	var nom := nom_libre(fichier.get_file().get_basename())
	var ici := dossier().path_join(nom + ".glb")
	if ext == "glb":
		var b := FileAccess.get_file_as_bytes(fichier)
		var f := FileAccess.open(ici, FileAccess.WRITE) if not b.is_empty() else null
		if f == null:
			erreurs[""] = "Je n'arrive pas à copier « %s »." % fichier.get_file()
			return ""
		f.store_buffer(b)
		f.close()
	else:
		var s := _scene(fichier)
		if s == null or _ecrire_glb(s, ici) != OK:
			erreurs[""] = "Je n'arrive pas à lire « %s »." % fichier.get_file()
			return ""
	lire()
	return nom


## Premiers réglages d'un modèle neuf, d'après sa forme.
static func _deviner(nom: String) -> void:
	var f := forme(nom)
	var b := mesures(nom).size
	var r := {}
	if absf(b.x - 2.0) < 0.35 and absf(b.y - 3.0) < 0.35 and b.z < 0.9:
		r.genre = "porte" if not f.battants.is_empty() else "mur"
		regler(nom, r.merged({"centrer": false}))           # déjà bien placé dans son fichier ? alors on n'y touche pas
		b = mesures(nom).position
		r.centrer = absf(b.x + 1.0) > 0.2 or absf(b.y) > 0.15 or absf(b.z - FormesMaison.Z0) > 0.2
	regler(nom, r)
	f = forme(nom)
	if not f.is_empty() and not f.flammes.is_empty():
		var p: Vector3 = f.flammes[0]
		regler(nom, {"flamme": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)]})


# ================================================================ lire un .glb
static func _scene(ch: String) -> Node:
	if ch.begins_with("res://"):
		var p := load(ch) as PackedScene
		return p.instantiate() if p else null
	var doc: GLTFDocument = FBXDocument.new() if ch.get_extension().to_lower() == "fbx" else GLTFDocument.new()
	var etat: GLTFState = FBXState.new() if doc is FBXDocument else GLTFState.new()
	etat.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_EMBED_AS_UNCOMPRESSED
	if doc.append_from_file(ProjectSettings.globalize_path(ch), etat) != OK:
		return null
	return doc.generate_scene(etat)


## Le modèle prêt à poser : {parts: [{mat: Material ou null (matières du jeu), f: [sommets, normales, dépliage, couleurs, triangles]}],
## battants: [{pivot: Vector3, sens: ±1, parts}], flammes: [Vector3], triangles, boite: AABB}
static func forme(nom: String) -> Dictionary:
	if not _liste.has(nom):
		return {}
	var x: Dictionary = _liste[nom]
	if not x.has("forme"):
		x.forme = _former(nom, x)
	return x.forme


static func _former(nom: String, x: Dictionary) -> Dictionary:
	var s := _scene(str(x.chemin))
	if s == null:
		erreurs[nom] = "Le fichier est illisible : exporte-le de nouveau depuis Blender (glTF 2.0, format .glb)."
		return {}
	var F: Dictionary = x.fiche
	var corps := Kits.Assemblage.new()
	var bats := []                                      # [Assemblage, pivot dans le fichier]
	var flammes := []
	_parcourir(s, Transform3D(), corps, bats, flammes, {})
	s.free()
	if corps.vide() and bats.is_empty():
		erreurs[nom] = "Le fichier ne contient aucune surface."
		return {}
	erreurs.erase(nom)
	# sa place : redressé, tourné, à sa taille, puis recentré
	var B := Basis(Vector3.UP, deg_to_rad(float(F.tourne)))
	if F.releve:
		B = B * Basis(Vector3.RIGHT, -PI / 2.0)
	var t := Transform3D(B.scaled(Vector3.ONE * maxf(0.001, float(F.taille))), Vector3.ZERO)
	var tout := Kits.Assemblage.new()
	tout.absorber(corps, t)
	for b in bats:
		tout.absorber(b[0], t)
	var boite := tout.boite_englobante()
	if F.centrer:
		var c := boite.get_center()
		var o := Vector3(-c.x, -boite.position.y, -c.z)
		match str(F.genre):
			"mural": o = Vector3(-c.x, -c.y, -boite.position.z)
			"plafond": o.y = -boite.end.y
			"main": o = Vector3.ZERO
			"mur", "fenetre", "vitrine", "comptoir", "baie", "porte":       # la face de la rue sur le nu du mur
				o.z = FormesMaison.Z1 - boite.end.z
		t.origin = o
	var res := {"parts": _parts(corps, t), "battants": [], "flammes": flammes.map(func(p): return t * p), "triangles": tout.triangles()}
	var tout_ := Kits.Assemblage.new()
	tout_.absorber(corps, t)
	for b in bats:
		var p: Vector3 = t * (b[1] as Vector3)
		var a := Kits.Assemblage.new()
		a.absorber(b[0], t)
		tout_.absorber(a)
		res.battants.append({"pivot": p, "sens": 1.0 if a.boite_englobante().get_center().x >= p.x else -1.0, "parts": _parts(b[0], Transform3D(t.basis, t.origin - p))})
	res.boite = tout_.boite_englobante()
	return res


static func _parts(a: Kits.Assemblage, t: Transform3D) -> Array:
	var b := Kits.Assemblage.new()
	b.absorber(a, t)
	var l := [] if b.v.is_empty() else [{"mat": null, "f": b.en_forme()}]
	for m in b.autres:
		l.append({"mat": m, "f": b.autres[m].en_forme()})
	return l


static func _parcourir(n: Node, t: Transform3D, corps: Kits.Assemblage, bats: Array, flammes: Array, sur: Dictionary) -> void:
	var nom := String(n.name).to_lower()
	if nom.begins_with("repere") or nom.begins_with("repère"):
		return
	if n is Node3D:
		t = t * (n as Node3D).transform
		if nom.begins_with("flamme"):
			flammes.append(t.origin)
		if nom.begins_with("battant") and not sur.has("b"):
			sur = {"b": Kits.Assemblage.new()}
			bats.append([sur.b, t.origin])
	var m: Mesh = null
	if n is MeshInstance3D:
		m = (n as MeshInstance3D).mesh
	elif n is ImporterMeshInstance3D:
		m = (n as ImporterMeshInstance3D).mesh.get_mesh()
	if m:
		for k in m.get_surface_count():
			if m.surface_get_primitive_type(k) == Mesh.PRIMITIVE_TRIANGLES if m is ArrayMesh else true:
				var mat: Material = (n as MeshInstance3D).get_active_material(k) if n is MeshInstance3D else m.surface_get_material(k)
				_surface(sur.get("b", corps), m.surface_get_arrays(k), mat, t)
	for e in n.get_children():
		_parcourir(e, t, corps, bats, flammes, sur)


static func _surface(a: Kits.Assemblage, t: Array, mat: Material, ou: Transform3D) -> void:
	var v: PackedVector3Array = t[Mesh.ARRAY_VERTEX]
	if v.is_empty():
		return
	var i := PackedInt32Array()
	if t[Mesh.ARRAY_INDEX] != null:
		i = t[Mesh.ARRAY_INDEX]
	else:
		i.resize(v.size())
		for k in v.size():
			i[k] = k
	var n := PackedVector3Array()
	if t[Mesh.ARRAY_NORMAL] != null:
		n = t[Mesh.ARRAY_NORMAL]
	else:
		n.resize(v.size())
		for k in range(0, i.size(), 3):
			var q := (v[i[k + 2]] - v[i[k]]).cross(v[i[k + 1]] - v[i[k]]).normalized()
			for x in 3:
				n[i[k + x]] = q
	var u := PackedVector2Array()
	var nu: bool = t[Mesh.ARRAY_TEX_UV] == null
	if nu:
		u.resize(v.size())
	else:
		u = t[Mesh.ARRAY_TEX_UV]
	var c := PackedColorArray()
	var M := matiere_du_jeu(mat)
	if M.is_empty():
		if t[Mesh.ARRAY_COLOR] != null:
			c = t[Mesh.ARRAY_COLOR]
		else:
			c.resize(v.size())
			c.fill(Color.WHITE)
		if not a.autres.has(mat):
			a.autres[mat] = Kits.Assemblage.new()
		a.autres[mat].forme([v, n, u, c, i], ou)
		return
	c.resize(v.size())
	c.fill(Kits.couleur(M.teinte, M.couche))
	var f := [v, n, u, c, i]
	if M.auto or nu:                                    # à l'échelle du monde, une fois l'objet en place
		var b := Kits.Assemblage.new()
		b.forme(f, ou)
		a.forme(deplier(b.en_forme(), M.couche))
	else:
		a.forme(f, ou)


## « aleas_planches », « aleas_bois_t110-104-98.001 », « aleas_brique_auto » -> {couche, teinte, auto} ; {} pour une autre matière.
static func matiere_du_jeu(mat: Material) -> Dictionary:
	if mat == null:
		return {"couche": Kits.UNI, "teinte": Color(0.75, 0.75, 0.75), "auto": false}
	var nom := mat.resource_name.to_lower().replace(" ", "_")
	if not nom.begins_with("aleas_"):
		return {}
	nom = nom.get_slice(".", 0).trim_prefix("aleas_")
	var auto := nom.ends_with("_auto")
	nom = nom.trim_suffix("_auto")
	var teinte := Color.WHITE
	if mat is BaseMaterial3D:
		teinte = (mat as BaseMaterial3D).albedo_color
	var k := nom.rfind("_t")
	if k > 0 and nom.substr(k + 2).split("-").size() == 3 and nom.substr(k + 2).replace("-", "").is_valid_int():
		var q := nom.substr(k + 2).split_floats("-")
		var vraie := Color(q[0] / 100.0, q[1] / 100.0, q[2] / 100.0)
		nom = nom.left(k)
		var ecart := absf(minf(vraie.r, 1.0) - teinte.r) + absf(minf(vraie.g, 1.0) - teinte.g) + absf(minf(vraie.b, 1.0) - teinte.b)
		if ecart < 0.06:                                  # couleur pas retouchée dans Blender : la teinte exacte
			teinte = vraie
	var couche := MATIERES.find(nom)
	return {"couche": couche, "teinte": teinte, "auto": auto} if couche >= 0 else {}


## Dépliage à l'échelle du monde (2 m par image) : le fil du bois suit la longueur de chaque pièce.
static func deplier(f: Array, couche: int) -> Array:
	var v: PackedVector3Array = f[0]
	var i: PackedInt32Array = f[4]
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var U := PackedVector2Array()
	var C := PackedColorArray()
	var I := PackedInt32Array()
	for k in range(0, i.size(), 3):
		var p := [v[i[k]], v[i[k + 1]], v[i[k + 2]]]
		var plan: Vector3 = ((p[2] - p[0]) as Vector3).cross(p[1] - p[0])
		if plan.length_squared() < 1e-14:
			continue
		plan = plan.normalized()
		var fil := Vector3.RIGHT
		var au_droit: Vector3 = p[0]
		var pire := 2.0
		for a in 3:
			var e1: Vector3 = p[(a + 1) % 3] - p[a]
			var e2: Vector3 = p[(a + 2) % 3] - p[a]
			var droit := absf(e1.normalized().dot(e2.normalized()))
			if droit < pire:
				pire = droit
				fil = e1 if e1.length_squared() >= e2.length_squared() else e2
				au_droit = p[a]
		fil = fil.normalized()
		var trav := plan.cross(fil).normalized()
		for a in 3:
			var q: Vector3 = p[a]
			var uv: Vector2
			if couche == Kits.BOIS:
				uv = Vector2(q.dot(fil) * 0.5, 0.03 + minf(absf((q - au_droit).dot(trav)) * 0.5, 0.26))
			elif couche == Kits.PLANCHES and absf(plan.y) <= 0.75:
				uv = Vector2(q.y, q.dot(Vector3(-plan.z, 0.0, plan.x).normalized())) * 0.5      # planches debout
			elif absf(plan.y) > 0.75:
				uv = Vector2(q.x, q.z) * 0.5
			else:
				var hz := Vector3(-plan.z, 0.0, plan.x).normalized()
				var ht := plan.cross(hz).normalized()
				uv = Vector2(-q.dot(hz), -q.dot(ht * signf(ht.y))) * 0.5
			V.append(q)
			N.append(f[1][i[k + a]])
			U.append(uv)
			C.append(f[3][i[k + a]])
			I.append(I.size())
	return [V, N, U, C, I]


# ================================================================ ce que le reste du jeu demande
## Le modèle entier, battants fermés : une surface par matière, chacune avec la sienne.
static func maillage(nom: String) -> Mesh:
	var f := forme(nom)
	var a := Kits.Assemblage.new()
	if f.is_empty():                                    # fichier absent ou illisible : une caisse grise à sa place
		a.boite(Vector3(0.6, 0.6, 0.6), Transform3D(Basis(), Vector3(0, 0.3, 0)), Kits.UNI, Color(0.55, 0.5, 0.6))
		return a.maillage()
	a.ajout(f.parts)
	for b in f.battants:
		a.ajout(b.parts, Transform3D(Basis(), b.pivot))
	return a.maillage()


static func maillage_porte_ses_matieres(c: String) -> bool:
	return FormesCreation.mesh(c).has_meta("matieres")


static func ouverture(c: String) -> String:
	var g := str(fiche(c.trim_prefix(PREFIXE)).genre)
	return g if g in OUVERTURES else ""


## Le panneau d'un mur « perso: » pour cette ouverture : celui de la même famille, sinon le panneau plein.
static func variante(mur: String, o: String) -> String:
	if o == "":
		return mur
	var ici := mur.trim_prefix(PREFIXE)
	var second := ""
	for nom in noms():
		var F := fiche(nom)
		if str(F.famille) == ici or str(F.famille) == mur:
			if F.genre == o:
				return PREFIXE + str(nom)
			if o in ["fenetre", "vitrine"] and F.genre in ["fenetre", "vitrine"]:
				second = PREFIXE + str(nom)
	return second if second != "" else mur


## Ce qui remplit un bout de mur trop court pour ce panneau.
static func plein(c: String) -> String:
	var F := fiche(c.trim_prefix(PREFIXE))
	if F.genre == "mur" or str(F.famille) == "":
		return c
	return str(F.famille) if str(F.famille).begins_with("maison_") else PREFIXE + str(F.famille).trim_prefix(PREFIXE)


## La matière des angles, des bouts et des pignons d'un mur « perso: ».
static func angle(mat: String) -> String:
	return str(fiche(mat.trim_prefix(PREFIXE)).angle) if est(mat) else mat


# ================================================================ contrôle
static func mesures(nom: String) -> AABB:
	return forme(nom).get("boite", AABB())


## Ce qui va et ce qui ne va pas : [[vrai si c'est bon, phrase], …]
static func controle(nom: String) -> Array:
	var f := forme(nom)
	if f.is_empty():
		return [[false, str(erreurs.get(nom, "Fichier illisible."))]]
	var F := fiche(nom)
	var g := str(F.genre)
	var b := mesures(nom)
	var l := []
	var m := func(x: float) -> String: return ("%.2f m" % x).replace(".", ",")
	l.append([true, "Largeur %s, hauteur %s, profondeur %s" % [m.call(b.size.x), m.call(b.size.y), m.call(b.size.z)]])
	if maxf(b.size.x, maxf(b.size.y, b.size.z)) > 40.0 or maxf(b.size.x, maxf(b.size.y, b.size.z)) < 0.03:
		l.append([false, "Taille étonnante : dans Blender, 1 unité = 1 mètre. Corrige « Taille »."])
	if g == "mur" or g in OUVERTURES:
		if b.size.x < 1.9 or b.size.x > 2.75:
			l.append([false, "Un panneau fait 2 m de large : celui-ci %s." % ("laissera un vide" if b.size.x < 2.0 else "entrera dans ses voisins")])
		if absf(b.position.y) > 0.15 or absf(b.end.y - 3.0) > 0.25:
			l.append([false, "Un étage fait 3 m, du sol (0) au plafond : celui-ci va de %s à %s." % [m.call(b.position.y), m.call(b.end.y)]])
		if b.end.z > 1.6 or b.end.z < 0.0 or b.position.z < -0.6 or b.position.z > 0.0:
			l.append([false, "L'épaisseur va de -0,31 m (dedans) à +0,09 m (dehors). Celui-ci va de %s à %s." % [m.call(b.position.z), m.call(b.end.z)]])
		if g == "porte" and f.battants.is_empty():
			l.append([false, "Pas de porte qui s'ouvre : nomme son objet « battant » dans Blender, son origine sur les gonds."])
	if g == "main" and (b.end.y > 2.5 or b.position.y > 0.05):
		l.append([false, "L'origine doit être là où la main serre, le manche debout."])
	var max_t := LOURD if not (g == "mur" or g in OUVERTURES or g == "cloture") else LOURD_PANNEAU
	l.append([f.triangles <= max_t, "%s triangles%s" % [_milliers(f.triangles), "" if f.triangles <= max_t else " : c'est lourd (conseil : moins de %s). Dans Blender, le modificateur « Décimer » en enlève." % _milliers(max_t)]])
	var tex := 0
	var jeu := 0
	var autres := 0
	for p in f.parts:
		if p.mat == null:
			jeu += 1
		else:
			autres += 1
			if p.mat is BaseMaterial3D and (p.mat as BaseMaterial3D).albedo_texture:
				tex = maxi(tex, (p.mat as BaseMaterial3D).albedo_texture.get_width())
	if tex > 2048:
		l.append([false, "Image de %d pixels : 1024 suffit, le jeu sera plus fluide." % tex])
	if autres > 6:
		l.append([false, "%d matières différentes : réunis-en quelques-unes, chacune coûte un dessin." % autres])
	elif jeu > 0:
		l.append([true, "Matières du jeu%s" % (" et %d à toi" % autres if autres > 0 else "")])
	return l


static func _milliers(n: int) -> String:
	return str(n) if n < 1000 else "%d %03d" % [n / 1000, n % 1000]


# ================================================================ écrire un .glb pour Blender
static func _ecrire_glb(racine: Node, ch: String) -> int:
	var doc := GLTFDocument.new()
	var etat := GLTFState.new()
	var err := doc.append_from_scene(racine, etat)
	if err == OK:
		err = doc.write_to_filesystem(etat, ProjectSettings.globalize_path(ch))
	racine.free()
	return err


static var _images := {}


## La matière du jeu, en matière ordinaire que Blender sait montrer.
static func matiere_blender(couche: int, teinte: Color, auto := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var q := [roundi(teinte.r * 100.0), roundi(teinte.g * 100.0), roundi(teinte.b * 100.0)]
	m.resource_name = "aleas_" + MATIERES[couche] + ("" if q == [100, 100, 100] else "_t%d-%d-%d" % q) + ("_auto" if auto else "")
	m.albedo_color = Color(minf(q[0] / 100.0, 1.0), minf(q[1] / 100.0, 1.0), minf(q[2] / 100.0, 1.0))
	m.roughness = 0.9
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if couche != Kits.UNI and DisplayServer.get_name() != "headless":
		if not _images.has(couche):
			var im: Image = (load(Kits.DOSSIER + "matieres.webp") as TextureLayered).get_layer_data(couche)
			if im.is_compressed():
				im.decompress()
			im.clear_mipmaps()
			im.convert(Image.FORMAT_RGB8)
			_images[couche] = ImageTexture.create_from_image(im)
		m.albedo_texture = _images[couche]
	return m


## Une forme du jeu en objet pour Blender : une surface par matière et par teinte.
static func objet_blender(f: Array, nom: String) -> MeshInstance3D:
	var c: PackedColorArray = f[3]
	var i: PackedInt32Array = f[4]
	var G := {}
	var pas := 100.0
	for essai in 2:                                      # trop de teintes : on les regroupe
		G.clear()
		for k in range(0, i.size(), 3):
			var x := c[i[k]]
			var cle := Vector4i(roundi(x.a * 255.0 / 16.0), roundi(x.r * 2.0 * pas), roundi(x.g * 2.0 * pas), roundi(x.b * 2.0 * pas))
			if not G.has(cle):
				G[cle] = PackedInt32Array()
			G[cle].append_array([i[k], i[k + 1], i[k + 2]])
		if G.size() <= 24:
			break
		pas = 10.0
	var m := ArrayMesh.new()
	for cle in G:
		var vieux := {}
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var U := PackedVector2Array()
		var I := PackedInt32Array()
		for s in G[cle]:
			if not vieux.has(s):
				vieux[s] = V.size()
				V.append(f[0][s])
				N.append((f[1][s] as Vector3).normalized())
				U.append(f[2][s])
			I.append(vieux[s])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = V
		a[Mesh.ARRAY_NORMAL] = N
		a[Mesh.ARRAY_TEX_UV] = U
		a[Mesh.ARRAY_INDEX] = I
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		m.surface_set_material(m.get_surface_count() - 1, matiere_blender(clampi(cle.x, 0, 15), Color(cle.y / pas, cle.z / pas, cle.w / pas)))
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.name = nom
	return mi


static func exportable(c: String) -> bool:
	return c.get_slice(":", 0) in ["kit", "forme", "compo"] and not FormesCreation.vegetal(c) and not FormesCreation.REMPLACES.has(c)


## Copie un modèle du jeu dans le dossier, prêt pour Blender. Rend son nom, ou "".
static func copier_du_jeu(c: String, p := {}) -> String:
	var m := FormesCreation.mesh(c, p)
	if not exportable(c) or m == null or m.get_surface_count() == 0:
		return ""
	var F := FormesCreation.fiche(c)
	var nom := nom_libre(str(F.get("nom", c.get_slice(":", 1))))
	var racine := Node3D.new()
	racine.name = "modele"
	var a := m.surface_get_arrays(0)
	_joindre(racine, objet_blender([a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_NORMAL], a[Mesh.ARRAY_TEX_UV], a[Mesh.ARRAY_COLOR], a[Mesh.ARRAY_INDEX]], "corps"))
	var ch := dossier().path_join(nom + ".glb")
	if _ecrire_glb(racine, ch) != OK:
		return ""
	lire()
	var r := {"nom": str(F.get("nom", nom)), "genre": "mural" if F.get("mur", false) else ("plafond" if F.get("plafond", false) else "objet"), "centrer": false, "origine": c}
	if F.has("flammes"):
		r.flamme = F.flammes[0]
	elif float(F.get("tourne", 0.0)) != 0.0:
		r.tourne = float(F.tourne)
	regler(nom, r)
	return nom


static func _joindre(racine: Node, n: Node3D) -> void:
	racine.add_child(n)
	n.owner = racine


## Copie un panneau de mur du jeu (« pierre », « fenetre »…) : la meilleure base pour un nouveau type de mur.
static func copier_panneau(mat: String, ouverture_ := "", nom := "") -> String:
	var ty := "mur_" + mat + ("_" + ouverture_ if ouverture_ != "" else "")
	if est(mat) or not Donnees.construction.modules.has(ty):
		return ""
	var a := Kits.Assemblage.new()
	var g := 24
	var bois: Color = HabitVille.CHARPENTES[(g / 17) % HabitVille.CHARPENTES.size()]
	HabitVille._bois = bois
	FormesMaison._dessin(a, Transform3D(), ty, {"t": ty, "i": 0, "j": 0, "n": 0, "c": 0}, {Kits.ENDUIT: HabitVille.ENDUITS[0], Kits.BOIS: bois}, g, true)
	var racine := Node3D.new()
	racine.name = "modele"
	_joindre(racine, objet_blender(a.en_forme(), "corps"))
	if ouverture_ == "porte":
		var b := Kits.Assemblage.new()
		FormesMaison._battant(b, Transform3D(), ty, g, false)
		var gonds := Vector3(-0.51 if HabitVille.du_kit(ty) else -0.48, 0, 0)
		var c := Kits.Assemblage.new()
		c.forme(b.en_forme(), Transform3D(Basis(), -gonds))
		var n := objet_blender(c.en_forme(), "battant")
		n.position = gonds
		_joindre(racine, n)
	var L := {"": "", "fenetre": " fenêtre", "vitrine": " vitrine", "comptoir": " comptoir", "baie": " ouverture", "porte": " porte"}
	var joli := {"pierre": "Mur de moellons", "colombage": "Mur à colombage", "brique": "Mur de briques", "pierre_taille": "Mur de pierre taillée", "bois": "Mur de planches", "rondins": "Mur de rondins", "clayonnage": "Mur de clayonnage", "cloison": "Cloison"}
	nom = nom_libre(nom if nom != "" else str(joli.get(mat, mat)) + str(L[ouverture_]))
	_repere(racine)
	if _ecrire_glb(racine, dossier().path_join(nom + ".glb")) != OK:
		return ""
	lire()
	regler(nom, {"nom": nom, "genre": ouverture_ if ouverture_ != "" else "mur", "centrer": false, "angle": mat if mat in ["colombage", "brique", "pierre", "pierre_taille", "bois"] else "bois"})
	return nom


## Un modèle neuf à façonner : une forme simple, aux bonnes dimensions, avec les matières du jeu et un bonhomme pour l'échelle.
static func gabarit(genre: String, nom: String) -> String:
	var a := Kits.Assemblage.new()
	match genre:
		"mur", "fenetre", "vitrine", "comptoir", "baie", "porte":
			return copier_panneau("colombage", "" if genre == "mur" else genre, nom)
		"mural":
			a.boite(Vector3(0.8, 0.5, 0.06), Transform3D(Basis(), Vector3(0, 0, 0.03)), Kits.PLANCHES, Color.WHITE, true)
		"plafond":
			a.poutre(Vector3(0.05, 0.8, 0.05), Transform3D(Basis(), Vector3(0, -0.4, 0)), true)
			a.boite(Vector3(0.4, 0.3, 0.4), Transform3D(Basis(), Vector3(0, -0.95, 0)), Kits.METAL, Color.WHITE, true)
		"main":
			a.poutre(Vector3(0.045, 0.8, 0.045), Transform3D(Basis(), Vector3(0, 0.2, 0)))
			a.boite(Vector3(0.05, 0.14, 0.2), Transform3D(Basis(), Vector3(0, 0.55, 0.08)), Kits.METAL, Color.WHITE, true)
		"cloture":
			for x in [-0.95, 0.95]:
				a.poutre(Vector3(0.12, 1.3, 0.12), Transform3D(Basis(), Vector3(x, 0.45, 0)), true)
			for y in [0.4, 0.85]:
				a.poutre(Vector3(2.0, 0.14, 0.05), Transform3D(Basis(), Vector3(0, y, 0.06)))
		_:
			a.boite(Vector3(1.0, 0.08, 0.6), Transform3D(Basis(), Vector3(0, 0.76, 0)), Kits.PLANCHES, Color.WHITE, true)
			for x in [-0.44, 0.44]:
				for z in [-0.24, 0.24]:
					a.poutre(Vector3(0.08, 0.72, 0.08), Transform3D(Basis(), Vector3(x, 0.36, z)))
	nom = nom_libre(nom)
	var racine := Node3D.new()
	racine.name = "modele"
	_joindre(racine, objet_blender(a.en_forme(), "corps"))
	_repere(racine)
	if _ecrire_glb(racine, dossier().path_join(nom + ".glb")) != OK:
		return ""
	lire()
	regler(nom, {"nom": nom, "genre": genre, "centrer": false})
	return nom


## Un bonhomme de 1,75 m à côté du modèle, pour l'échelle : le jeu l'ignore.
static func _repere(racine: Node) -> void:
	var a := Kits.Assemblage.new()
	a.boite(Vector3(0.42, 1.45, 0.24), Transform3D(Basis(), Vector3(1.9, 0.725, 0.0)), Kits.UNI, Color(0.35, 0.6, 0.95), true)
	a.boite(Vector3(0.22, 0.3, 0.24), Transform3D(Basis(), Vector3(1.9, 1.6, 0.0)), Kits.UNI, Color(0.35, 0.6, 0.95), true)
	_joindre(racine, objet_blender(a.en_forme(), "repere_1m75"))


## Un fichier qui contient toutes les matières du jeu : on l'importe une fois dans Blender, elles sont ensuite dans sa liste.
static func palette() -> String:
	var d := dossier().path_join("pour Blender")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	var racine := Node3D.new()
	racine.name = "matieres_du_jeu"
	for k in MATIERES.size():
		if k == Kits.VIGNE:
			continue
		var a := Kits.Assemblage.new()
		a.boite(Vector3(0.9, 0.9, 0.9), Transform3D(Basis(), Vector3((k % 4) * 1.2, 0.45 + (k / 4) * 1.2, 0)), k, Color.WHITE, true)
		var o := objet_blender(a.en_forme(), MATIERES[k])
		o.mesh.surface_set_material(0, matiere_blender(k, Color.WHITE, true))      # dépliées par le jeu, à la bonne échelle
		_joindre(racine, o)
	var ch := d.path_join("Matieres du jeu.glb")
	return ch if _ecrire_glb(racine, ch) == OK else ""
