extends Node
## Données du jeu chargées une fois pour toutes (autoload « Donnees »).
## Les fichiers donnees/*.json sont faits pour être remplis depuis des tableurs.

var regles: Dictionary
var objets: Dictionary
var types_ressources: Dictionary
var recettes: Dictionary
var talents: Dictionary
var attributs: Dictionary
var commerce: Dictionary
var village: Dictionary
var atelier: Dictionary          # palier 2 : postes de travail
var cultures: Dictionary         # palier 2 : champs, cultures, péremption
var maitres: Dictionary          # palier 2 : maîtres et synergies
var qualite: Dictionary          # palier 2 : qualité des objets
var equipement: Dictionary       # palier 2 : emplacements, vêtements, armures
var saisons: Dictionary          # palier 5 : calendrier et saisons
var meteo: Dictionary            # palier 5 : météo et température
var vie: Dictionary              # palier 5 : âge
var factions: Dictionary         # palier 4 : factions et réputation
var foi: Dictionary              # palier 4 : foi (structure, contenu à venir du lore)
var construction: Dictionary     # construction phase A : modules, plans, réglages des chantiers
var capitale: Dictionary         # capitale fortifiée : enceinte, tours, porte, bâtiments, gardes (outils/generer_capitale.py)
var faune: Dictionary            # animaux, créatures, bandits (p8_faune.json)
var courrier: Dictionary         # lettres et boîtes aux lettres
var cartes: Dictionary           # cartes de la ville et de la région
var parcelles: Dictionary        # cadastre : zones, prix, usages, lots prédécoupés, prévôt (outils/generer_parcelles.py)
var charges: Dictionary          # poids, sacs, brouettes et charrettes (lot 5)
var chasse: Dictionary           # arc, pièges, pêche, nage, barque, saut (lot 6)
var elevage: Dictionary          # bêtes de ferme, enclos, montures (lot 7)
var vetements: Dictionary        # vêtements ajoutés avec les personnages HD
var depouilles: Dictionary       # corps à dépecer, fouiller, enterrer ; cimetière (29/12)
var portes_: Dictionary          # serrures, clés, enseignes (29/12)
var couture: Dictionary          # atelier de couture : formes, étoffes, teintures, motifs, ornements (1er janvier)
var obstacles := {"filon": 0.78, "modeles": {}}      # troncs et rochers qui arrêtent le pas (2 janvier)
var serrures: Dictionary         # crochetage : niveaux de serrure, crochets, bruit (1er janvier)
var bornage := {}                  # bornage des terrains (p19_bornage.json)
var lumieres: Dictionary         # torches, lanternes, foyers de cuisson (29/12)
var apparence: Dictionary        # corps, coiffures, barbes, vêtements portés, âge et corpulence (lot 4)
var meubles: Dictionary         # mobilier et décor (p24_meubles.json)
var corps3d := {}                # corps d'Aléas : réglages du visage, couleurs des habits (29/12)
var art: Dictionary             # tableaux, tapis, bas-reliefs : formats, palette (p23_art.json)
var animaux := {}                  # animaux animés de Quaternius (p28_animaux.json)
var modeles := {}                  # mode créatif : modèles fournis (p27_modeles.json)
var creation := {}                 # mode créatif : catalogue, murs à tracer, postures (p26_creation.json)
var metaux: Dictionary          # filons, lingots, forge (p20_metaux.json)
var grottes: Array               # grottes de la carte (outils/generer_val.py)
var monde: Monde
var carte := ""                  # nom de la carte chargée
var dessinee: CarteCreation      # ce que le mode créatif y a mis : toute la carte, ou des retouches du val (null : rien)
var climat := {}                 # biome de la carte : {aspect (saison montrée), chaleur (degrés en plus)}
const CARTE := "val"             # celle du jeu ; « vallee » (512 m, avant le 29/12) sert encore aux tests : --carte vallee


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var k := a.find("--carte")
	_lire_carte(a[k + 1] if k >= 0 and k + 1 < a.size() else CARTE)


func _ready() -> void:
	_degager()


# ================================================================ plusieurs cartes à la fois
## Ce qui change d'une carte à l'autre (ville, habitants, parcelles, bêtes, monde…) est dans les variables ci-dessus. Le serveur
## fait vivre plusieurs cartes et le client n'en montre qu'une : chacun active la sienne avant de travailler, et la remet après.
var carte_active := "val"        # celle dont les données sont en place
var carte_au_repos := "val"      # celle que le joueur a sous les yeux (ou la principale, sur un serveur)
var _rangees := {}               # clé -> {md5, v: {variable: valeur}}
var _variables := PackedStringArray()


