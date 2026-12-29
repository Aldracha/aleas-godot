class_name Art
extends RefCounted
## Atelier d'art (lot 7 du 29/12) : tableaux au chevalet, tapis au métier à tisser, bas-reliefs au billot. Le dessin se fait
## chez le joueur (client/atelier_art.gd) ; le serveur vérifie la taille, les couleurs ou profondeurs permises par le niveau,
## compte les pots de couleurs et garde l'œuvre. Un exemplaire ne porte que le numéro de l'œuvre : le dessin ne voyage que
## vers ceux qui le regardent. Données : donnees/p23_art.json (outils/generer_art.py). Doc : docs/art.md

var sim: Simulation
var oeuvres := {}                  # "12" -> œuvre (Oeuvres)
var prochaine := 1


func _init(p_sim: Simulation) -> void:
	sim = p_sim


func R() -> Dictionary:
	return Donnees.art.reglages


static func niveau(j: Dictionary, g: String) -> float:
	return float(j.niveaux.get(Donnees.art.genres[g].talent, 0.0))


func de(e: Dictionary) -> Dictionary:
	return oeuvres.get(str(e.get("oeuvre", "")), {})


## Une toile, un tapis ou une plaque neuve sort de l'atelier (recette avec « art »).
func neuve(j: Dictionary, e: Dictionary, art: Dictionary) -> void:
	var id := str(prochaine)
	prochaine += 1
	oeuvres[id] = {"g": art.genre, "w": int(art.w), "h": int(art.h), "px": Oeuvres.ecrire(Oeuvres.vide(int(art.w), int(art.h))), "titre": "", "auteur": j.pseudo, "cle": j.cle, "fini": false}
	e.oeuvre = id
	_etiqueter(e)


## Ce qu'on lit dans le sac.
func _etiqueter(e: Dictionary) -> void:
	var o := de(e)
	e.titre = str(o.titre)
	e.auteur = str(o.auteur)
	e.format = [int(o.w), int(o.h)]
	e.fini = bool(o.fini)


func _mienne(j: Dictionary, uid: int) -> Dictionary:
	var e := Inventaire.trouver(j.inventaire, uid)
	return e if not e.is_empty() and e.has("oeuvre") else {}


# ================================================================ actions
func action(j: Dictionary, type: String, a: Array) -> String:
	match type:
		"art_voir":
			if a.size() != 1:
				return ""
			var o: Dictionary = oeuvres.get(str(a[0]), {})
			if not o.is_empty():
				sim.reseau.vers(j.id, "s_evenement", [{"t": "oeuvre", "id": str(a[0]), "o": _publique(o)}])
			return ""
		"art_ouvrir":
			return ouvrir(j, int(a[0])) if a.size() == 1 and typeof(a[0]) == TYPE_INT else ""
		"art_enregistrer":
			return enregistrer(j, int(a[0]), str(a[1])) if a.size() == 2 and typeof(a[0]) == TYPE_INT and typeof(a[1]) == TYPE_STRING else ""
		"art_tourner":
			return tourner(j, int(a[0])) if a.size() == 1 and typeof(a[0]) == TYPE_INT else ""
		"art_finir":
			return finir(j, int(a[0]), str(a[1])) if a.size() == 2 and typeof(a[0]) == TYPE_INT and typeof(a[1]) == TYPE_STRING else ""
		"art_accrocher":
			for k in range(1, 4):
				if a.size() != 4 or typeof(a[k]) != TYPE_FLOAT or not is_finite(a[k]):
					return ""
			return accrocher(j, int(a[0]), Vector2(a[1], a[2]), float(a[3])) if typeof(a[0]) == TYPE_INT else ""
		"art_exposer", "art_retirer":
			if a.is_empty() or typeof(a[0]) != TYPE_INT:
				return ""
			var s: Dictionary = sim.structures.get(a[0], {})
			if s.get("type", "") != "chevalet" or Vector2(j.pos.x - float(s.x), j.pos.z - float(s.z)).length() > 3.0:
				return "Approche-toi du chevalet."
			if type == "art_exposer":
				return exposer(j, s, int(a[1])) if a.size() == 2 and typeof(a[1]) == TYPE_INT else ""
			return retirer(j, s)
	return "Action inconnue."


