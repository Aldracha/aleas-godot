class_name Bornage
extends RefCounted
## Bornage des terrains (lot 3 du 29/12, décision 5) : on marche et on plante des bornes, de 3 à 12 ; le terrain se
## ferme en revenant à la première. Règles communes : Cadastre.refus_trace. Données : donnees/p19_bornage.json.
## Doc : docs/parcelles.md
##
## Qui borne :
## - le prévôt et les MJ : le terrain est aussitôt au registre (à vendre) ;
## - un architecte (talent Architecture, chaîne d'arpenteur), pour lui ou pour quelqu'un d'autre : une demande part au
##   prévôt ;
## - n'importe qui avec un permis de bornage : le greffier en vend quand le prévôt n'est pas venu depuis « absence_jours ».
## Une demande donne un terrain provisoire : on s'y installe, sans ouvrir de chantier. Le prévôt reçoit une lettre ; lui
## ou un MJ accepte (le demandeur a la priorité pour acheter ou louer) ou refuse (le permis est rendu).

const CHAINE := "Item_Out_Chaine"
const PERMIS := "Item_Permis_Bornage"

var sim: Simulation
var pv: Prevot
var demandes := {}               # n -> {n, cle, nom, id, quand (heure réelle), genre, par}
var prevot_vu := 0.0             # dernière présence du prévôt joueur (heure réelle)
var _n := 1
var _prieres := {}               # clé -> heure réelle de la dernière demande transmise au prévôt


func _init(p_sim: Simulation, p_pv: Prevot) -> void:
	sim = p_sim
	pv = p_pv


static func reg(cle: String) -> Variant:
	return Donnees.bornage.reglages[cle]


# ================================================================ qui peut borner
func _a(j: Dictionary, o: String) -> bool:
	return int(j.inventaire.get(o, 0)) > 0 or sim.objet_en_main(j) == o


## « prevot », « architecte », « permis », ou "" : pas le droit.
func titre(j: Dictionary) -> String:
	if pv.est_prevot(j) and (_a(j, CHAINE) or AdminMJ.autorise(sim.admin.role(j), "mj")):
		return "prevot"
	if _a(j, CHAINE) and str(Donnees.construction.architecte.talent) in j.talents:
		return "architecte"
	return "permis" if int(j.inventaire.get(PERMIS, 0)) > 0 else ""


## Le prévôt joueur n'est pas venu depuis longtemps, ou il n'y en a pas.
func prevot_absent() -> bool:
	return pv.prevot_cle == "" or sim.unix_now() - prevot_vu > float(reg("absence_jours")) * 86400.0


func demande_de(cle: String) -> Dictionary:
	for d in demandes.values():
		if d.cle == cle:
			return d
	return {}


# ================================================================ planter, ôter, fermer
func _dire(j: Dictionary) -> void:
	sim.reseau.vers(j.id, "s_evenement", [{"t": "bornage", "pts": j.bornage.pts if j.has("bornage") else [], "titre": j.bornage.titre if j.has("bornage") else ""}])


func commencer(j: Dictionary) -> String:
	var t := titre(j)
	if t == "":
		return "Pour borner un terrain, il faut être prévôt ou architecte (avec la chaîne d'arpenteur), ou avoir un permis de bornage."
	if t != "prevot" and not demande_de(j.cle).is_empty() and t == "permis":
		return "Tu as déjà une demande en attente chez le prévôt."
	j.bornage = {"pts": [], "titre": t}
	_dire(j)
	return ""


func planter(j: Dictionary) -> String:
	if not j.has("bornage"):
		return commencer(j)
	if int(j.get("etage", 0)) > 0:
		return "On plante les bornes au sol."
	var pts: Array = j.bornage.pts
	var ici := Vector2(j.pos.x, j.pos.z)
	if pts.size() >= 3 and ici.distance_to(Vector2(pts[0][0], pts[0][1])) < float(reg("fermer_a")):
		return fermer(j, "")
	var q := pv.cad.accrocher(ici)
	var refus := pv.cad.refus_trace(sim.monde, pts + [[q.x, q.y]], [], j.bornage.titre == "prevot", false)
	if refus != "" and refus != "Les côtés se croisent.":      # le dernier côté n'est pas encore tracé : il bougera
		return refus
	pts.append([snappedf(q.x, 0.1), snappedf(q.y, 0.1)])
	sim.montrer_geste(j, "marteau")
	_dire(j)
	return ""


