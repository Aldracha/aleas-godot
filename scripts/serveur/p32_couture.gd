class_name Couture
extends RefCounted
## Atelier de couture (1er janvier) : au métier à tisser, on compose un vêtement (client/couture/atelier_couture.gd) ; le serveur
## vérifie le patron, le métier du couturier et les fournitures, tire la qualité, et garde le patron. L'objet cousu ne porte que le
## numéro du patron : la coupe ne voyage que vers ceux qui voient le vêtement. Les motifs ajoutés par les joueurs voyagent de même.
## Données : donnees/p32_couture.json · Calculs communs : scripts/commun/patrons.gd · Doc : docs/couture.md

const PATRON_MAX := 14000
var sim: Simulation
var patrons := {}                  # "12" -> patron
var motifs := {}                   # "p:…" -> {nom, n (couleurs), d (image), de}
var prochain := 1
var _libre := {}                   # joueurs en essai (/mj couture) : tout est permis, rien ne se dépense
var _empreintes := {}


func _init(p_sim: Simulation) -> void:
	sim = p_sim


## Un vêtement voyage d'une carte à l'autre : il n'y a qu'un registre, celui de la carte principale.
func registre() -> Couture:
	return sim.maitre.couture if sim.maitre else self


static func niveau(j: Dictionary) -> float:
	return float(j.niveaux.get(str(Donnees.couture.reglages.talent), 0.0))


func patron(id: String) -> Dictionary:
	return registre().patrons.get(id, {})


# ================================================================ actions
func action(j: Dictionary, type: String, a: Array) -> String:
	match type:
		"cou_ouvrir":
			return ouvrir(j, int(a[0])) if a.size() == 1 and typeof(a[0]) == TYPE_INT else ""
		"cou_coudre":
			return coudre(j, str(a[0])) if a.size() == 1 and typeof(a[0]) == TYPE_STRING else ""
		"cou_voir":
			if a.size() == 1:
				var p := patron(str(a[0]))
				if not p.is_empty():
					sim.reseau.vers(j.id, "s_evenement", [{"t": "patron", "id": str(a[0]), "p": p}])
			return ""
		"cou_motif":
			if a.size() == 1 and registre().motifs.has(str(a[0])):
				sim.reseau.vers(j.id, "s_evenement", [{"t": "motif", "id": str(a[0]), "m": registre().motifs[str(a[0])]}])
			return ""
		"cou_motif_mettre":
			return ajouter_motif(j, a[0]) if a.size() == 1 and typeof(a[0]) == TYPE_DICTIONARY else ""
	return "Action inconnue."


## uid : un vêtement sur mesure qu'on a sur soi, pour repartir de son patron ; -1 : rien.
func ouvrir(j: Dictionary, uid := -1, libre := false) -> String:
	if libre:
		_libre[int(j.id)] = true
	else:
		_libre.erase(int(j.id))
		if not sim.artisanat.poste_proche(j.pos, str(Donnees.couture.reglages.poste)):
			return "Il te faut un métier à tisser à portée."
	var ev := {"t": "couture", "niveau": 100.0 if libre else niveau(j), "libre": libre}
	if uid >= 0:
		var e := Inventaire.trouver(j.inventaire, uid)
		for p in j.equipement:
			if int(j.equipement[p].u) == uid:
				e = j.equipement[p]
		if e.has("patron"):
			ev.p = patron(str(e.patron))
	sim.reseau.vers(j.id, "s_evenement", [ev])
	return ""