static func _publique(o: Dictionary) -> Dictionary:
	return {"g": o.g, "w": o.w, "h": o.h, "px": o.px, "titre": o.titre, "auteur": o.auteur, "fini": o.fini}


func _au_poste(j: Dictionary, g: String) -> String:
	var G: Dictionary = Donnees.art.genres[g]
	if sim.artisanat.poste_proche(j.pos, G.poste):
		return ""
	return "%s : il te faut %s à portée." % [G.verbe, {"chevalet": "un chevalet", "metier_tisser": "un métier à tisser", "billot": "un billot de taille"}[G.poste]]


func ouvrir(j: Dictionary, uid: int) -> String:
	var e := _mienne(j, uid)
	if e.is_empty():
		return "Tu n'as pas cette œuvre sur toi."
	var o := de(e)
	if o.fini:
		return "Elle est signée : on n'y touche plus."
	if o.cle != j.cle:
		return "C'est l'ouvrage de %s." % o.auteur
	var r := _au_poste(j, o.g)
	if r != "":
		return r
	sim.reseau.vers(j.id, "s_evenement", [{"t": "art_editer", "uid": uid, "id": str(e.oeuvre), "o": _publique(o), "niveau": niveau(j, o.g)}])
	return ""


func enregistrer(j: Dictionary, uid: int, texte: String) -> String:
	var e := _mienne(j, uid)
	if e.is_empty():
		return "Tu n'as pas cette œuvre sur toi."
	var o := de(e)
	if o.fini or o.cle != j.cle:
		return "On n'y touche plus."
	var r := _au_poste(j, o.g)
	if r != "":
		return r
	var px := Oeuvres.lire(texte, int(o.w), int(o.h))
	if px.is_empty():
		return "Ce dessin n'est pas lisible."
	var avant := Oeuvres.lire(o.px, int(o.w), int(o.h))
	r = Oeuvres.refus(o.g, px, niveau(j, o.g), avant)
	if r != "":
		return r
	var n := Oeuvres.changes(px, avant)
	if n == 0:
		return ""
	if o.g != "relief":
		# les pots entamés se finissent : on compte au point près, sur l'ouvrage
		var total := int(o.get("points", 0)) + n
		var pots := ceili(total / float(R().points_par_pot)) - ceili(int(o.get("points", 0)) / float(R().points_par_pot))
		if int(j.inventaire.get("Item_Art_Pigments", 0)) < pots:
			return "Il te faut %d pot(s) de couleurs de plus pour ces %d points. Ton dessin reste ouvert." % [pots - int(j.inventaire.get("Item_Art_Pigments", 0)), n]
		if pots > 0:
			sim.retirer_de(j.inventaire, "Item_Art_Pigments", pots)
		o.points = total
	o.px = Oeuvres.ecrire(px)
	for k in clampi(ceili(n / float(R().points_par_progres)), 1, int(R().progres_max)):
		sim._gagner(j, Donnees.art.genres[o.g].talent)
	sim.pratiquer(j, "fabriquer")
	_changee(str(e.oeuvre))
	sim.reseau.vers(j.id, "s_evenement", [{"t": "art_garde", "id": str(e.oeuvre), "niveau": niveau(j, o.g)}])
	return ""


## Portrait ou paysage : tant que rien n'est dessiné.
func tourner(j: Dictionary, uid: int) -> String:
	var e := _mienne(j, uid)
	var o := de(e) if not e.is_empty() else {}
	if o.is_empty() or o.fini or o.cle != j.cle:
		return "On n'y touche plus."
	if Oeuvres.lire(o.px, int(o.w), int(o.h)).count(Oeuvres.NU) != int(o.w) * int(o.h):
		return "On tourne une toile vierge, pas un dessin commencé."
	var w := int(o.w)
	o.w = int(o.h)
	o.h = w
	o.px = Oeuvres.ecrire(Oeuvres.vide(int(o.w), int(o.h)))
	_etiqueter(e)
	return ouvrir(j, uid)