func oter(j: Dictionary) -> String:
	if j.has("bornage"):
		j.bornage.pts.pop_back()
		_dire(j)
	return ""


func abandonner(j: Dictionary) -> String:
	j.erase("bornage")
	_dire(j)
	return ""


## Le terrain est fermé. `pour` : le nom de celui à qui l'architecte le destine ("" : on demande).
func fermer(j: Dictionary, pour: String) -> String:
	if not j.has("bornage"):
		return "Aucun bornage en cours."
	var t := titre(j)
	var pts: Array = j.bornage.pts
	var refus := pv.cad.refus_trace(sim.monde, pts, [], t == "prevot")
	if refus != "":
		return refus
	if t == "":
		return "Tu n'as plus de quoi borner un terrain."
	if t == "prevot":
		var e := _au_registre({"id": "", "bornes": pts}, j)
		if e == "":
			abandonner(j)
		return e
	var qui := j
	if t == "architecte":
		var voisins := sim.joueurs.values().filter(func(p): return p.id != j.id and not p.get("pnj", false) and not p.robot and p.pos.distance_to(j.pos) < float(reg("voisins_a")))
		if pour == "" and not voisins.is_empty():
			var choix := [{"texte": "Pour moi", "type": "bor_fermer", "args": [str(j.pseudo)]}]
			for p in voisins.slice(0, 4):
				choix.append({"texte": "Pour %s" % sim._nom_vu_par(j, p), "type": "bor_fermer", "args": [str(p.pseudo)]})
			sim._dialogue(j, "Bornage", ["Le terrain est tracé : %d m². Pour qui est-il ?" % int(Cadastre.surface({"bornes": pts}))], choix)
			return ""
		for p in voisins:
			if p.pseudo == pour:
				qui = p
	if not demande_de(qui.cle).is_empty():
		return "%s déjà une demande en attente." % ("Tu as" if qui == j else "Cette personne a")
	if t == "permis":
		sim.retirer_de(j.inventaire, PERMIS, 1)
	_deposer(qui, j, pts, t)
	abandonner(j)
	return ""


# ================================================================ demandes au prévôt
func _deposer(qui: Dictionary, par: Dictionary, pts: Array, genre: String) -> void:
	var p := {"id": pv._nouvel_id("P"), "bornes": pts.duplicate(true), "statut": "provisoire", "proprio": qui.cle, "nom": qui.pseudo, "droits": {}, "modifie": true}
	p.zone = Cadastre.zone_des_bornes(pts)
	p.prix = Cadastre.prix_terrain(p)
	var d := {"n": _n, "cle": qui.cle, "nom": qui.pseudo, "id": p.id, "quand": sim.unix_now(), "genre": genre, "par": par.pseudo}
	demandes[_n] = d
	_n += 1
	pv.cad.remplacer(p)
	pv.diffuser(p)
	pv.noter("terrain %s borné par %s%s (%d m²), en attente du prévôt." % [p.id, par.pseudo, "" if qui == par else " pour " + str(qui.pseudo), int(Cadastre.surface(p))])
	sim._message(qui, "Terrain provisoire %s : %d m². Installe-toi (feu, abri, coffre, champs) ; tu pourras y bâtir quand le prévôt aura dit oui." % [p.id, int(Cadastre.surface(p))], "voix")
	_alerter("%s demande un terrain : %d m² (%s), borné par %s. Réponds dans ton registre, onglet Demandes." % [qui.pseudo, int(Cadastre.surface(p)), p.zone, par.pseudo])


## Une lettre au prévôt, et un mot à ceux qui sont là pour répondre.
func _alerter(texte: String) -> void:
	if pv.prevot_cle != "":
		pv.prevenir(pv.prevot_cle, texte, true)
	for j in sim.joueurs.values():
		if not j.get("pnj", false) and j.cle != pv.prevot_cle and AdminMJ.autorise(sim.admin.role(j), "mj"):
			sim._message(j, texte, "voix")


