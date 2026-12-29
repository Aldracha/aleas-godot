class_name ModelesPrives
extends RefCounted
## Modèles 3D achetés (Fab…), que leur licence interdit de mettre dans ce dépôt public. Ils vivent dans un fichier
## « modeles.pck », posé à côté du jeu. S'il manque, le jeu s'en passe : corps modelé et formes du dépôt.
##
## Le fichier se fabrique sur le PC de Cédric, à partir du dossier où il a rangé les packs :
##   Aleas.console.exe --headless -- --preparer-modeles D:\\créations\\Aleas\\_fab
## (outils/windows/Preparer-modeles.bat). Rien n'est envoyé ailleurs. L'outil reconnaît les personnages au nom des fichiers,
## les os au nom des os (conventions d'Epic, de Mixamo et de Unity), et les textures au nom des matériaux.

const PAQUET := "modeles.pck"
const RACINE := "res://modeles_prives/"
const TAILLE_TEXTURE := 1024
## Pièces détachées reconnues au nom du fichier : [mots, nom dans le jeu, os qui la porte si elle n'a pas de squelette].
const PIECES := [[["cloak", "cape"], "cape", "dos"], [["bag", "sac", "pouch"], "sacoche", "bassin"], [["dagger", "dague"], "dague", "bassin"],
	[["bottle", "fiole"], "fiole", "bassin"], [["hair", "cheveux"], "cheveux", "tete"], [["beard", "barbe"], "barbe", "tete"]]

static var _charge := false
static var _scenes := {}


## Charge le paquet posé à côté de l'exécutable (ou dans user://). Sans effet s'il n'y en a pas.
static func charger() -> void:
	if _charge:
		return
	_charge = true
	var ou := [OS.get_executable_path().get_base_dir().path_join(PAQUET), ProjectSettings.globalize_path("user://").path_join(PAQUET),
		ProjectSettings.globalize_path("res://").path_join(PAQUET)]
	if OS.get_environment("ALEAS_MODELES") != "":          # tests
		ou = [OS.get_environment("ALEAS_MODELES")]
	for f: String in ou:
		if FileAccess.file_exists(f) and ProjectSettings.load_resource_pack(f, false):
			print("Modèles privés : ", f)
			return


static func recharger() -> void:
	_charge = false
	_scenes = {}


## Le personnage préparé (« m » ou « f »), ou null.
static func personnage(sexe: String) -> PackedScene:
	charger()
	if not _scenes.has(sexe):
		var f := RACINE + "personnage_%s.scn" % sexe
		_scenes[sexe] = load(f) if ResourceLoader.exists(f) else null
		if _scenes[sexe]:
			_remettre_textures(_scenes[sexe])
	return _scenes[sexe]


## Les images voyagent à côté de la scène, en WebP ; les matériaux, partagés par toutes les copies, les reprennent ici.
static func _remettre_textures(scene: PackedScene) -> void:
	var n := scene.instantiate()
	var lues := {}
	for m: MeshInstance3D in _maillages(n):
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as StandardMaterial3D
			if mat == null:
				continue
			for x in ["couleur", "relief"]:
				var f := str(mat.get_meta(x, ""))
				if f == "":
					continue
				if not lues.has(f):
					var im := Image.new()
					im.load_webp_from_buffer(FileAccess.get_file_as_bytes(RACINE + f))
					im.generate_mipmaps(x == "relief")
					lues[f] = ImageTexture.create_from_image(im)
				if x == "couleur":
					mat.albedo_texture = lues[f]
				else:
					mat.normal_enabled = true
					mat.normal_texture = lues[f]
	n.free()


static func a_des_personnages() -> bool:
	return personnage("m") != null and personnage("f") != null


# ================================================================ préparation (sur le PC de Cédric)
static var _dit: PackedStringArray = []
static var _sexe := ""
static var _images := {}             # nom du fichier -> Image, pour le personnage en cours


static func _dire(t: String) -> void:
	print(t)
	_dit.append(t)