## Met en place les données de cette carte. Rien à faire si elle y est déjà.
func activer(cle: String) -> void:
	if cle == carte_active or not _rangees.has(cle):
		return
	_ranger()
	var v: Dictionary = _rangees[cle].v
	for k in _variables:
		set(k, v[k])
	carte_active = cle


func _ranger() -> void:
	if _variables.is_empty():
		for p in get_script().get_script_property_list():
			var n := str(p.name)
			if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and not n.begins_with("_") and not n.begins_with("carte_"):
				_variables.append(n)
	var v := {}
	for k in _variables:
		v[k] = get(k)
	_rangees[carte_active] = {"md5": str(_rangees.get(carte_active, {}).get("md5", "")), "v": v}


## Prépare une carte dessinée (texte : le projet ; vide : le val tel quel) sans changer celle qui est active.
func preparer(cle: String, texte := "") -> void:
	var md5 := texte.md5_text() if texte != "" else ""
	if carte_active == cle and not _rangees.has(cle) and md5 == "":
		_ranger()
		return
	if _rangees.has(cle) and _rangees[cle].md5 == md5:
		return
	var avant := carte_active
	_ranger()
	_lire_carte(CARTE)
	_degager()
	dessinee = null
	climat = {}
	if texte != "":
		dessinee = CarteCreation.new(cle, JSON.parse_string(texte))
		dessinee.preparer()
	carte_active = cle
	_rangees[cle] = {"md5": md5, "v": {}}
	_ranger()
	if avant != cle:
		activer(avant)


## Oublie les cartes préparées, sauf le val, qui redevient comme au départ (nouvelle partie, tests).
func revenir_au_val() -> void:
	_rangees.clear()
	if dessinee != null or carte_active != CARTE:
		_lire_carte(CARTE)
		_degager()
	dessinee = null
	climat = {}
	carte_active = CARTE
	carte_au_repos = CARTE


func charger_carte(nom: String) -> void:
	_lire_carte(nom)
	_degager()


## Les arbres et rochers qui gênent la ville sont retirés, à l'identique sur le serveur et le client.
func _degager() -> void:
	if not capitale.is_empty():
		Capitale.filtrer_ressources(monde)
	Ramassage.semer(monde)


## Lit toutes les données, puis ce que la carte remplace (monde/<nom>_lieux.json) : places des PNJ, ville, parcelles, faune…
func _lire_carte(nom: String) -> void:
	carte = nom
	objets = {}
	_tout_lire()
	grottes = []
	var f := "res://monde/%s_lieux.json" % nom
	if FileAccess.file_exists(f):
		var L := lire(f)
		L.erase("_note")
		for cle in L:
			if L[cle] is Dictionary:
				_fondre(get(cle), L[cle])
			else:
				set(cle, L[cle])
	monde = Monde.charger("res://monde/" + nom)


## Nom de la carte et de son édition, écrit dans les sauvegardes : quand les maisons de la ville changent de place, on déménage.
func edition_carte() -> String:
	var e := int(capitale.get("edition", 1))
	return carte if e <= 1 else "%s.%d" % [carte, e]


## Remplace dans `a` ce que donne `b` : les dictionnaires se mêlent, le reste (listes, nombres) est remplacé.
static func _fondre(a: Dictionary, b: Dictionary) -> void:
	for k in b:
		if b[k] is Dictionary and a.get(k) is Dictionary:
			_fondre(a[k], b[k])
		else:
			a[k] = b[k]