## À l'arrivée d'un prévôt ou d'un MJ : ce qui attend sa réponse.
func accueillir(j: Dictionary) -> void:
	if not demandes.is_empty() and pv.est_prevot(j):
		sim._message(j, "%d demande%s de terrain attend%s ta réponse (registre du prévôt, onglet Demandes)." % [demandes.size(), "s" if demandes.size() > 1 else "", "ent" if demandes.size() > 1 else ""], "voix")


func repondre(j: Dictionary, n: int, oui: bool, mot: String) -> String:
	if not pv.est_prevot(j):
		return "Seuls le prévôt et les maîtres du jeu répondent aux demandes."
	var d: Dictionary = demandes.get(n, {})
	if d.is_empty():
		return "Cette demande a déjà sa réponse."
	_trancher(d, oui, str(j.pseudo), mot.strip_edges().left(200))
	return ""


func _trancher(d: Dictionary, oui: bool, qui: String, mot: String) -> void:
	demandes.erase(int(d.n))
	var p: Dictionary = pv.cad.parcelles.get(d.id, {})
	if p.is_empty():
		return
	mot = "" if mot == "" else " « %s »" % mot
	if oui:
		p.statut = "a_vendre"
		p.proprio = ""
		p.nom = ""
		p.promis = {"cle": d.cle, "nom": d.nom, "fin": sim.unix_now() + float(reg("promesse_jours")) * 86400.0}
		pv.cad.remplacer(p)
		pv.diffuser(p)
		pv.noter("terrain %s accepté par %s, promis à %s." % [p.id, qui, d.nom])
		pv.prevenir(d.cle, "Ton terrain %s est accepté.%s Il est à toi pour %s, ou %s par saison en location : va voir son panneau ou le greffier. Il t'est réservé %d jours." % [p.id, mot,
			Donnees.monnaie(int(p.prix)), Donnees.monnaie(Cadastre.loyer(p)), int(reg("promesse_jours"))], true)
	else:
		pv.noter("terrain %s refusé par %s." % [p.id, qui])
		_retirer(p)
		if d.genre == "permis":
			_rendre_permis(d.cle)
		pv.prevenir(d.cle, "Ton terrain %s est refusé.%s%s Tes affaires restent où elles sont, mais ce sol n'est plus à toi." % [d.id, mot, " Le greffier te rend ton permis : tu peux borner ailleurs." if d.genre == "permis" else ""], true)


func _retirer(p: Dictionary) -> void:
	for s in pv.structures_sur(p):
		if s.type == "abri":
			s.fin_reelle = sim.unix_now() + float(Prevot.reg("abri_jours_reels")) * 86400.0
	pv._effacer(p.id)
	sim._diffuser_tous({"t": "parcelle_retiree", "id": p.id})


func _rendre_permis(cle: String) -> void:
	var j := sim.joueur_par_cle(cle)
	if not j.is_empty():
		sim.donner_a(j.inventaire, PERMIS, 1)
		return
	if not pv.consignes.has(cle):
		pv.consignes[cle] = {}
	sim.donner_a(pv.consignes[cle], PERMIS, 1)


## Le demandeur change d'avis.
func renoncer(j: Dictionary) -> String:
	var d := demande_de(j.cle)
	if d.is_empty():
		return "Tu n'as pas de demande en attente."
	demandes.erase(int(d.n))
	if pv.cad.parcelles.has(d.id):
		_retirer(pv.cad.parcelles[d.id])
	if d.genre == "permis":
		_rendre_permis(j.cle)
	pv.noter("%s renonce au terrain %s." % [j.pseudo, d.id])
	sim._message(j, "Ta demande est retirée%s." % (" et ton permis t'est rendu" if d.genre == "permis" else ""), "info")
	return ""