func coudre(j: Dictionary, texte: String) -> String:
	if texte.length() > PATRON_MAX:
		return "Ce patron est trop chargé."
	var p := Patrons.lire(texte)
	if p.is_empty():
		return "Ce patron n'est pas lisible."
	for t in p.tissus:
		if t.has("motif") and str(t.motif.id).begins_with("p:") and not registre().motifs.has(str(t.motif.id)):
			return "Ce motif n'est pas encore arrivé jusqu'ici : réessaie dans un instant."
	var libre: bool = _libre.has(int(j.id))
	var niv := 100.0 if libre else niveau(j)
	var q := "exceptionnelle"
	if not libre:
		if not sim.artisanat.poste_proche(j.pos, str(Donnees.couture.reglages.poste)):
			return "Il te faut un métier à tisser à portée."
		var r := Patrons.refus(p, niv)
		if r != "":
			return r
		var cout := Patrons.cout(p)
		var manque := {}
		for o in cout:
			var m := int(cout[o]) - int(j.inventaire.get(o, 0))
			if m > 0:
				manque[o] = m
		if not manque.is_empty():
			return "Il te manque : %s." % sim._liste_objets(manque)
		for o in cout:
			sim.retirer_de(j.inventaire, o, int(cout[o]))
		q = sim.artisanat.tirer_qualite(niv + float(Donnees.attributs.effets.dexterite_qualite_niveaux) * Attributs.ecart(j, "dexterite") + sim.prevot.logis.bonus_qualite(j))
	p.nom = Patrons.nom(p)
	p.auteur = str(j.pseudo)
	var id := garder(p)
	var objet := "Item_Vet_MesureHaut" if p.genre == "haut" else "Item_Vet_MesureBas"
	sim.donner_a(j.inventaire, objet, 1, q, j.cle)
	var e: Dictionary = Inventaire.exemplaires(j.inventaire, objet).back()
	var N := Patrons.notes(p, q)
	e.patron = id
	e.titre = p.nom
	e.auteur = p.auteur
	e.ch = float(N.chaleur)
	e.kg = float(N.poids)
	e.pr = int(N.prestance)
	e.val = valeur(p, N)
	e.m = roundf(float(N.durabilite) * Inventaire.effet(q, "durabilite"))
	e.d = e.m
	if not libre:
		var ex := Patrons.exigences(p)
		for k in 1 + (int(ex[0][0]) / 20 if not ex.is_empty() else 0):
			sim._gagner(j, str(Donnees.couture.reglages.talent))
		sim.pratiquer(j, "fabriquer_qualite")
	sim._message(j, "Tu as cousu : %s (%s). %s, prestance %d." % [p.nom, Donnees.nom_qualite(q).to_lower(), N.titre, int(N.prestance)], "info")
	sim._debut_action(j, j.pos.x, j.pos.z, "coud")
	sim.reseau.vers(j.id, "s_evenement", [{"t": "couture_faite", "nom": p.nom, "q": q, "uid": int(e.u), "niveau": niveau(j) if not libre else 100.0}])
	sim.journal.emit("%s coud %s (%s, prestance %d)" % [j.pseudo, p.nom, q, int(N.prestance)])
	return ""


## Ce qu'en donnerait un marchand, neuf et de qualité correcte : les fournitures, et le travail bien fait.
static func valeur(p: Dictionary, N: Dictionary) -> int:
	var t := 0.0
	var c := Patrons.cout(p)
	for o in c:
		t += float(Donnees.commerce.articles.get(o, {}).get("prix", 1)) * int(c[o])
	return maxi(3, roundi(t * 0.7 + float(N.prestance) * 0.9))


## Range un patron ; le même patron (mêmes coupe, étoffes, nom et auteur) garde le même numéro.
func garder(p: Dictionary) -> String:
	var R := registre()
	var em := Patrons.empreinte(p)
	if R._empreintes.has(em):
		return R._empreintes[em]
	var id := str(R.prochain)
	R.prochain += 1
	R.patrons[id] = p
	R._empreintes[em] = id
	return id