static func preparer(source: String, sortie := "") -> bool:
	_dit = []
	if sortie == "":
		sortie = OS.get_executable_path().get_base_dir().path_join(PAQUET)
	_dire("Dossier lu : " + source)
	var fichiers := _lister(source)
	if fichiers.is_empty():
		_dire("ÉCHEC : ce dossier est vide ou introuvable.")
		return false
	var paquet := PCKPacker.new()
	var tmp := ProjectSettings.globalize_path("user://preparation/")
	DirAccess.make_dir_recursive_absolute(tmp)
	var faits := 0
	if paquet.pck_start(sortie) != OK:
		_dire("ÉCHEC : impossible d'écrire " + sortie + " (le jeu est-il ouvert ?)")
		return false
	for sexe in ["m", "f"]:
		_images = {}
		var scene := _preparer_personnage(fichiers, sexe)
		if scene == null:
			continue
		var f := tmp.path_join("personnage_%s.scn" % sexe)
		var emballe := PackedScene.new()
		if emballe.pack(scene) == OK and ResourceSaver.save(emballe, f, ResourceSaver.FLAG_COMPRESS) == OK:
			paquet.add_file(RACINE + "personnage_%s.scn" % sexe, f)
			faits += 1
			for nom in _images:
				var w := tmp.path_join(nom)
				(_images[nom] as Image).save_webp(w, true, 0.85)
				paquet.add_file(RACINE + nom, w)
		scene.free()
	var ok: bool = faits > 0 and paquet.flush() == OK
	_dire("%s : %d personnage(s) dans %s" % ["Terminé" if ok else "ÉCHEC", faits, sortie])
	var j := FileAccess.open(sortie.get_base_dir().path_join("modeles-rapport.txt"), FileAccess.WRITE)
	if j:
		j.store_string("\r\n".join(_dit))
	return ok


static func _lister(d: String, profondeur := 0) -> PackedStringArray:
	var r := PackedStringArray()
	for f in DirAccess.get_files_at(d):
		r.append(d.path_join(f))
	if profondeur < 8:
		for s in DirAccess.get_directories_at(d):
			r.append_array(_lister(d.path_join(s), profondeur + 1))
	return r


## « male » est aussi dans « female » : on regarde la femme d'abord.
static func sexe_de(chemin: String) -> String:
	var t := chemin.to_lower()
	for m in ["female", "femme", "woman", "girl"]:
		if t.contains(m):
			return "f"
	for m in ["male", "homme", "man_", "_man", "boy"]:
		if t.contains(m):
			return "m"
	return ""


static func piece_de(fichier: String) -> int:
	var t := fichier.get_file().to_lower()
	for k in PIECES.size():
		for m in PIECES[k][0]:
			if t.contains(m):
				return k
	return -1


static func _preparer_personnage(fichiers: PackedStringArray, sexe: String) -> Node3D:
	_sexe = sexe
	var modeles := Array(fichiers).filter(func(f): return f.get_extension().to_lower() in ["fbx", "glb", "gltf"] and sexe_de(f.get_file()) == sexe)
	# les deux squelettes se valent : on prend celui de Mixamo s'il y a le choix, plus léger
	modeles.sort_custom(func(a, b): return int(a.to_lower().contains("mixamo")) > int(b.to_lower().contains("mixamo")))
	var corps := modeles.filter(func(f): return piece_de(f) < 0)
	if corps.is_empty():
		_dire("Personnage « %s » : aucun modèle trouvé." % sexe)
		return null
	var racine: Node3D = null
	var os := {}
	for f in corps:
		racine = _lire_scene(f)
		if racine:
			var sk := _squelette(racine)
			os = CorpsSquelette.reconnaitre(sk) if sk else {}
			if CorpsSquelette.manquants(os).is_empty():
				_dire("Personnage « %s » : %s — %d os, tous reconnus" % [sexe, f.get_file(), sk.get_bone_count()])
				break
			_dire("%s écarté : %s" % [f.get_file(), "pas de squelette" if sk == null else "os non reconnus : " + ", ".join(CorpsSquelette.manquants(os))])
			if sk:
				_dire("   noms des os : " + ", ".join(range(sk.get_bone_count()).map(func(i): return sk.get_bone_name(i))))
			racine.free()
			racine = null
	if racine == null:
		return null
	racine.name = "Perso"
	var sq := _squelette(racine)
	var dossier: String = corps[0].get_base_dir()
	for f in modeles:
		var k := piece_de(f)
		if k >= 0 and f.get_base_dir() == dossier and sq.get_node_or_null(str(PIECES[k][1])) == null:
			_joindre(sq, f, k, os)
	var textures := Array(fichiers).filter(func(f): return f.get_extension().to_lower() in ["png", "jpg", "jpeg", "tga", "webp"] and sexe_de(f.trim_prefix(dossier)) == sexe)
	_habiller(racine, textures)
	_possession(racine, racine)
	return racine