# ================================================================ le greffier
## Ce que le greffier propose dans son dialogue : [lignes, choix].
func au_guichet(j: Dictionary) -> Array:
	var d := demande_de(j.cle)
	if not d.is_empty():
		return [["Ta demande pour le terrain %s attend la réponse du prévôt." % d.id], [{"texte": "Retirer ma demande de terrain", "type": "bor_renoncer", "args": []}]]
	if int(j.inventaire.get(PERMIS, 0)) > 0:
		return [["Tu as ton permis : ouvre ton sac, choisis-le, et va planter tes bornes."], []]
	if prevot_absent():
		return [["Aucun terrain ne te convient ? Je peux te vendre un permis de bornage : tu choisis l'endroit, tu plantes tes bornes, et le prévôt tranchera."] if pv.prevot_cle == ""
			else ["Le prévôt n'est pas passé depuis un moment. Je peux te vendre un permis de bornage : tu plantes tes bornes, et il tranchera à son retour."],
			[{"texte": "Acheter un permis de bornage (%s)" % Donnees.monnaie(int(reg("prix_permis"))), "type": "bor_permis", "args": []}]]
	return [[], [{"texte": "Demander au prévôt de borner un terrain", "type": "bor_demander", "args": []}]]


func acheter_permis(j: Dictionary) -> String:
	if not pv.au_comptoir(j):
		return "Le permis se prend chez le greffier."
	if not prevot_absent():
		return "Le prévôt est passé il y a peu : c'est à lui de borner. Demande-lui un terrain."
	if int(j.inventaire.get(PERMIS, 0)) > 0 or not demande_de(j.cle).is_empty():
		return "Un seul permis à la fois."
	var prix := int(reg("prix_permis"))
	if int(j.bourse) < prix:
		return "Il te faut %s (tu as %s)." % [Donnees.monnaie(prix), Donnees.monnaie(int(j.bourse))]
	j.bourse -= prix
	pv.caisse += prix
	sim.donner_a(j.inventaire, PERMIS, 1)
	pv.noter("permis de bornage vendu à %s." % j.pseudo)
	sim._message(j, "Voici ton permis. Ouvre ton sac, choisis-le, puis marche et plante de 3 à 12 bornes : le terrain se ferme quand tu reviens à la première.", "info")
	return ""


func demander(j: Dictionary) -> String:
	if not pv.au_comptoir(j):
		return "Cela se demande chez le greffier."
	if sim.unix_now() - float(_prieres.get(j.cle, 0.0)) < 43200.0:
		return "Ta demande est déjà partie : laisse au prévôt le temps de répondre."
	_prieres[j.cle] = sim.unix_now()
	_alerter("%s cherche un terrain et te demande de venir le borner." % j.pseudo)
	sim._message(j, "Le greffier écrit au prévôt : il viendra borner un terrain avec toi. Un architecte peut aussi le faire.", "info")
	return ""


func chaque_seconde() -> void:
	if pv.prevot_cle != "" and not sim.joueur_par_cle(pv.prevot_cle).is_empty():
		prevot_vu = sim.unix_now()
	if sim._tick % 1200 != 0:
		return
	var delai := float(reg("sans_reponse_jours")) * 86400.0
	for d in demandes.values():
		if delai > 0.0 and sim.unix_now() - float(d.quand) > delai:
			_trancher(d, true, "le greffier", "")
	for p in pv.cad.parcelles.values():
		if p.has("promis") and sim.unix_now() > float(p.promis.fin):
			p.erase("promis")
			pv.diffuser(p)


# ================================================================ sur le plan (prévôt et MJ)
static func _propres(brut: Array) -> Array:
	var res := []
	for b in brut.slice(0, 13):
		if typeof(b) != TYPE_ARRAY or b.size() != 2:
			return []
		for v in b:
			if not typeof(v) in [TYPE_INT, TYPE_FLOAT] or is_nan(float(v)) or absf(float(v)) > 100000.0:
				return []
		res.append([snappedf(float(b[0]), 0.1), snappedf(float(b[1]), 0.1)])
	return res


func _peut_arpenter(j: Dictionary) -> String:
	if not pv.est_prevot(j):
		return "Seul le prévôt trace les parcelles."
	return "" if titre(j) == "prevot" else "Il te faut la chaîne d'arpenteur."


