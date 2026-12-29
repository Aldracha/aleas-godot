class_name Monde
extends RefCounted
## La vallée : relief et ressources initiales. Lu à l'identique par le serveur et par le client,
## pour que la hauteur du sol calculée par le serveur (qui fait autorité) soit celle qu'on voit.

var taille: int
var espacement: float
var niveau_eau: float
var hauteurs: PackedFloat32Array
var base := ""
var meta: Dictionary
var ressources: Array    # [id, type, x, z, rotation, echelle]
var _points_eau: Array[Vector2] = []
var _par_id := {}         # id -> ressource (les ids ne sont pas les indices : la capitale en retire)


static func charger(base: String) -> Monde:
	var m := Monde.new()
	m.meta = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	m.taille = int(m.meta.taille)
	m.espacement = float(m.meta.espacement)
	m.niveau_eau = float(m.meta.niveau_eau)
	m.base = base
	m.hauteurs = m.octets("hauteurs").to_float32_array()
	assert(m.hauteurs.size() == m.taille * m.taille, "fichier de hauteurs incomplet")
	m.ressources = m.meta.ressources
	return m


## Un fichier brut de la carte (hauteurs, controle, couleur) : .gz compressé, ou .bin.
func octets(quoi: String) -> PackedByteArray:
	if FileAccess.file_exists("%s_%s.gz" % [base, quoi]):
		return FileAccess.get_file_as_bytes("%s_%s.gz" % [base, quoi]).decompress(taille * taille * 4, FileAccess.COMPRESSION_GZIP)
	return FileAccess.get_file_as_bytes("%s_%s.bin" % [base, quoi])


## Hauteur du sol (interpolation bilinéaire, 1 point par mètre).
func hauteur(x: float, z: float) -> float:
	var fx := clampf(x / espacement, 0.0, taille - 1.001)
	var fz := clampf(z / espacement, 0.0, taille - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var i := iz * taille + ix
	var h0 := lerpf(hauteurs[i], hauteurs[i + 1], tx)
	var h1 := lerpf(hauteurs[i + taille], hauteurs[i + taille + 1], tx)
	return lerpf(h0, h1, tz)


## La ressource d'identifiant id ([id, type, x, z, rotation, echelle]), ou [] si elle n'existe pas.
func ressource(id: int) -> Array:
	if _par_id.size() != ressources.size():
		_par_id.clear()
		for r in ressources:
			_par_id[int(r[0])] = r
	return _par_id.get(id, [])


func profondeur_eau(x: float, z: float) -> float:
	return niveau_eau - hauteur(x, z)


## Vrai s'il y a de l'eau buvable à moins de `portee` mètres.
func eau_proche(x: float, z: float, portee: float) -> bool:
	for p in meta.get("puits", []):
		if Vector2(x - float(p.x), z - float(p.z)).length() < portee + 0.9:
			return true
	for i in 12:
		var a := TAU * i / 12.0
		for r in [portee * 0.5, portee]:
			if profondeur_eau(x + cos(a) * r, z + sin(a) * r) > 0.15:
				return true
	return profondeur_eau(x, z) > 0.15


func position_3d(x: float, z: float) -> Vector3:
	return Vector3(x, hauteur(x, z), z)


func point(nom: String) -> Vector2:
	return Vector2(float(meta[nom].x), float(meta[nom].z))


## Points de la berge où l'on peut boire (calculés une fois ; utilisés par les robots).
func points_eau() -> Array[Vector2]:
	if _points_eau.is_empty():
		for zz in range(8, taille - 8, 6):
			for xx in range(8, taille - 8, 6):
				var p := profondeur_eau(xx, zz)
				if p < -0.3 and p > -2.0 and eau_proche(xx, zz, 2.2):
					_points_eau.append(Vector2(xx, zz))
	return _points_eau