func _tout_lire() -> void:
	regles = lire("res://donnees/regles.json")
	objets = lire("res://donnees/objets.json")
	types_ressources = lire("res://donnees/ressources.json")
	recettes = lire("res://donnees/recettes.json")
	talents = lire("res://donnees/talents.json").talents
	commerce = lire("res://donnees/commerce.json")
	village = lire("res://donnees/village.json")
	for d in [objets, types_ressources, recettes, commerce, village]:
		d.erase("_note")
	# palier 2 : les fichiers p2_* ajoutent leurs objets et recettes à la liste commune
	atelier = lire("res://donnees/p2_atelier.json")
	cultures = lire("res://donnees/p2_cultures.json")
	maitres = lire("res://donnees/p2_maitres.json")
	qualite = lire("res://donnees/p2_qualite.json")
	equipement = lire("res://donnees/p2_equipement.json")
	for source in [atelier, cultures, equipement]:
		objets.merge(source.get("objets", {}))
		recettes.merge(source.get("recettes", {}))
	recettes["champ"] = cultures.champ.recette
	saisons = lire("res://donnees/p5_saisons.json")
	meteo = lire("res://donnees/p5_meteo.json")
	vie = lire("res://donnees/p5_vie.json")
	attributs = lire("res://donnees/attributs.json")
	factions = lire("res://donnees/p4_factions.json")
	foi = lire("res://donnees/p4_foi.json")
	construction = lire("res://donnees/construction.json")
	objets.merge(construction.get("objets", {}))
	capitale = lire("res://donnees/capitale.json")
	for opt in [["faune", "res://donnees/p8_faune.json"], ["courrier", "res://donnees/p9_courrier.json"], ["cartes", "res://donnees/p9_cartes.json"],
			["parcelles", "res://donnees/p10_parcelles.json"], ["charges", "res://donnees/p11_charges.json"], ["chasse", "res://donnees/p12_chasse.json"],
			["elevage", "res://donnees/p13_elevage.json"], ["apparence", "res://donnees/p14_apparence.json"],
			["vetements", "res://donnees/p15_vetements.json"], ["depouilles", "res://donnees/p16_corps.json"], ["lumieres", "res://donnees/p17_lumieres.json"], ["portes_", "res://donnees/p18_portes.json"], ["serrures", "res://donnees/p31_serrures.json"],
			["bornage", "res://donnees/p19_bornage.json"], ["metaux", "res://donnees/p20_metaux.json"],
			["art", "res://donnees/p23_art.json"], ["meubles", "res://donnees/p24_meubles.json"], ["corps3d", "res://donnees/p25_corps.json"],
			["creation", "res://donnees/p26_creation.json"], ["modeles", "res://donnees/p27_modeles.json"], ["animaux", "res://donnees/p28_animaux.json"], ["couture", "res://donnees/p32_couture.json"], ["obstacles", "res://donnees/p33_obstacles.json"]]:
		if FileAccess.file_exists(opt[1]):
			set(opt[0], lire(opt[1]))
			objets.merge(get(opt[0]).get("objets", {}))
			recettes.merge(get(opt[0]).get("recettes", {}))
			commerce.articles.merge(get(opt[0]).get("articles", {}))
	cultures.cultures.merge(couture.get("cultures", {}))
	types_ressources.merge(metaux.get("types", {}))
	atelier.postes.merge(metaux.get("postes", {}))
	atelier.postes.merge(art.get("postes", {}))
	lumieres.lumieres.merge(meubles.get("lumieres", {}))
	charges.contenants.merge(meubles.get("contenants", {}))


static func lire(chemin: String) -> Dictionary:
	var texte := FileAccess.get_file_as_string(chemin)
	assert(texte != "", "fichier introuvable : " + chemin)
	return JSON.parse_string(texte)


func nom_objet(id: String) -> String:
	return objets.get(id, {}).get("nom", id)


func nom_qualite(q: String) -> String:
	return qualite.noms.get(q, q)


## Retrouve un objet par son identifiant ou par son nom (sans accents ni majuscules) : « hache de pierre », « hache ».
func objet_par_nom(texte: String) -> String:
	if objets.has(texte):
		return texte
	var t := _simplifier(texte)
	var partiel := ""
	for id in objets:
		var n := _simplifier(objets[id].nom)
		if n == t:
			return id
		if partiel == "" and (n.begins_with(t) or id.to_lower().ends_with(t)):
			partiel = id
	return partiel


static func _simplifier(t: String) -> String:
	t = t.to_lower().strip_edges()
	for paire in [["é", "e"], ["è", "e"], ["ê", "e"], ["à", "a"], ["â", "a"], ["î", "i"], ["ô", "o"], ["û", "u"], ["ù", "u"], ["ç", "c"], ["'", " "]]:
		t = t.replace(paire[0], paire[1])
	return t


func nom_talent(id: String) -> String:
	return talents.get(id, {}).get("nom", id)


## Montant en pièces de bronze -> « 2 argent 5 bronze »
func monnaie(bronze: int) -> String:
	var m: Dictionary = regles.monnaie
	var par_or: int = int(m.argent_en_bronze) * int(m.or_en_argent)
	var o := bronze / par_or
	var a := (bronze % par_or) / int(m.argent_en_bronze)
	var b := bronze % int(m.argent_en_bronze)
	var parts := []
	if o > 0:
		parts.append("%d or" % o)
	if a > 0:
		parts.append("%d argent" % a)
	if b > 0 or parts.is_empty():
		parts.append("%d bronze" % b)
	return " ".join(parts)


func titre_seuil(liste: Array, valeur: float) -> String:
	var t: String = liste[0][1]
	for s in liste:
		if valeur >= float(s[0]):
			t = s[1]
	return t