## Créer (id vide) ou redessiner une parcelle.
func tracer(j: Dictionary, id: String, brut: Array) -> String:
	var e := _peut_arpenter(j)
	if e != "":
		return e
	var bornes := _propres(brut)
	var p: Dictionary = pv.cad.parcelles.get(id, {})
	if id != "" and (p.is_empty() or p.has("bat")):
		return "Cette parcelle ne se redessine pas."
	e = pv.cad.refus_trace(sim.monde, bornes, [id], true)
	if e != "":
		return e
	var d := {"type": "trace", "id": id, "bornes": bornes}
	if id != "" and p.proprio != "" and p.proprio != j.cle and p.statut != "provisoire" and not AdminMJ.autorise(sim.admin.role(j), "mj"):
		var pr := sim.joueur_par_cle(p.proprio)
		if pr.is_empty():
			return "%s doit être là pour donner son accord." % p.nom
		d.de = j.cle
		pv._demander(pr, d, "Le prévôt veut redessiner ta parcelle %s (%d m² au lieu de %d)." % [id, int(Cadastre.surface({"bornes": bornes})), int(Cadastre.surface(p))])
		sim._message(j, "On attend l'accord de %s." % p.nom, "info")
		return ""
	return _au_registre(d, j)


func _au_registre(d: Dictionary, j: Dictionary) -> String:
	var e := pv.cad.refus_trace(sim.monde, d.bornes, [d.id], true)
	if e != "":
		return e
	var neuf: bool = d.id == ""
	var p: Dictionary = pv.cad.parcelles.get(d.id, {"id": pv._nouvel_id("P"), "statut": "a_vendre", "proprio": "", "nom": "", "droits": {}})
	p.bornes = d.bornes.duplicate(true)
	p.zone = Cadastre.zone_des_bornes(d.bornes)
	p.prix = Cadastre.prix_terrain(p)
	p.modifie = true
	pv.cad.remplacer(p)
	pv.diffuser(p)
	pv.noter("parcelle %s %s (%d m²)." % [p.id, "bornée" if neuf else "redessinée", int(Cadastre.surface(p))])
	sim._message(j, "Parcelle %s enregistrée : %d m², %s." % [p.id, int(Cadastre.surface(p)), Donnees.monnaie(int(p.prix))], "info")
	return ""


func _libre_ou_mj(j: Dictionary, p: Dictionary) -> bool:
	return p.proprio == "" or p.proprio == j.cle or AdminMJ.autorise(sim.admin.role(j), "mj")


## Couper une parcelle en deux, par la droite qui passe par deux points.
func diviser(j: Dictionary, id: String, a: Vector2, b: Vector2) -> String:
	var e := _peut_arpenter(j)
	if e != "":
		return e
	var p: Dictionary = pv.cad.parcelles.get(id, {})
	if p.is_empty() or p.has("bat") or p.statut == "provisoire":
		return "Cette parcelle ne se divise pas."
	if not _libre_ou_mj(j, p):
		return "Cette parcelle est vendue."
	var deux := Cadastre.couper(Cadastre.contour(p), a, b)
	if deux.is_empty():
		return "Cette ligne ne coupe pas la parcelle en deux."
	for c in deux:
		e = pv.cad.refus_trace(sim.monde, Cadastre.en_bornes(c), [id], true)
		if e != "":
			return e
	for s in pv.structures_sur(p):
		var em := Cadastre.emprise(s)
		var r := Batiments.contour(s) if Batiments.est_batiment(s) else Cadastre.poly(Cadastre.rect(em[0], em[1], em[2], em[3]))
		if Cadastre.empietement(r, deux[0]) > 0.3 and Cadastre.empietement(r, deux[1]) > 0.3:
			return "La limite couperait %s." % str(s.get("nom", "une construction")).to_lower()
	p.bornes = Cadastre.en_bornes(deux[0])
	p.modifie = true
	p.prix = Cadastre.prix_terrain(p)
	var q := p.duplicate(true)
	q.id = pv._nouvel_id("P")
	q.bornes = Cadastre.en_bornes(deux[1])
	q.prix = Cadastre.prix_terrain(q)
	for x in [p, q]:
		pv.cad.remplacer(x)
		pv.diffuser(x)
	pv.noter("parcelle %s divisée : %s et %s." % [id, id, q.id])
	return ""