static func _lire_scene(f: String) -> Node3D:
	var doc: GLTFDocument = FBXDocument.new() if f.get_extension().to_lower() == "fbx" else GLTFDocument.new()
	var etat: GLTFState = FBXState.new() if doc is FBXDocument else GLTFState.new()
	etat.use_named_skin_binds = true
	etat.create_animations = false
	# l'importateur cherche les images dans un dossier que les packs n'ont pas : ses plaintes ne veulent rien dire,
	# les bonnes images sont prises ensuite (_preparer_personnage)
	Engine.print_error_messages = false
	var lu := doc.append_from_file(f, etat, 0, f.get_base_dir())
	Engine.print_error_messages = true
	if lu != OK:
		_dire("Illisible : " + f.get_file())
		return null
	return doc.generate_scene(etat) as Node3D


static func _squelette(n: Node) -> Skeleton3D:
	var mieux: Skeleton3D = n as Skeleton3D
	for s in n.find_children("*", "Skeleton3D", true, false):
		if mieux == null or (s as Skeleton3D).get_bone_count() > mieux.get_bone_count():
			mieux = s
	return mieux


static func _maillages(n: Node) -> Array:
	return n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else [])


## Une pièce détachée : si elle a le même squelette, elle bouge avec le corps ; sinon elle est accrochée à un os.
static func _joindre(sq: Skeleton3D, f: String, k: int, os: Dictionary) -> void:
	var s := _lire_scene(f)
	if s == null:
		return
	var nom: String = PIECES[k][1]
	var groupe := Node3D.new()
	groupe.name = nom
	var sien := _squelette(s)
	for m: MeshInstance3D in _maillages(s):
		var n := MeshInstance3D.new()
		n.name = m.name
		n.mesh = m.mesh
		for i in m.mesh.get_surface_count():
			n.set_surface_override_material(i, m.get_active_material(i))
		if sien and m.skin:
			n.skin = m.skin
			groupe.add_child(n)
			n.set_meta("pele", true)
		else:
			n.transform = _vers(m, s)
			groupe.add_child(n)
	if groupe.get_children().any(func(x): return x.has_meta("pele")):
		sq.add_child(groupe)
		for x in groupe.get_children():
			x.remove_meta("pele")
			(x as MeshInstance3D).skeleton = NodePath("../..")
	else:
		var a := BoneAttachment3D.new()
		a.name = nom
		sq.add_child(a)
		var role: String = PIECES[k][2]
		a.bone_name = sq.get_bone_name(os[role][-1] if os[role] is Array else os[role])
		groupe.name = "forme"
		a.add_child(groupe)
		groupe.transform = (_vers(sq, _racine(sq)) * sq.get_bone_global_rest(a.bone_idx if a.bone_idx >= 0 else sq.find_bone(a.bone_name))).affine_inverse()
	_dire("   + %s (%s)" % [nom, f.get_file()])
	s.free()


static func _racine(n: Node) -> Node:
	while n.get_parent():
		n = n.get_parent()
	return n


static func _vers(n: Node3D, haut: Node) -> Transform3D:
	var t := Transform3D()
	var c: Node = n
	while c and c != haut:
		if c is Node3D:
			t = (c as Node3D).transform * t
		c = c.get_parent()
	return t


