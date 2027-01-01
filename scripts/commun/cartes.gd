class_name Cartes
extends RefCounted
## Les cartes du jeu : le val, et celles qu'on a dessinées dans le mode créatif et mises « en jeu » (Creation.jeu.jouable). Une carte
## est un projet créatif, en un fichier. On en cherche dans cartes/ (fournies), puis dans les projets du joueur : à nom égal, le sien
## l'emporte. Un projet « retouche du val » (terrain.calque) s'ajoute à la carte principale sans toucher à sa ville.
##
## Le serveur fait foi : un joueur qui n'a pas la carte, ou qui en a une autre version, la reçoit en arrivant (Reseau).
## Doc : docs/cartes.md

const PRINCIPALE := "val"
const REGLAGES := "user://cartes.json"

static var _l := {}                    # clé -> {cle, titre, texte, md5, calque, fichier, passages}
static var _lu := false
static var dossier_force := ""         # tests : ne regarder que là


static func dossiers() -> Array:
	if dossier_force != "":
		return [dossier_force]
	var d := ["res://cartes", Creation.DOSSIER, Creation.dossier_a_cote()]
	var a := OS.get_cmdline_user_args()
	if a.has("--cartes"):
		d.append(a[a.find("--cartes") + 1])
	return d.filter(func(x): return x != "")


## La clé d'un projet : le nom de son fichier, ou « val » s'il retouche la carte principale.
static func cle_de(fichier: String, terrain: Dictionary) -> String:
	return PRINCIPALE if str(terrain.get("calque", "")) == PRINCIPALE else fichier.get_file().get_basename()


## Les cartes fournies que le joueur ne veut pas (le col d'exemple…).
static func retirees() -> Array:
	var j: Variant = JSON.parse_string(FileAccess.get_file_as_string(REGLAGES)) if FileAccess.file_exists(REGLAGES) else null
	return j.get("retirees", []) if j is Dictionary else []


static func retirer(fichier: String, oui: bool) -> void:
	var l := retirees().filter(func(f): return f != fichier.get_file())
	if oui:
		l.append(fichier.get_file())
	var f := FileAccess.open(REGLAGES, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"retirees": l}))
		f.close()
	oublier()


## Les cartes livrées avec le jeu : [{fichier, nom, jouee (pas retirée), reprise (le joueur a la sienne, du même nom)}].
static func fournies() -> Array:
	var l := []
	var non := retirees()
	if DirAccess.dir_exists_absolute("res://cartes"):
		for f in DirAccess.get_files_at("res://cartes"):
			if f.ends_with(".json"):
				var j: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://cartes".path_join(f)))
				if j is Dictionary:
					l.append({"fichier": "res://cartes".path_join(f), "nom": str(j.get("nom", f)), "jouee": not f in non, "reprise": FileAccess.file_exists(Creation.DOSSIER.path_join(f))})
	return l


static func oublier() -> void:
	_lu = false


static func lire() -> Dictionary:
	if _lu:
		return _l
	_lu = true
	_l = {}
	var non := retirees()
	for d in dossiers():
		if not DirAccess.dir_exists_absolute(d):
			continue
		var choisis := {}                                # dans un même dossier, la retouche du val la plus récente
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".json") or f == "bibliotheque.json" or (str(d).begins_with("res://") and f in non):
				continue
			var ch: String = str(d).path_join(f)
			var texte := FileAccess.get_file_as_string(ch)
			if not texte.contains("\"jouable\":true"):
				continue
			var j: Variant = JSON.parse_string(texte)
			if not (j is Dictionary and j.has("elements") and j.get("jeu", {}).get("jouable", false)):
				continue
			var x := _entree(f, texte, j)
			x.fichier = ch
			x.t = FileAccess.get_modified_time(ch)
			if not choisis.has(x.cle) or int(choisis[x.cle].t) < int(x.t):
				choisis[x.cle] = x
		_l.merge(choisis, true)
	return _l


static func _entree(fichier: String, texte: String, j: Dictionary) -> Dictionary:
	var t: Dictionary = j.get("terrain", {})
	var cle := cle_de(fichier, t)
	return {"cle": cle, "titre": titre_de(cle, str(j.get("nom", cle))), "texte": texte, "md5": texte.md5_text(), "calque": t.has("calque"),
		"passages": (j.elements as Array).filter(func(e): return e.get("g", "") == "passage").map(func(e): return {"nom": str(e.get("nom", "")), "vers": str(e.get("vers", "")), "arr": str(e.get("arr", ""))})}


static func titre_de(cle: String, nom: String) -> String:
	return str(Donnees.village.get("nom_carte", "Le Val")) if cle == PRINCIPALE else nom


static func existe(cle: String) -> bool:
	return cle == PRINCIPALE or lire().has(cle)


static func titre(cle: String) -> String:
	return lire()[cle].titre if lire().has(cle) else titre_de(cle, cle)


## Toutes les clés, la principale d'abord.
static func cles() -> Array:
	var l := lire().keys().filter(func(k): return k != PRINCIPALE)
	l.sort()
	return [PRINCIPALE] + l


## Ce que le client doit savoir pour charger cette carte : md5 vide pour le val sans retouche.
static func infos(cle: String) -> Dictionary:
	var x: Dictionary = lire().get(cle, {})
	return {"cle": cle, "titre": titre(cle), "md5": str(x.get("md5", ""))}


static func texte(cle: String) -> String:
	return str(lire().get(cle, {}).get("texte", ""))


# ================================================================ reçues d'un serveur
const RECUES := "user://cartes_recues"


## La carte que le serveur annonce, si on l'a déjà : la nôtre, ou une reçue un autre jour. null : il faut la demander.
static func retrouver(i: Dictionary) -> Variant:
	var md5 := str(i.get("md5", ""))
	if md5 == "":
		return ""
	if infos(str(i.cle)).md5 == md5:
		return texte(str(i.cle))
	var ch := RECUES.path_join(md5 + ".json")
	if FileAccess.file_exists(ch):
		var t := FileAccess.get_file_as_string(ch)
		if t.md5_text() == md5:
			return t
	return null


static func garder(md5: String, t: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(RECUES))
	var f := FileAccess.open(RECUES.path_join(md5 + ".json"), FileAccess.WRITE)
	if f:
		f.store_string(t)
		f.close()
