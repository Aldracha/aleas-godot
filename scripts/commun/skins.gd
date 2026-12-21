class_name Skins
extends RefCounted
## Skins des personnages, au format Minecraft (64 x 64, ou HD 128 / 256 / 512 avec les mêmes proportions).
##
## Trois sources, sans toucher au code :
##   1. les skins du jeu : res://personnages/skins/*.png (noms affichés dans donnees/skins.json) ;
##   2. les skins personnelles : un dossier « skins » à côté du jeu (Windows), ou le dossier de données
##      user://skins (toutes plates-formes). Il suffit d'y déposer un PNG et de relancer le jeu (ou « Recharger »).
## Une skin personnelle est envoyée au serveur en rejoignant la partie ; il la vérifie, la garde dans la
## sauvegarde et la transmet aux autres joueurs qui la demandent. Son identifiant (« perso_ » + empreinte) est
## calculé sur le contenu du fichier : deux joueurs avec la même image partagent la même skin.

const TAILLES := [64, 128, 256, 512]
const OCTETS_MAX := 98304            # 96 Kio par PNG (une skin HD 256 px pèse en général 10 à 40 Kio)
const PREFIXE := "perso_"
const DOSSIER_UTILISATEUR := "user://skins"

static var textures := {}            # id -> Texture2D (skins personnelles chargées ou reçues)
static var octets := {}              # id -> PackedByteArray (les siennes, à envoyer au serveur)
static var _demandees := {}          # id -> true : déjà demandées au serveur
static var demande: Callable          # branché par Reseau : demande(id) envoie c_skin au serveur
static var _recues_rappels: Array[Callable] = []


# ================================================================ commun (serveur et client)
static func id_de(png: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	h.update(png)
	return PREFIXE + h.finish().hex_encode().left(16)


static func est_perso(id: String) -> bool:
	return id.begins_with(PREFIXE)


## Nom de skin acceptable venant d'un client (évite les chemins farfelus).
static func nom_valide(id: String) -> bool:
	if id.length() < 1 or id.length() > 40:
		return false
	for c in id:
		if not (c >= "a" and c <= "z") and not (c >= "0" and c <= "9") and c != "_":
			return false
	return true


## Vérifie un PNG reçu : renvoie [id, image] ou [« », raison du refus].
static func verifier(png: PackedByteArray) -> Array:
	if png.is_empty() or png.size() > OCTETS_MAX:
		return ["", "fichier trop lourd (%d Kio au plus)" % (OCTETS_MAX / 1024)]
	var img := Image.new()
	if img.load_png_from_buffer(png) != OK:
		return ["", "ce n'est pas une image PNG"]
	if img.get_width() != img.get_height() or not img.get_width() in TAILLES:
		return ["", "format %d x %d : une skin fait 64 x 64 (ou 128, 256, 512 en HD)" % [img.get_width(), img.get_height()]]
	return [id_de(png), img]


# ================================================================ client
## Liste des skins proposées à l'accueil : [{id, nom, source}] (source : « jeu » ou le chemin du fichier perso).
static func catalogue() -> Array:
	var liste := []
	var noms: Dictionary = Donnees.lire("res://donnees/skins.json") if FileAccess.file_exists("res://donnees/skins.json") else {}
	var du_jeu: Dictionary = noms.get("jeu", {})
	var caches: Array = noms.get("non_proposees", [])
	for id in du_jeu:
		liste.append({"id": id, "nom": du_jeu[id], "source": "jeu"})
	for f in _fichiers_du_jeu():
		var id: String = f.get_basename()
		if not du_jeu.has(id) and not id in caches and nom_valide(id):
			liste.append({"id": id, "nom": id.capitalize(), "source": "jeu"})
	for chemin in fichiers_perso():
		var png := FileAccess.get_file_as_bytes(chemin)
		var v := verifier(png)
		var entree := {"id": "", "nom": "%s (perso)" % chemin.get_file().get_basename(), "source": chemin, "erreur": ""}
		if v[0] == "":
			entree.erreur = v[1]
		else:
			entree.id = v[0]
			octets[v[0]] = png
			textures[v[0]] = ImageTexture.create_from_image(v[1])
		liste.append(entree)
	return liste


static func _fichiers_du_jeu() -> Array:
	var res := []
	for f in ResourceLoader.list_directory("res://personnages/skins/"):
		if f.ends_with(".png"):
			res.append(f)
	return res


## Dossiers où déposer ses skins : à côté de l'exécutable (PC exporté) et user://skins.
static func dossiers_perso() -> Array:
	var d := [DOSSIER_UTILISATEUR]
	if not OS.has_feature("editor") and not OS.has_feature("web"):
		d.push_front(OS.get_executable_path().get_base_dir().path_join("skins"))
	return d


static func fichiers_perso() -> Array:
	var res := []
	for dossier in dossiers_perso():
		var da := DirAccess.open(dossier)
		if da == null:
			continue
		for f in da.get_files():
			if f.to_lower().ends_with(".png"):
				res.append(dossier.path_join(f))
	res.sort()
	return res


static func creer_dossier_utilisateur() -> String:
	DirAccess.make_dir_recursive_absolute(DOSSIER_UTILISATEUR)
	return ProjectSettings.globalize_path(DOSSIER_UTILISATEUR)


## Texture d'une skin perso (null si on ne l'a pas encore : elle est alors demandée au serveur, une fois).
static func texture(id: String) -> Texture2D:
	if textures.has(id):
		return textures[id]
	if not _demandees.has(id) and demande.is_valid():
		_demandees[id] = true
		demande.call(id)
	return null


## Skin reçue du serveur : on la vérifie à notre tour, puis on prévient les personnages qui l'attendaient.
static func recevoir(id: String, png: PackedByteArray) -> void:
	var v := verifier(png)
	if v[0] == "":
		return
	textures[id] = ImageTexture.create_from_image(v[1])
	for rappel in _recues_rappels:
		if rappel.is_valid():
			rappel.call(id, textures[id])


static func a_la_reception(rappel: Callable) -> void:
	_recues_rappels.append(rappel)


static func oublier_demandes() -> void:
	_demandees.clear()