## Matériaux : couleur et relief d'après le nom (M_Cloth cherche T_Cloth_BaseColor et T_Cloth_Normal), en 1024 px.
## Les expressions du visage sont retirées et des versions allégées ajoutées : une ville entière doit rester fluide.
static func _habiller(racine: Node3D, textures: Array) -> void:
	var couleurs := textures.filter(func(f): return _mots(f).any(func(m): return m in ["basecolor", "albedo", "diffuse", "color", "basemap"]))
	var reliefs := textures.filter(func(f): return f.to_lower().contains("normal") and not f.to_lower().contains("directx"))
	var faits := {}
	for m: MeshInstance3D in _maillages(racine):
		var im := ImporterMesh.new()
		for i in m.mesh.get_surface_count():
			var vieux := m.get_active_material(i)
			var nom := vieux.resource_name if vieux else ""
			if nom == "":
				nom = str((m.mesh as ArrayMesh).surface_get_name(i))
			if not faits.has(nom):
				faits[nom] = _materiau(nom, vieux, couleurs, reliefs)
			var t := m.mesh.surface_get_arrays(i)
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, t, [], {}, faits[nom], nom, m.mesh.surface_get_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
			m.set_surface_override_material(i, null)
		im.generate_lods(60.0, 25.0, [])
		m.mesh = im.get_mesh()
	_dire("   triangles : %d ; matériaux : %s" % [_maillages(racine).reduce(func(n, m): return n + _triangles(m.mesh), 0), ", ".join(faits.keys())])


static func _triangles(m: Mesh) -> int:
	var n := 0
	for i in m.get_surface_count():
		n += (m as ArrayMesh).surface_get_array_index_len(i) / 3
	return n


static func _mots(f: String) -> Array:
	return Array(f.get_file().get_basename().to_lower().replace("-", "_").replace(" ", "_").split("_", false))


## Le fichier dont le nom ressemble le plus à celui du matériau (« organik » vaut « organic »).
static func _plus_proche(nom: String, choix: Array) -> String:
	var mieux := ""
	var note := 0.62
	for f in choix:
		for a in _mots(nom + ".x"):
			for b in _mots(f):
				if a.length() > 2 and b.length() > 2 and not b in ["basecolor", "normal", "opengl", "color"]:
					var s: float = a.similarity(b)
					if s > note:
						note = s
						mieux = f
	return mieux


static func _materiau(nom: String, vieux: Material, couleurs: Array, reliefs: Array) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = nom
	m.roughness = 0.85
	m.metallic_specular = 0.25
	var c := _plus_proche(nom, couleurs)
	if c != "":
		m.set_meta("couleur", _ranger(nom, "couleur", Image.load_from_file(c)))
		var r := _plus_proche(nom, reliefs)
		if r != "":
			m.set_meta("relief", _ranger(nom, "relief", Image.load_from_file(r)))
	elif vieux is BaseMaterial3D:
		m.albedo_color = (vieux as BaseMaterial3D).albedo_color
		if (vieux as BaseMaterial3D).albedo_texture:
			m.set_meta("couleur", _ranger(nom, "couleur", (vieux as BaseMaterial3D).albedo_texture.get_image()))
	_dire("   %s : %s" % [nom if nom != "" else "(sans nom)", c.get_file() if c != "" else ("texture du modèle" if str(m.get_meta("couleur", "")) != "" else "PAS DE TEXTURE TROUVÉE")])
	return m


## Réduit une image et la met de côté pour le paquet ; rend son nom.
static func _ranger(nom: String, quoi: String, im: Image) -> String:
	if im == null or im.is_empty():
		return ""
	if im.is_compressed():
		im.decompress()
	var g := maxi(im.get_width(), im.get_height())
	if g > TAILLE_TEXTURE:
		im.resize(im.get_width() * TAILLE_TEXTURE / g, im.get_height() * TAILLE_TEXTURE / g, Image.INTERPOLATE_LANCZOS)
	im.convert(Image.FORMAT_RGBA8 if quoi == "couleur" and im.detect_alpha() != Image.ALPHA_NONE else Image.FORMAT_RGB8)
	var f := "%s_%s_%s.webp" % [_sexe, nom.validate_filename().replace(" ", "_"), quoi]
	_images[f] = im
	return f


## Tout doit appartenir à la racine pour être gardé dans la scène emballée.
static func _possession(n: Node, racine: Node) -> void:
	for c in n.get_children():
		c.owner = racine
		_possession(c, racine)
