class_name Nature
extends RefCounted
## Arbres, plantes et roches du Stylized Nature MegaKit de Quaternius (CC0), préparés par outils/nature_quaternius.py.
##   Nature.maillage("CommonTree_1", 0)    de près (0), à mi-distance (1), de loin (2)
##   Nature.materiau()                     un seul matériau pour tout ; les variantes (« rouge », « roux »…) ont le leur

const DOSSIER := "res://modeles/nature/"
## Feuillages au choix : [cœur, dehors]
const VARIANTES := {
	"rouge": [Color("4a0f10"), Color("b8342a")], "roux": [Color("5c2a0c"), Color("d9822b")], "dore": [Color("5f4410"), Color("e2bf3c")], "rose": [Color("7a3350"), Color("f0a9c4")],
	"vert": [Color("1c3a14"), Color("7da03c")],
}

static var _octets := PackedByteArray()
static var _tete := {}
static var _m := {}
static var _mats := {}
static var _saison := []


static func _lire() -> void:
	if not _tete.is_empty() or not FileAccess.file_exists(DOSSIER + "pieces.gz"):
		return
	var b := FileAccess.get_file_as_bytes(DOSSIER + "pieces.gz").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var n := b.decode_u32(0)
	_tete = JSON.parse_string(b.slice(4, 4 + n).get_string_from_utf8())
	_octets = b.slice(4 + n)


static func existe(nom: String) -> bool:
	_lire()
	return _tete.has(nom.get_slice("@", 0))


static func noms() -> Array:
	_lire()
	return _tete.keys()


static func niveaux(nom: String) -> int:
	_lire()
	return (_tete.get(nom.get_slice("@", 0), []) as Array).size()


## Les tableaux d'un modèle, au format de Mesh. `nom` peut porter une variante (« TwistedTree_1@vert ») : la forme est la même.
static func tableaux(nom: String, niveau := 0) -> Array:
	_lire()
	var L: Array = _tete[nom.get_slice("@", 0)]
	var e: Dictionary = L[mini(niveau, L.size() - 1)]
	var tr := func(k: String) -> PackedByteArray: return _octets.slice(int(e[k][0]), int(e[k][1]))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = tr.call("v").to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = tr.call("n").to_vector3_array()
	a[Mesh.ARRAY_TEX_UV] = tr.call("u").to_vector2_array()
	a[Mesh.ARRAY_TEX_UV2] = tr.call("s").to_vector2_array()
	a[Mesh.ARRAY_COLOR] = tr.call("c").to_color_array()
	a[Mesh.ARRAY_INDEX] = tr.call("i").to_int32_array()
	return a


static func maillage(nom: String, niveau := 0) -> ArrayMesh:
	var cle := "%s/%d" % [nom.get_slice("@", 0), mini(niveau, niveaux(nom) - 1)]
	if not _m.has(cle):
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, tableaux(nom, niveau))
		m.custom_aabb = m.get_aabb().grow(0.12 if m.get_aabb().size.y > 1.5 else 0.03)          # la place du vent
		_m[cle] = m
	return _m[cle]


static func materiau(variante := "") -> ShaderMaterial:
	if not _mats.has(variante):
		var mat: ShaderMaterial
		if variante == "buisson":                      # les buissons gardent leurs feuilles l'hiver
			mat = materiau().duplicate()
		elif variante == "":
			mat = ShaderMaterial.new()
			mat.shader = load(DOSSIER + "nature.gdshader")
			mat.set_shader_parameter("matieres", load(DOSSIER + "matieres.webp"))
		else:
			mat = materiau().duplicate()
			var V: Array = VARIANTES[variante]
			for k in ["feuillu", "rond", "pin"]:
				mat.set_shader_parameter(k + "_sombre", V[0])
				mat.set_shader_parameter(k + "_clair", V[1])
		_mats[variante] = mat
		if not _saison.is_empty() and not variante in ["", "buisson"]:
			regler_saison(_saison[0], _saison[1])
	return _mats[variante]


## La saison, pour toute la végétation (celle de la carte et celle qu'on a posée).
static func regler_saison(saison: String, teinte_herbe := Color.WHITE) -> void:
	_saison = [saison, teinte_herbe]
	for v in ["", "buisson"]:
		materiau(v)
	for v in _mats:
		var m: ShaderMaterial = _mats[v]
		m.set_shader_parameter("automne", (0.35 if v == "buisson" else 1.0) if saison == "automne" and v in ["", "vert", "buisson"] else 0.0)
		m.set_shader_parameter("nu", 1.0 if saison == "hiver" and v != "buisson" else 0.0)
		m.set_shader_parameter("neige", 1.0 if saison == "hiver" else 0.0)
		m.set_shader_parameter("herbe", teinte_herbe)