func fusionner(j: Dictionary, id: String, id2: String) -> String:
	var e := _peut_arpenter(j)
	if e != "":
		return e
	var p: Dictionary = pv.cad.parcelles.get(id, {})
	var q: Dictionary = pv.cad.parcelles.get(id2, {})
	if p.is_empty() or q.is_empty() or id == id2 or p.has("bat") or q.has("bat"):
		return "Choisis deux parcelles voisines, sans bâtiment de la ville."
	if p.proprio != q.proprio or p.statut != q.statut or p.statut == "provisoire":
		return "Elles n'ont pas le même propriétaire ou le même statut."
	var c := Cadastre.reunir(Cadastre.contour(p), Cadastre.contour(q))
	if c.is_empty():
		return "Ces parcelles ne se touchent pas."
	var bornes := Cadastre.en_bornes(c)
	e = pv.cad.refus_trace(sim.monde, bornes, [id, id2], true)
	if e != "":
		return e
	p.bornes = bornes
	p.modifie = true
	p.prix = int(p.prix) + int(q.prix)
	pv._effacer(id2)
	pv.comptes.erase(id2)
	pv.cad.remplacer(p)
	sim._diffuser_tous({"t": "parcelle_retiree", "id": id2})
	pv.diffuser(p)
	pv.noter("parcelles %s et %s réunies." % [id, id2])
	return ""


func supprimer(j: Dictionary, id: String) -> String:
	var e := _peut_arpenter(j)
	if e != "":
		return e
	var p: Dictionary = pv.cad.parcelles.get(id, {})
	if p.is_empty() or p.has("bat"):
		return "Cette parcelle ne s'efface pas."
	if p.statut == "provisoire":
		return "Réponds d'abord à la demande."
	if not _libre_ou_mj(j, p):
		return "Cette parcelle est à quelqu'un."
	pv._effacer(id)
	sim._diffuser_tous({"t": "parcelle_retiree", "id": id})
	pv.noter("parcelle %s effacée du registre." % id)
	return ""


# ================================================================ actions et sauvegarde
func action(j: Dictionary, type: String, a: Array) -> String:
	match type:
		"bor_commencer":
			return commencer(j)
		"bor_planter":
			return planter(j)
		"bor_oter":
			return oter(j)
		"bor_abandonner":
			return abandonner(j)
		"bor_fermer":
			return fermer(j, str(a[0]) if a.size() == 1 and a[0] is String else "")
		"bor_permis":
			return acheter_permis(j)
		"bor_demander":
			return demander(j)
		"bor_renoncer":
			return renoncer(j)
		"bor_repondre":
			if Simulation._args(a, [TYPE_INT, TYPE_BOOL, TYPE_STRING]):
				return repondre(j, a[0], a[1], a[2])
		"cad_tracer":
			if Simulation._args(a, [TYPE_STRING, TYPE_ARRAY]):
				return tracer(j, a[0], a[1])
		"cad_diviser":
			if Simulation._args(a, [TYPE_STRING, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT]):
				return diviser(j, a[0], Vector2(a[1], a[2]), Vector2(a[3], a[4]))
		"cad_fusionner":
			if Simulation._args(a, [TYPE_STRING, TYPE_STRING]):
				return fusionner(j, a[0], a[1])
		"cad_supprimer":
			if Simulation._args(a, [TYPE_STRING]):
				return supprimer(j, a[0])
	return ""


func exporter() -> Dictionary:
	return {"demandes": demandes, "vu": prevot_vu, "n": _n}


func importer(d: Dictionary) -> void:
	prevot_vu = float(d.get("vu", 0.0))
	_n = int(d.get("n", 1))
	for k in d.get("demandes", {}):
		var x: Dictionary = d.demandes[k]
		x.n = int(x.n)
		if pv.cad.parcelles.has(x.id):
			demandes[x.n] = x