func finir(j: Dictionary, uid: int, titre: String) -> String:
	var e := _mienne(j, uid)
	var o := de(e) if not e.is_empty() else {}
	if o.is_empty() or o.fini or o.cle != j.cle:
		return "On n'y touche plus."
	titre = titre.strip_edges().left(int(R().titre_max))
	if titre == "":
		return "Donne-lui un titre."
	if Oeuvres.lire(o.px, int(o.w), int(o.h)).count(Oeuvres.NU) == int(o.w) * int(o.h):
		return "Rien n'est encore dessiné."
	o.titre = titre
	o.auteur = j.pseudo
	o.fini = true
	_etiqueter(e)
	_changee(str(e.oeuvre))
	sim._message(j, "Tu signes « %s ». %s" % [titre, {"tableau": "Accroche-le chez toi, donne-le ou vends-le.", "tapis": "Pose-le chez toi, ou accroche-le au mur.", "relief": "Accroche-le chez toi, donne-le ou vends-le."}[o.g]], "info")
	sim.journal.emit("%s signe une œuvre : %s (%s, %d x %d)" % [j.pseudo, titre, o.g, int(o.w), int(o.h)])
	return ""


func _changee(id: String) -> void:
	if sim.structures.values().any(func(s): return s.get("ex", {}).get("oeuvre", "") == id or s.get("expose", {}).get("oeuvre", "") == id):
		sim._diffuser_tous({"t": "oeuvre_changee", "id": id})


# ================================================================ accrocher, exposer
## Accroche un tableau, une tapisserie, un bas-relief… ou un meuble qui se fixe au mur (étagère, lanterne murale).
func accrocher(j: Dictionary, uid: int, vise: Vector2, hauteur: float) -> String:
	var e := Inventaire.trouver(j.inventaire, uid)
	var def: Dictionary = Donnees.objets.get(e.get("o", ""), {})
	if e.is_empty() or not def.get("mur", false):
		return "Cela ne s'accroche pas."
	if e.get("abime", false):
		return "C'est abîmé : répare-le d'abord."
	if Vector2(j.pos.x, j.pos.z).distance_to(vise) > float(Donnees.regles.village.distance_pose_max):
		return "Trop loin de toi."
	var t := dimensions(e)
	var r := Accroche.pour(sim.batiments, sim.structures.values(), vise, j.pos, int(j.get("etage", 0)), t.x, t.y, hauteur)
	if r.refus != "":
		return r.refus
	var b: Dictionary = sim.structures[int(r.bat)]
	var droit := Accroche.refus_droit(b, int(r.etage), j.cle, sim.prevot.cad)
	if droit != "":
		return droit
	sim.retirer_exemplaire(j.inventaire, uid)
	var s := {"id": sim.prochaine_structure, "type": def.meuble, "x": r.x, "y": r.y, "z": r.z, "angle": r.angle, "par": j.pseudo, "proprio": j.cle, "ex": e,
		"etage": r.etage, "bat": r.bat, "mur": true, "l": t.x, "h": t.y, "pose_t": sim.temps}
	sim.lumieres.poser(s)
	if def.get("rangement", false):
		s.contenu = {}
	sim.structures[s.id] = s
	sim.prochaine_structure += 1
	sim._diffuser_tous({"t": "structure", "s": sim._structure_publique(s)})
	sim._debut_action(j, r.x, r.z)
	sim._message(j, "Tu accroches %s." % (Oeuvres.nom(de(e)) if e.has("oeuvre") else Donnees.nom_objet(e.o).to_lower()), "info")
	return ""


func dimensions(e: Dictionary) -> Vector2:
	if e.has("oeuvre"):
		return Oeuvres.taille(de(e))
	var d: Array = Donnees.objets[e.o].get("taille_mur", [0.6, 0.5])
	return Vector2(float(d[0]), float(d[1]))


func exposer(j: Dictionary, s: Dictionary, uid: int) -> String:
	if s.has("expose"):
		return "Il y a déjà une toile sur ce chevalet."
	var e := _mienne(j, uid)
	if e.is_empty() or de(e).g != "tableau":
		return "Seul un tableau tient sur un chevalet."
	if s.get("proprio", "") != j.cle:
		return "Ce chevalet n'est pas à toi."
	sim.retirer_exemplaire(j.inventaire, uid)
	s.expose = e
	sim.maj_structure(s)
	return ""