## Recoudre un accroc : un peu de la même étoffe, et du fil.
func repriser(j: Dictionary, e: Dictionary) -> String:
	if not sim.artisanat.poste_proche(j.pos, str(Donnees.couture.reglages.poste)):
		return "Cela se répare à un métier à tisser (ou dans un atelier)."
	var p := patron(str(e.patron))
	if p.is_empty():
		return "On ne sait plus comment il était coupé."
	var cout := {"Item_Res_Corde": 1}
	cout[str(Donnees.couture.matieres[p.tissus[0].m].objet)] = 1
	var m := roundf(float(e.m) * (1.0 - float(Donnees.qualite.reparation.durabilite_max_perdue)))
	if m < 1.0:
		return "Il est trop usé pour être réparé."
	for o in cout:
		if int(j.inventaire.get(o, 0)) < int(cout[o]):
			return "Pour réparer, il te faut : %s." % sim._liste_objets(cout)
	for o in cout:
		sim.retirer_de(j.inventaire, o, int(cout[o]))
	e.m = m
	e.d = m
	sim._gagner(j, str(Donnees.couture.reglages.talent))
	sim._message(j, "Tu reprises %s (%d/%d)." % [str(e.titre), int(e.d), int(e.m)], "info")
	return ""


# ================================================================ motifs des joueurs
## Une image de motif : {nom, n (1 à 3 couleurs), s (côté), d (base64 d'un octet par point : 2 bits de chaque couleur, compressé)}
static func lire_motif(m: Dictionary) -> PackedByteArray:
	var s := int(m.get("s", 0)) if typeof(m.get("s")) in [TYPE_INT, TYPE_FLOAT] else 0
	var d: Variant = m.get("d")
	if not s in [64, 128] or typeof(d) != TYPE_STRING or (d as String).length() > int(Donnees.couture.reglages.motif_perso_octets) * 4 / 3 + 4:
		return PackedByteArray()
	var z := Marshalls.base64_to_raw(d)
	if z.is_empty():
		return PackedByteArray()
	var b := z.decompress(s * s, FileAccess.COMPRESSION_DEFLATE)
	if b.size() != s * s:
		return PackedByteArray()
	for o in b:
		if o > 63:
			return PackedByteArray()
	return b


static func numero_motif(b: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	h.update(b)
	return "p:" + h.finish().hex_encode().left(16)


func ajouter_motif(j: Dictionary, m: Dictionary) -> String:
	var b := lire_motif(m)
	if b.is_empty():
		return "Ce motif n'est pas lisible."
	var R := registre()
	var id := numero_motif(b)
	if not R.motifs.has(id):
		if R.motifs.size() >= int(Donnees.couture.reglages.motifs_perso_max):
			return "Il y a déjà trop de motifs différents dans ce monde."
		R.motifs[id] = {"nom": str(m.get("nom", "Motif")).strip_edges().left(24), "n": clampi(int(m.get("n", 3)) if typeof(m.get("n")) in [TYPE_INT, TYPE_FLOAT] else 3, 1, 3), "s": int(m.s), "d": str(m.d), "de": str(j.pseudo)}
		sim.journal.emit("%s ajoute un motif : %s" % [j.pseudo, R.motifs[id].nom])
	Patrons.motifs_perso[id] = Patrons.motifs_perso.get(id, {}).merged({"nom": R.motifs[id].nom, "couleurs": int(R.motifs[id].n)}, true)
	sim.reseau.vers(j.id, "s_evenement", [{"t": "motif_range", "id": id}])
	return ""


# ================================================================ sauvegarde
func exporter() -> Dictionary:
	return {} if sim.maitre else {"patrons": patrons, "motifs": motifs, "prochain": prochain}


func importer(d: Dictionary) -> void:
	if sim.maitre:
		return
	patrons = {}
	motifs = d.get("motifs", {})
	for id in motifs:
		Patrons.motifs_perso[id] = Patrons.motifs_perso.get(id, {}).merged({"nom": str(motifs[id].nom), "couleurs": int(motifs[id].n)}, true)
	prochain = int(d.get("prochain", 1))
	_empreintes = {}
	for id in d.get("patrons", {}):
		var p := Patrons.valider(d.patrons[id])                # remis au propre : les données ont pu changer depuis
		if not p.is_empty():
			patrons[id] = p
			_empreintes[Patrons.empreinte(p)] = id