func retirer(j: Dictionary, s: Dictionary) -> String:
	if s.get("proprio", "") != j.cle:
		return "Ce n'est pas à toi."
	if not s.has("expose"):
		return "Le chevalet est vide."
	sim.ajouter_exemplaire(j.inventaire, s.expose)
	s.erase("expose")
	sim.maj_structure(s)
	return ""


# ================================================================ dialogues
func dialogue(j: Dictionary, s: Dictionary) -> void:
	var a_moi: bool = s.get("proprio", "") == j.cle
	if s.type == "chevalet":
		var lignes := ["Un chevalet%s." % ("" if a_moi or s.get("par", "") == "" else " de %s" % s.par)]
		var choix := []
		var formats: Array = Donnees.art.genres.tableau.formats.filter(func(f): return niveau(j, "tableau") >= float(f.niveau))
		var f_max: Dictionary = formats.back()
		var suivant: Array = Donnees.art.genres.tableau.formats.filter(func(f): return niveau(j, "tableau") < float(f.niveau))
		lignes.append("Le plus grand format que tu maîtrises : %d × %d.%s" % [int(f_max.w), int(f_max.h),
			"" if suivant.is_empty() else " Le suivant, %d × %d, au niveau %d en illustration." % [int(suivant[0].w), int(suivant[0].h), int(suivant[0].niveau)]])
		if s.has("expose"):
			lignes.append("On y voit %s, de %s." % [Oeuvres.nom(de(s.expose)), de(s.expose).auteur])
			choix.append({"texte": "Regarder de près", "type": "art_regarder", "args": [str(s.expose.oeuvre)]})
			if a_moi:
				choix.append({"texte": "Reprendre la toile", "type": "art_retirer", "args": [int(s.id)]})
		for e in Inventaire.exemplaires(j.inventaire, "Item_Art_Tableau"):
			if not e.get("fini", false) and de(e).get("cle", "") == j.cle:
				choix.append({"texte": "Peindre : toile %d × %d" % [int(e.format[0]), int(e.format[1])], "type": "art_ouvrir", "args": [int(e.u)]})
			if a_moi and not s.has("expose"):
				choix.append({"texte": "Exposer : %s" % Oeuvres.nom(de(e)), "type": "art_exposer", "args": [int(s.id), int(e.u)]})
		choix.append({"texte": "Préparer une toile neuve…", "type": "ouvrir_poste", "args": ["chevalet"]})
		if a_moi and s.has("ex") and not s.has("expose"):
			choix.append({"texte": "Reprendre le chevalet (dans le sac)", "type": "ramasser", "args": [int(s.id)]})
		sim._dialogue(j, "Chevalet", lignes, choix)
		return
	var o := de(s.get("ex", {}))
	if o.is_empty():
		var c := []
		if a_moi:
			c.append({"texte": "Décrocher (dans le sac)", "type": "ramasser", "args": [int(s.id)]})
		sim._dialogue(j, Donnees.nom_objet(s.ex.o), ["%s, posé par %s." % [Inventaire.decrire(s.ex), s.par]], c)
		return
	var choix2 := [{"texte": "Regarder de près", "type": "art_regarder", "args": [str(s.ex.oeuvre)]}]
	if a_moi:
		choix2.append({"texte": "Reprendre (dans le sac)" if not s.get("mur", false) else "Décrocher (dans le sac)", "type": "ramasser", "args": [int(s.id)]})
	sim._dialogue(j, Oeuvres.nom(o), ["%s de %s, %d × %d%s." % [Donnees.art.genres[o.g].nom, o.auteur, int(o.w), int(o.h), "" if o.fini else ", inachevé"]], choix2)


# ================================================================ sauvegarde
func exporter() -> Dictionary:
	# les œuvres dont plus personne n'a l'exemplaire (détruites) ne se gardent pas : on ne sait le dire qu'en cherchant partout,
	# donc on les garde toutes tant que le monde est petit
	return {"oeuvres": oeuvres, "prochaine": prochaine}


func importer(d: Dictionary) -> void:
	oeuvres = d.get("oeuvres", {})
	prochaine = int(d.get("prochaine", 1))
	for id in oeuvres:
		oeuvres[id].w = int(oeuvres[id].w)
		oeuvres[id].h = int(oeuvres[id].h)
