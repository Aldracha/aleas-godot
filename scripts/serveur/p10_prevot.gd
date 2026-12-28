class_name Prevot
extends RefCounted
## Le prévôt : ventes, locations, impôts, saisies, registre, arpentage (lot 8, décisions du 28/12).
## Règles communes : scripts/commun/cadastre.gd. Étages, usages, portes et comptoirs : scripts/serveur/p10_logis.gd.
## Doc : docs/parcelles.md
##
## - Le prévôt PNJ (Maître Anselme) vend et loue au prix du registre. Un MJ peut confier la charge à un joueur
##   (/mj prevot <nom>) : il trace les parcelles, fixe les prix dans une fourchette, réserve des terrains.
## - Loyers et impôts tombent à chaque changement de saison (14 jours réels), pris dans la bourse, joueur connecté ou non.
## - Impayé : une lettre d'avertissement ; au bout de « saisons_impayees_max » saisons, la ville reprend la parcelle.

var sim: Simulation
var cad := Cadastre.new()
var logis: Logis
var caisse := 0                  # caisse de la ville (bronze)
var journal: Array = []          # registre : [{jour, texte}]
var prevot_cle := ""             # joueur prévôt ("" : le PNJ seul)
var prevot_nom := ""
var notes := {}                  # notes personnelles du prévôt : id de parcelle -> texte
var comptes := {}                # id de parcelle -> {du, retard} (privé)
var consignes := {}              # clé -> inventaire rendu après une saisie
var effaces: Array = []          # lots prédécoupés qui n'existent plus (redessinés, réunis, droits acquis)
var derniere_saison := -1
var _demandes := {}              # numéro -> demande en attente d'une réponse
var _n_demande := 1


func _init(p_sim: Simulation) -> void:
	sim = p_sim
	cad.creer_lots()
	cad.obligatoire = bool(Cadastre.reg("obligatoire"))
	logis = Logis.new(p_sim, self)


static func reg(cle: String) -> Variant:
	return Donnees.parcelles.reglages[cle]


func saison_en_cours() -> int:
	return floori(sim.jours_calendrier() / float(Donnees.saisons.duree_saison_jours_reels))


## Après le chargement et la pose des bâtiments de la ville : propriétaires de la ville, droits acquis.
func demarrer() -> void:
	for id in cad.parcelles:
		var p: Dictionary = cad.parcelles[id]
		if p.has("etat_bat"):
			var s := batiment_ville(p)
			if not s.is_empty():
				for k in p.etat_bat:
					s[k] = p.etat_bat[k]
			p.erase("etat_bat")
	if derniere_saison < 0:
		derniere_saison = saison_en_cours()
	droits_acquis()


# ================================================================ bourses (joueur connecté ou non)
func bourse(cle: String) -> int:
	var j := sim.joueur_par_cle(cle)
	return int(j.bourse) if not j.is_empty() else int(sim._sauvegardes.get(cle, {}).get("bourse", 0))


func mouvement(cle: String, n: int) -> bool:
	if n < 0 and bourse(cle) < -n:
		return false
	var j := sim.joueur_par_cle(cle)
	if not j.is_empty():
		j.bourse += n
	elif sim._sauvegardes.has(cle):
		sim._sauvegardes[cle].bourse = int(sim._sauvegardes[cle].get("bourse", 0)) + n
	else:
		return n >= 0
	return true


func nom_de(cle: String) -> String:
	var j := sim.joueur_par_cle(cle)
	return str(j.pseudo) if not j.is_empty() else str(sim._sauvegardes.get(cle, {}).get("pseudo", cle))


func prevenir(cle: String, texte: String, lettre := false) -> void:
	var j := sim.joueur_par_cle(cle)
	if not j.is_empty():
		sim._message(j, texte, "voix")
	if lettre:
		sim.courrier.officielle(cle, nom_de(cle), "Le prévôt", texte)


func noter(texte: String) -> void:
	var d := Calendrier.date(sim.jours_calendrier())
	journal.append({"jour": "%s, jour %d, an %d" % [Donnees.saisons.saisons[d[1]].nom, int(d[3]), int(d[0])], "texte": texte})
	if journal.size() > 200:
		journal = journal.slice(-200)
	sim.journal.emit("registre : " + texte)


func diffuser(p: Dictionary) -> void:
	sim._diffuser_tous({"t": "parcelle", "p": p})


# ================================================================ lieux et rôles
func est_prevot(j: Dictionary) -> bool:
	return (prevot_cle != "" and j.cle == prevot_cle) or AdminMJ.autorise(sim.admin.role(j), "mj")


func au_comptoir(j: Dictionary) -> bool:
	var ici := Vector2(j.pos.x, j.pos.z)
	if ici.distance_to(Vector2(float(Donnees.parcelles.prevot.x), float(Donnees.parcelles.prevot.z))) < 5.0:
		return true
	var pj := sim.joueur_par_cle(prevot_cle) if prevot_cle != "" else {}
	return not pj.is_empty() and pj.id != j.id and Vector2(pj.pos.x, pj.pos.z).distance_to(ici) < 5.0


func sur_place(j: Dictionary, p: Dictionary) -> bool:
	return Cadastre.distance(p, Vector2(j.pos.x, j.pos.z)) < 3.0


func batiment_ville(p: Dictionary) -> Dictionary:
	if not p.has("bat"):
		return {}
	return sim.structures.get(int(Donnees.capitale.id_premier_batiment) + int(p.bat), {})


func structures_sur(p: Dictionary) -> Array:
	return sim.structures.values().filter(func(s): return not Charge.est_vehicule(s) and s.type != "ballot" and cad.en(Vector2(float(s.x), float(s.z))).get("id", "") == p.id)


func impot(p: Dictionary) -> int:
	return Cadastre.impot(p, structures_sur(p))


## Ce que la parcelle coûte à son occupant à chaque saison.
func charge(p: Dictionary) -> int:
	if p.statut == "louee":
		return Cadastre.loyer(p) + impot(p) - maxi(1, roundi(float(p.prix) * float(reg("impot"))))
	return impot(p)


# ================================================================ acheter, louer, rendre
func acheter(j: Dictionary, id: String) -> String:
	var p: Dictionary = cad.parcelles.get(id, {})
	if p.is_empty() or (p.statut != "a_vendre" and not (p.statut == "louee" and p.proprio == j.cle)):
		return "Cette parcelle n'est pas à vendre."
	if not au_comptoir(j) and not sur_place(j, p):
		return "Va voir le prévôt, ou le panneau de la parcelle."
	if int(j.bourse) < int(p.prix):
		return "Il te faut %s (tu as %s)." % [Donnees.monnaie(int(p.prix)), Donnees.monnaie(int(j.bourse))]
	j.bourse -= int(p.prix)
	caisse += int(p.prix)
	_attribuer(p, j.cle, j.pseudo, "vendue")
	noter("parcelle %s vendue à %s pour %s." % [id, j.pseudo, Donnees.monnaie(int(p.prix))])
	sim._message(j, "La parcelle %s est à toi. Impôt : %s par saison." % [id, Donnees.monnaie(charge(p))], "info")
	return ""


func louer(j: Dictionary, id: String) -> String:
	var p: Dictionary = cad.parcelles.get(id, {})
	if p.is_empty() or p.statut != "a_vendre":
		return "Cette parcelle n'est pas à louer."
	if not au_comptoir(j) and not sur_place(j, p):
		return "Va voir le prévôt, ou le panneau de la parcelle."
	var l := Cadastre.loyer(p)
	if int(j.bourse) < l:
		return "Le premier loyer est de %s (tu as %s)." % [Donnees.monnaie(l), Donnees.monnaie(int(j.bourse))]
	j.bourse -= l
	caisse += l
	_attribuer(p, j.cle, j.pseudo, "louee")
	noter("parcelle %s louée à %s, %s par saison." % [id, j.pseudo, Donnees.monnaie(l)])
	sim._message(j, "Tu loues la parcelle %s : %s par saison, la première est payée. Tu peux y bâtir ; deux loyers impayés, et la ville la reprend avec ce qui est dessus." % [id, Donnees.monnaie(charge(p))], "info")
	return ""


## Rendre une parcelle louée, ou revendre la sienne à la ville (à la moitié de son prix).
func rendre(j: Dictionary, id: String) -> String:
	var p: Dictionary = cad.parcelles.get(id, {})
	if p.is_empty() or p.proprio != j.cle:
		return "Cette parcelle n'est pas la tienne."
	if not au_comptoir(j):
		return "Cela se règle chez le prévôt."
	var gain := roundi(float(p.prix) * float(reg("rachat_ville"))) if p.statut == "vendue" else 0
	gain = mini(gain, caisse)             # la ville ne paie qu'avec ce qu'elle a
	if gain > 0:
		caisse -= gain
		j.bourse += gain
	noter("parcelle %s rendue à la ville par %s%s." % [id, j.pseudo, "" if gain == 0 else " contre %s" % Donnees.monnaie(gain)])
	_reprendre(p, j.cle)
	sim._message(j, "La ville reprend la parcelle %s%s. Tes affaires laissées dans les coffres t'attendent en consigne, chez le prévôt." % [id,
		"" if gain == 0 else " et te verse %s" % Donnees.monnaie(gain)], "info")
	return ""


## Nouveau titulaire : la parcelle et tout ce qui est dessus.
func _attribuer(p: Dictionary, cle: String, nom: String, statut: String) -> void:
	var avant: String = p.proprio
	p.proprio = cle
	p.nom = nom
	p.statut = statut
	p.droits = {}
	p.erase("note_pub")
	comptes.erase(p.id)
	var ville := batiment_ville(p)
	for s in structures_sur(p):
		var a: String = s.get("proprio", "")
		if a == cle and s != ville:
			continue
		if s == ville or a == Cadastre.VILLE or (avant != "" and a == avant):
			s.proprio = cle
			if s.type != "batiment" or s == ville:
				s.par = nom
			if s == ville and int(s.get("lits", 0)) == 0:
				s.lits = Chantiers._lits_estimes(Donnees.construction.plans[s.plan])
			sim.maj_structure(s)
			if s == ville:
				sim.portes.neuves(s, cle)      # serrure neuve, deux clés
	cad._sale = true
	diffuser(p)


## La ville reprend une parcelle (saisie, fin de bail, revente) : bâtiments à la ville, contenu des coffres en consigne.
func _reprendre(p: Dictionary, cle: String) -> void:
	var valeur := 0
	for s in structures_sur(p):
		if s.get("proprio", "") != cle:
			continue
		if s.has("contenu") and not Capitale.est_ville(s) and not Inventaire.objets(s.contenu).is_empty():
			if not consignes.has(cle):
				consignes[cle] = {}
			for o in Inventaire.objets(s.contenu):
				sim.transferer(s.contenu, consignes[cle], o, int(s.contenu[o]))
		if s.type == "boite_aux_lettres":
			for e in s.get("courrier", []):
				if not sim.courrier.poste_restante.has(cle):
					sim.courrier.poste_restante[cle] = []
				sim.courrier.poste_restante[cle].append(e)
			sim.retirer_structure(s)
			continue
		if s.type == "comptoir":
			logis.vider_comptoir(s, cle)
		if Elevage.est_enclos(s):
			for b in sim.elevage.occupants(int(s.id)):
				b.ferme.enclos = -1            # les bêtes restent à leur maître
		s.proprio = Cadastre.VILLE if not Capitale.est_ville(s) else ""
		s.par = "la Capitale"
		s.ferme = {}
		s.entrants = []
		s.portes = {}                      # la ville change les serrures
		s.erase("enseigne")
		if s.type == "batiment" and not Capitale.est_ville(s):
			valeur += Cadastre.valeur_plan(s)
		sim.maj_structure(s)
	p.proprio = ""
	p.nom = ""
	p.modifie = true
	p.statut = "a_vendre"
	p.droits = {}
	p.prix = Cadastre.prix_terrain(p) + valeur
	if p.has("bat"):
		p.prix += Cadastre.valeur_plan(Donnees.construction.plans[Donnees.capitale.batiments[int(p.bat)].plan])
	else:
		for l in Donnees.parcelles.lots:
			if l.id == p.id:
				p.prix = int(l.prix) + valeur
	comptes.erase(p.id)
	diffuser(p)


# ================================================================ vente entre joueurs (acte chez le prévôt)
func proposer_vente(j: Dictionary, id: String, a_qui: String, prix: int) -> String:
	var p: Dictionary = cad.parcelles.get(id, {})
	if p.is_empty() or p.proprio != j.cle or p.statut != "vendue":
		return "On ne vend que ce qu'on possède (une parcelle louée ne se revend pas)."
	if not au_comptoir(j):
		return "L'acte se signe devant le prévôt."
	var autre := _joueur_nomme(a_qui)
	if autre.is_empty() or autre.id == j.id:
		return "Personne de ce nom n'est là."
	if autre.pos.distance_to(j.pos) > 8.0:
		return "%s doit être présent devant le prévôt." % autre.pseudo
	prix = clampi(prix, 0, 1000000)
	_demander(autre, {"type": "vente", "id": id, "de": j.cle, "prix": prix},
		"%s te cède la parcelle %s et tout ce qui est dessus%s." % [j.pseudo, id, " pour %s" % Donnees.monnaie(prix) if prix > 0 else ", en don"])
	sim._message(j, "Ta proposition est faite à %s." % autre.pseudo, "info")
	return ""


func _joueur_nomme(nom: String) -> Dictionary:
	for p in sim.joueurs.values():
		if not p.get("pnj", false) and str(p.pseudo).to_lower() == nom.strip_edges().to_lower():
			return p
	return {}


func _demander(j: Dictionary, d: Dictionary, texte: String) -> void:
	d.a = j.cle
	d.fin = sim.temps + 120.0
	_demandes[_n_demande] = d
	sim._dialogue(j, "Le prévôt", [texte, "Acceptes-tu ?"], [{"texte": "Accepter", "type": "cad_repondre", "args": [_n_demande, true]},
		{"texte": "Refuser", "type": "cad_repondre", "args": [_n_demande, false]}])
	_n_demande += 1


func repondre(j: Dictionary, n: int, oui: bool) -> String:
	var d: Dictionary = _demandes.get(n, {})
	_demandes.erase(n)
	if d.is_empty() or d.a != j.cle or sim.temps > float(d.fin):
		return "Cette proposition n'est plus valable."
	if not oui:
		prevenir(str(d.de), "%s refuse ta proposition." % j.pseudo)
		return ""
	var p: Dictionary = cad.parcelles.get(d.id, {})
	if d.type == "vente":
		if p.is_empty() or p.proprio != d.de:
			return "Cette proposition n'est plus valable."
		if int(j.bourse) < int(d.prix):
			return "Il te faut %s." % Donnees.monnaie(int(d.prix))
		var taxe := roundi(int(d.prix) * float(reg("taxe_vente")))
		j.bourse -= int(d.prix)
		mouvement(str(d.de), int(d.prix) - taxe)
		caisse += taxe
		var vendeur := nom_de(str(d.de))
		_attribuer(p, j.cle, j.pseudo, "vendue")
		noter("parcelle %s cédée par %s à %s%s." % [p.id, vendeur, j.pseudo, " pour %s" % Donnees.monnaie(int(d.prix)) if int(d.prix) > 0 else ", en don"])
		sim._message(j, "La parcelle %s est à toi." % p.id, "info")
		prevenir(str(d.de), "%s a signé : la parcelle %s est à lui%s." % [j.pseudo, p.id, "" if int(d.prix) == 0 else " (tu reçois %s, taxe de la ville déduite)" % Donnees.monnaie(int(d.prix) - taxe)])
	elif d.type == "trace":
		return _appliquer_trace(j, d)
	return ""


# ================================================================ droits partagés
func droits(j: Dictionary, id: String, nom: String, liste: Dictionary) -> String:
	var p: Dictionary = cad.parcelles.get(id, {})
	if p.is_empty() or p.proprio != j.cle:
		return "Cette parcelle n'est pas la tienne."
	var cle: String = sim.courrier.cle_de(nom)
	if cle == "" or cle == j.cle:
		return "Personne ne connaît « %s »." % nom
	var d := {"nom": nom_de(cle)}
	for k in Cadastre.DROITS:
		if bool(liste.get(k, false)):
			d[k] = true
	# le droit d'habiter vaut une clé des bâtiments de la parcelle
	for s in structures_sur(p):
		if s.type == "batiment":
			var l: Array = s.get("entrants", [])
			l.erase(cle)
			if d.has("habiter"):
				l.append(cle)
				if not p.droits.get(cle, {}).get("habiter", false):
					sim.portes.donner_cles(s, cle, 1)
			s.entrants = l
			sim.maj_structure(s)
	if d.size() == 1:
		p.droits.erase(cle)
		sim._message(j, "%s n'a plus aucun droit sur la parcelle %s." % [d.nom, id], "info")
	else:
		if not p.droits.has(cle) and p.droits.size() >= 12:
			return "Douze personnes au plus par parcelle."
		p.droits[cle] = d
		sim._message(j, "%s peut : %s, sur la parcelle %s." % [d.nom, ", ".join(Cadastre.DROITS.keys().filter(func(k): return d.has(k)).map(func(k): return Cadastre.DROITS[k])), id], "info")
		prevenir(cle, "%s te donne des droits sur sa parcelle %s." % [j.pseudo, id])
	diffuser(p)
	return ""


# ================================================================ saisons : loyers, impôts, saisies
func chaque_seconde() -> void:
	var s := saison_en_cours()
	if derniere_saison >= 0 and s > derniere_saison:
		for k in mini(s - derniere_saison, 4):
			percevoir()
	derniere_saison = s
	if sim._tick % 1200 == 0:
		_abris()


func percevoir() -> void:
	var recettes := 0
	for id in cad.parcelles.keys():
		var p: Dictionary = cad.parcelles[id]
		if p.proprio == "":
			continue
		var c: Dictionary = comptes.get(id, {"du": 0, "retard": 0})
		c.du = int(c.du) + charge(p)
		if mouvement(p.proprio, -int(c.du)):
			recettes += int(c.du)
			prevenir(p.proprio, "Nouvelle saison : %s de %s pour la parcelle %s." % ["loyer" if p.statut == "louee" else "impôt", Donnees.monnaie(int(c.du)), id])
			comptes.erase(id)
			continue
		c.retard = int(c.retard) + 1
		comptes[id] = c
		if int(c.retard) >= int(reg("saisons_impayees_max")):
			var qui: String = p.proprio
			noter("parcelle %s reprise à %s : %d saisons impayées." % [id, p.nom, int(c.retard)])
			prevenir(qui, "Faute de paiement, la ville reprend la parcelle %s et ce qui s'y trouve. Le contenu de tes coffres t'attend en consigne, chez le prévôt." % id, true)
			_reprendre(p, qui)
		else:
			prevenir(p.proprio, "Tu dois %s à la ville pour la parcelle %s. Sans paiement avant la prochaine saison, la ville la reprendra. On paie chez le prévôt." % [Donnees.monnaie(int(c.du)), id], true)
	caisse += recettes
	if recettes > 0:
		noter("loyers et impôts de la saison : %s." % Donnees.monnaie(recettes))
	logis.percevoir()


func payer(j: Dictionary) -> String:
	if not au_comptoir(j):
		return "On paie chez le prévôt."
	var total := 0
	for id in comptes.keys():
		if cad.parcelles.get(id, {}).get("proprio", "") != j.cle:
			continue
		if int(j.bourse) < int(comptes[id].du):
			return "Il te manque de quoi payer la parcelle %s (%s)." % [id, Donnees.monnaie(int(comptes[id].du))]
		j.bourse -= int(comptes[id].du)
		caisse += int(comptes[id].du)
		total += int(comptes[id].du)
		comptes.erase(id)
	if total == 0:
		return "Tu ne dois rien à la ville."
	sim._message(j, "Tu règles tes dettes envers la ville : %s." % Donnees.monnaie(total), "info")
	return ""


func dettes(cle: String) -> int:
	var t := 0
	for id in comptes:
		if cad.parcelles.get(id, {}).get("proprio", "") == cle:
			t += int(comptes[id].du)
	return t


# ================================================================ droits acquis (constructions d'avant les parcelles)
func droits_acquis() -> void:
	var n := 0
	for s in sim.structures.values():
		var cle: String = s.get("proprio", "")
		if cle in ["", Cadastre.VILLE] or Capitale.est_ville(s) or s.type in ["feu_de_camp", "abri", "ballot", "fleche"] or Chasse.est_piege(s) or Charge.est_vehicule(s) or s.has("ex") or cle.begins_with("robot"):
			continue
		var e := Cadastre.emprise(s)
		if _couvert(cle, e):
			continue
		if _donner_autour(cle, str(s.get("par", "")), e):
			n += 1
		else:
			noter("litige : %s de %s empiète sur un autre terrain ; un maître du jeu doit trancher." % [s.get("nom", s.type), s.get("par", "?")])
	if n > 0:
		noter("%d parcelle(s) reconnue(s) à leurs bâtisseurs (droits acquis)." % n)


func _couvert(cle: String, e: Array) -> bool:
	for q in [Vector2(e[0], e[1]), Vector2(e[2], e[1]), Vector2(e[2], e[3]), Vector2(e[0], e[3])]:
		if not Cadastre.droit(cad.en(q), cle, "batir"):
			return false
	return true


func _donner_autour(cle: String, nom: String, e: Array) -> bool:
	for marge in [float(reg("marge_acquis")), 2.0, 0.0]:
		var r := [floorf((e[0] - marge) / 2.0) * 2.0, floorf((e[1] - marge) / 2.0) * 2.0, ceilf((e[2] + marge) / 2.0) * 2.0, ceilf((e[3] + marge) / 2.0) * 2.0]
		# on réunit avec ses propres droits acquis voisins (une ferme = une parcelle)
		var reunis := []
		var change := true
		while change:
			change = false
			for id in cad.parcelles:
				var p: Dictionary = cad.parcelles[id]
				if not id in reunis and p.get("acquis", false) and p.proprio == cle and Cadastre.rects_se_touchent(r, Cadastre.boite(p.rects), 0.01):
					r = Cadastre.boite([r] + p.rects)
					reunis.append(id)
					change = true
		var gene := false
		var a_retirer := []
		for id in cad.parcelles:
			if id in reunis:
				continue
			for r2 in cad.parcelles[id].rects:
				if Cadastre.rects_se_touchent(r, r2):
					if cad.parcelles[id].statut == "a_vendre" and not cad.parcelles[id].has("bat"):
						a_retirer.append(id)      # un lot prédécoupé et libre s'efface devant ce qui est déjà bâti
					else:
						gene = true
		if gene:
			continue
		for id in reunis + a_retirer:
			_effacer(id)
		var p := {"id": _nouvel_id("A"), "zone": Cadastre.zone_des_rects([r]), "rects": [r], "statut": "vendue", "proprio": cle, "nom": nom, "droits": {}, "acquis": true}
		p.prix = Cadastre.prix_terrain(p)
		cad.remplacer(p)
		return true
	return false


func _effacer(id: String) -> void:
	cad.retirer(id)
	if Donnees.parcelles.lots.any(func(l): return l.id == id) and not id in effaces:
		effaces.append(id)


func _nouvel_id(lettre: String) -> String:
	var n := 1
	while cad.parcelles.has("%s%02d" % [lettre, n]):
		n += 1
	return "%s%02d" % [lettre, n]


# ================================================================ hors des parcelles : feu et abri de fortune, récolte
## Un feu ou un abri se pose aussi sur un terrain qui n'est à personne ; l'abri y est temporaire.
func signaler_pose(s: Dictionary) -> void:
	if s.type == "abri" and not Cadastre.droit(cad.en(Vector2(s.x, s.z)), s.proprio, "batir"):
		s.fin_reelle = sim.unix_now() + float(reg("abri_jours_reels")) * 86400.0


func consolider(j: Dictionary, s: Dictionary) -> String:
	if s.type != "abri" or not s.has("fin_reelle"):
		return "Cet abri tient bien."
	if int(j.inventaire.get("Item_Res_Bois", 0)) < 3:
		return "Il te faut 3 bois pour consolider l'abri."
	sim.retirer_de(j.inventaire, "Item_Res_Bois", 3)
	s.fin_reelle = sim.unix_now() + float(reg("abri_jours_reels")) * 86400.0
	sim.montrer_geste(j, "marteau")
	sim._message(j, "Tu consolides l'abri : il tiendra encore %d jours." % int(reg("abri_jours_reels")), "info")
	return ""


func _abris() -> void:
	for s in sim.structures.values():
		if s.type == "abri" and s.has("fin_reelle") and sim.unix_now() > float(s.fin_reelle):
			prevenir(s.proprio, "Ton abri de fortune s'est effondré, faute d'entretien.")
			sim.retirer_structure(s)


## Récolter sur la parcelle d'un autre, c'est se servir chez lui (mêmes suites que le vol dans une réserve, en plus léger).
func recolte_chez_autrui(j: Dictionary, ou: Vector2) -> void:
	var p := cad.en(ou)
	if j.get("pnj", false) or cad.droit_ici(j.cle, ou, "recolter"):
		return
	sim.modifier_karma(j, float(reg("vol_recolte_karma")))
	sim._message(j, "Tu te sers sur la parcelle de %s. Cela pourrait se savoir." % p.nom, "voix")
	var pr := sim.joueur_par_cle(p.proprio)
	if not pr.is_empty():
		sim._message(pr, "%s récolte sur ta parcelle %s !" % [sim._nom_vu_par(pr, j), p.id], "voix")


# ================================================================ arpentage (prévôt joueur et MJ)
func _peut_arpenter(j: Dictionary) -> String:
	if not est_prevot(j):
		return "Seul le prévôt trace les parcelles."
	if AdminMJ.autorise(sim.admin.role(j), "mj"):
		return ""
	return "" if int(j.inventaire.get("Item_Out_Chaine", 0)) > 0 or sim.objet_en_main(j) == "Item_Out_Chaine" else "Il te faut la chaîne d'arpenteur."


static func _rects_propres(brut: Array) -> Array:
	var res := []
	for r in brut.slice(0, 6):
		if typeof(r) != TYPE_ARRAY or r.size() != 4:
			return []
		var q := []
		for v in r:
			if not typeof(v) in [TYPE_INT, TYPE_FLOAT] or is_nan(float(v)) or absf(float(v)) > 100000.0:
				return []
			q.append(float(v))
		res.append([minf(q[0], q[2]), minf(q[1], q[3]), maxf(q[0], q[2]), maxf(q[1], q[3])])
	return res


## Créer (id vide) ou redessiner une parcelle.
func tracer(j: Dictionary, id: String, brut: Array) -> String:
	var e := _peut_arpenter(j)
	if e != "":
		return e
	var rects := _rects_propres(brut)
	var p: Dictionary = cad.parcelles.get(id, {})
	if id != "" and (p.is_empty() or p.zone == "ville"):
		return "Cette parcelle ne se redessine pas."
	e = cad.refus_trace(sim.monde, rects, [id])
	if e != "":
		return e
	if id != "" and p.proprio != "" and p.proprio != j.cle and not AdminMJ.autorise(sim.admin.role(j), "mj"):
		return _accord(j, p, {"type": "trace", "quoi": "tracer", "id": id, "rects": rects}, "Le prévôt veut redessiner ta parcelle %s (%d m² au lieu de %d)." % [id,
			int(Cadastre.surface({"rects": rects})), int(Cadastre.surface(p))])
	return _appliquer_trace(j, {"quoi": "tracer", "id": id, "rects": rects})


func _accord(j: Dictionary, p: Dictionary, d: Dictionary, texte: String) -> String:
	var pr := sim.joueur_par_cle(p.proprio)
	if pr.is_empty():
		return "%s doit être là pour donner son accord." % p.nom
	d.de = j.cle
	_demander(pr, d, texte)
	sim._message(j, "On attend l'accord de %s." % p.nom, "info")
	return ""


func _appliquer_trace(j: Dictionary, d: Dictionary) -> String:
	match d.quoi:
		"tracer":
			var e := cad.refus_trace(sim.monde, d.rects, [d.id])
			if e != "":
				return e
			var neuf: bool = d.id == ""
			var p: Dictionary = cad.parcelles.get(d.id, {"id": _nouvel_id("P"), "statut": "a_vendre", "proprio": "", "nom": "", "droits": {}})
			p.rects = d.rects
			p.zone = Cadastre.zone_des_rects(d.rects)
			p.prix = Cadastre.prix_terrain(p)
			p.modifie = true
			cad.remplacer(p)
			diffuser(p)
			noter("parcelle %s %s (%d m²)." % [p.id, "tracée" if neuf else "redessinée", int(Cadastre.surface(p))])
			sim._message(j, "Parcelle %s enregistrée : %d m², %s." % [p.id, int(Cadastre.surface(p)), Donnees.monnaie(int(p.prix))], "info")
		"supprimer":
			_effacer(d.id)
			sim._diffuser_tous({"t": "parcelle_retiree", "id": d.id})
			noter("parcelle %s effacée du registre." % d.id)
	return ""


func diviser(j: Dictionary, id: String, axe: String, valeur: float) -> String:
	var e := _peut_arpenter(j)
	if e != "":
		return e
	var p: Dictionary = cad.parcelles.get(id, {})
	if p.is_empty() or p.zone == "ville" or p.rects.size() != 1:
		return "On ne divise qu'une parcelle d'un seul rectangle, hors de la ville."
	if p.proprio != "" and p.proprio != j.cle and not AdminMJ.autorise(sim.admin.role(j), "mj"):
		return "Cette parcelle est vendue."
	var r: Array = p.rects[0]
	valeur = roundf(valeur / 2.0) * 2.0
	var a := r.duplicate()
	var b := r.duplicate()
	if axe == "x":
		a[2] = valeur
		b[0] = valeur
	else:
		a[3] = valeur
		b[1] = valeur
	for morceau in [a, b]:
		e = cad.refus_trace(sim.monde, [morceau], [id])
		if e != "":
			return e
	for s in structures_sur(p):
		var em := Cadastre.emprise(s)
		if (axe == "x" and em[0] < valeur and em[2] > valeur) or (axe == "z" and em[1] < valeur and em[3] > valeur):
			return "La limite couperait %s." % str(s.get("nom", "une construction")).to_lower()
	p.rects = [a]
	p.modifie = true
	p.prix = Cadastre.prix_terrain(p)
	var q := p.duplicate(true)
	q.id = _nouvel_id("P")
	q.rects = [b]
	q.prix = Cadastre.prix_terrain(q)
	for x in [p, q]:
		cad.remplacer(x)
		diffuser(x)
	noter("parcelle %s divisée : %s et %s." % [id, id, q.id])
	return ""


func fusionner(j: Dictionary, id: String, id2: String) -> String:
	var e := _peut_arpenter(j)
	if e != "":
		return e
	var p: Dictionary = cad.parcelles.get(id, {})
	var q: Dictionary = cad.parcelles.get(id2, {})
	if p.is_empty() or q.is_empty() or id == id2 or p.zone == "ville" or q.zone == "ville":
		return "Choisis deux parcelles voisines, hors de la ville."
	if p.proprio != q.proprio or p.statut != q.statut:
		return "Elles n'ont pas le même propriétaire ou le même statut."
	var rects: Array = p.rects + q.rects
	var b := Cadastre.boite(rects)
	if absf(Cadastre.surface({"rects": [b]}) - Cadastre.surface({"rects": rects})) < 0.5:
		rects = [b]                    # elles forment un rectangle : on simplifie
	e = cad.refus_trace(sim.monde, rects, [id, id2])
	if e != "":
		return e
	p.rects = rects
	p.modifie = true
	p.prix = int(p.prix) + int(q.prix)
	_effacer(id2)
	comptes.erase(id2)
	cad.remplacer(p)
	sim._diffuser_tous({"t": "parcelle_retiree", "id": id2})
	diffuser(p)
	noter("parcelles %s et %s réunies." % [id, id2])
	return ""


func supprimer(j: Dictionary, id: String) -> String:
	var e := _peut_arpenter(j)
	if e != "":
		return e
	var p: Dictionary = cad.parcelles.get(id, {})
	if p.is_empty() or p.zone == "ville":
		return "Cette parcelle ne s'efface pas."
	if p.proprio != "" and not AdminMJ.autorise(sim.admin.role(j), "mj"):
		return "Cette parcelle est à quelqu'un."
	return _appliquer_trace(j, {"quoi": "supprimer", "id": id})


## Statut (à vendre, réservée, publique), prix et note du registre.
func modifier(j: Dictionary, id: String, statut: String, prix: int, note: String) -> String:
	if not est_prevot(j):
		return "Seul le prévôt tient le registre."
	var p: Dictionary = cad.parcelles.get(id, {})
	if p.is_empty():
		return "Parcelle inconnue."
	note = note.strip_edges().left(160)
	if note == "":
		notes.erase(id)
	else:
		notes[id] = note
	if p.proprio != "" or (p.has("bat") and p.statut == "publique"):
		return ""                     # vendue ou publique : seule la note change
	p.modifie = true
	if statut in ["a_vendre", "reservee", "publique"]:
		p.statut = statut
	var base := Cadastre.prix_terrain(p)
	if p.has("bat"):
		base += Cadastre.valeur_plan(Donnees.construction.plans[Donnees.capitale.batiments[int(p.bat)].plan])
	var f: Array = reg("prix_prevot")
	if AdminMJ.autorise(sim.admin.role(j), "mj"):
		p.prix = clampi(prix, 1, 1000000)
	else:
		p.prix = clampi(prix, roundi(base * (1.0 + float(f[0]))), roundi(base * (1.0 + float(f[1]))))
		if int(p.prix) != prix:
			sim._message(j, "Le prix reste entre %s et %s." % [Donnees.monnaie(roundi(base * (1.0 + float(f[0])))), Donnees.monnaie(roundi(base * (1.0 + float(f[1]))))], "info")
	diffuser(p)
	return ""


## Un MJ confie la charge à un joueur (nom vide : le PNJ reprend seul).
func nommer(nom: String) -> String:
	if nom == "":
		var ancien := prevot_nom
		prevot_cle = ""
		prevot_nom = ""
		if ancien != "":
			noter("%s quitte la charge de prévôt." % ancien)
		return "Maître Anselme tient seul le registre."
	var cle: String = sim.courrier.cle_de(nom)
	if cle == "":
		return "Aucun personnage de ce nom."
	prevot_cle = cle
	prevot_nom = nom_de(cle)
	noter("%s est nommé prévôt de la Capitale." % prevot_nom)
	var j := sim.joueur_par_cle(cle)
	if not j.is_empty():
		_remettre_outils(j)
		sim._message(j, "Te voilà prévôt de la Capitale : tu reçois la chaîne d'arpenteur et ton registre.", "voix")
	return "%s est le nouveau prévôt." % prevot_nom


func _remettre_outils(j: Dictionary) -> void:
	for o in ["Item_Out_Chaine", "Item_Registre_Prevot"]:
		if int(j.inventaire.get(o, 0)) == 0 and sim.objet_en_main(j) != o:
			sim.donner_a(j.inventaire, o, 1)


# ================================================================ dialogues et panneaux
func dialogue(j: Dictionary) -> void:
	var lignes := ["Maître Anselme, prévôt de la Capitale. Je tiens le registre des terres : j'en vends, j'en loue, et je veille aux impôts."]
	var choix := [{"texte": "Voir les parcelles à vendre ou à louer", "type": "cad_ouvrir", "args": ["registre", ""]}]
	if prevot_nom != "":
		lignes.append("La charge est à %s ; en son absence, je signe pour lui." % prevot_nom)
	if j.cle == prevot_cle and (int(j.inventaire.get("Item_Registre_Prevot", 0)) == 0 or (int(j.inventaire.get("Item_Out_Chaine", 0)) == 0 and sim.objet_en_main(j) != "Item_Out_Chaine")):
		choix.append({"texte": "Demander la chaîne d'arpenteur et le registre", "type": "cad_outils", "args": []})
	var miennes := cad.parcelles.values().filter(func(p): return p.proprio == j.cle)
	if not miennes.is_empty():
		choix.append({"texte": "Mes parcelles (%d)" % miennes.size(), "type": "cad_ouvrir", "args": ["miennes", ""]})
	var du := dettes(j.cle)
	if du > 0:
		lignes.append("Tu dois %s à la ville. Règle-le avant la prochaine saison." % Donnees.monnaie(du))
		choix.append({"texte": "Payer ce que je dois (%s)" % Donnees.monnaie(du), "type": "cad_payer", "args": []})
	if consignes.has(j.cle):
		choix.append({"texte": "Reprendre mes affaires en consigne", "type": "cad_consigne", "args": []})
	sim._dialogue(j, str(Donnees.parcelles.prevot.nom), lignes, choix)


## Ouvre un panneau chez le client, avec ce qui n'est pas public (dettes, notes du prévôt).
func ouvrir(j: Dictionary, vue: String, id: String) -> String:
	var ici := Vector2(j.pos.x, j.pos.z)
	var perso := vue == "prevot"
	if vue in ["registre", "miennes"]:
		var r: Dictionary = Donnees.parcelles.registre
		if not au_comptoir(j) and ici.distance_to(Vector2(float(r.x), float(r.z))) > 3.0:
			return "Le registre se consulte sur son lutrin, chez le prévôt."
	elif perso and not est_prevot(j):
		return "Ce registre est celui du prévôt : tu n'y as pas droit."
	elif vue == "parcelle":
		if not cad.parcelles.has(id):
			return "Parcelle inconnue."
		if not au_comptoir(j) and not sur_place(j, cad.parcelles[id]) and not est_prevot(j):
			return "Approche-toi de la parcelle."
	var ev := {"t": "cadastre", "vue": vue, "id": id, "comptoir": au_comptoir(j), "prevot": est_prevot(j), "journal": journal.slice(-40), "comptes": {}, "notes": {}, "charges": {}}
	for pid in cad.parcelles:
		var p: Dictionary = cad.parcelles[pid]
		if p.proprio == j.cle or perso:
			if comptes.has(pid):
				ev.comptes[pid] = comptes[pid]
		if p.proprio == j.cle or pid == id:
			ev.charges[pid] = charge(p)
	if perso or (est_prevot(j) and vue == "parcelle"):
		ev.notes = notes
		ev.caisse = caisse
	sim.reseau.vers(j.id, "s_evenement", [ev])
	return ""


func reprendre_consigne(j: Dictionary) -> String:
	if not au_comptoir(j) or not consignes.has(j.cle):
		return "Il n'y a rien pour toi."
	var c: Dictionary = consignes[j.cle]
	for o in Inventaire.objets(c):
		sim.transferer(c, j.inventaire, o, int(c[o]))
	consignes.erase(j.cle)
	sim._message(j, "Tu reprends tes affaires.", "info")
	return ""


# ================================================================ actions venues du client
func action(j: Dictionary, type: String, a: Array) -> String:
	match type:
		"cad_ouvrir":
			if Simulation._args(a, [TYPE_STRING, TYPE_STRING]):
				return ouvrir(j, a[0], a[1])
		"cad_acheter":
			if Simulation._args(a, [TYPE_STRING]):
				return _puis_ouvrir(j, acheter(j, a[0]), a[0])
		"cad_louer":
			if Simulation._args(a, [TYPE_STRING]):
				return _puis_ouvrir(j, louer(j, a[0]), a[0])
		"cad_rendre":
			if Simulation._args(a, [TYPE_STRING]):
				return rendre(j, a[0])
		"cad_vendre":
			if Simulation._args(a, [TYPE_STRING, TYPE_STRING, TYPE_INT]):
				return proposer_vente(j, a[0], a[1], a[2])
		"cad_repondre":
			if Simulation._args(a, [TYPE_INT, TYPE_BOOL]):
				return repondre(j, a[0], a[1])
		"cad_droits":
			if Simulation._args(a, [TYPE_STRING, TYPE_STRING, TYPE_DICTIONARY]):
				return droits(j, a[0], a[1], a[2])
		"cad_payer":
			return payer(j)
		"cad_consigne":
			return reprendre_consigne(j)
		"cad_outils":
			if j.cle == prevot_cle and au_comptoir(j):
				_remettre_outils(j)
		"cad_tracer":
			if Simulation._args(a, [TYPE_STRING, TYPE_ARRAY]):
				return tracer(j, a[0], a[1])
		"cad_diviser":
			if Simulation._args(a, [TYPE_STRING, TYPE_STRING, TYPE_FLOAT]):
				return diviser(j, a[0], a[1], a[2])
		"cad_fusionner":
			if Simulation._args(a, [TYPE_STRING, TYPE_STRING]):
				return fusionner(j, a[0], a[1])
		"cad_supprimer":
			if Simulation._args(a, [TYPE_STRING]):
				return supprimer(j, a[0])
		"cad_modifier":
			if Simulation._args(a, [TYPE_STRING, TYPE_STRING, TYPE_INT, TYPE_STRING]):
				return modifier(j, a[0], a[1], a[2], a[3])
		"cad_consolider":
			if Simulation._args(a, [TYPE_INT]):
				return consolider(j, sim.structures.get(a[0], {"type": ""}))
		_:
			return logis.action(j, type, a)
	return ""


func _puis_ouvrir(j: Dictionary, erreur: String, id: String) -> String:
	if erreur == "":
		ouvrir(j, "parcelle", id)
	return erreur


# ================================================================ sauvegarde
func exporter() -> Dictionary:
	var lots := {}
	for id in cad.parcelles:
		var p: Dictionary = cad.parcelles[id].duplicate()
		if p.proprio == "" and not p.get("modifie", false) and not id.left(1) in ["P", "A"]:
			continue
		var s := batiment_ville(p)
		if not s.is_empty() and s.get("proprio", "") != "":
			p.etat_bat = {}
			for k in ["proprio", "par", "lits", "usages", "occupants", "ferme", "entrants", "portes", "enseigne"]:
				if s.has(k):
					p.etat_bat[k] = s[k]
		lots[id] = p
	return {"parcelles": lots, "effaces": effaces, "caisse": caisse, "journal": journal, "prevot": [prevot_cle, prevot_nom], "notes": notes, "comptes": comptes,
		"consignes": consignes, "saison": derniere_saison, "obligatoire": cad.obligatoire}


func importer(d: Dictionary) -> void:
	if d.is_empty():
		return
	# les lots prédécoupés restés libres et intacts suivent les données ; le reste vient de la sauvegarde
	var anciens: Dictionary = d.get("parcelles", {})
	effaces = d.get("effaces", [])
	for id in effaces:
		cad.parcelles.erase(id)
	for id in anciens:
		var p: Dictionary = anciens[id]
		p.prix = int(p.prix)
		if p.has("bat"):
			p.bat = int(p.bat)
			p.rects = cad.parcelles.get(id, p).rects
		cad.parcelles[id] = p
	cad._sale = true
	caisse = int(d.get("caisse", 0))
	journal = d.get("journal", [])
	prevot_cle = str(d.get("prevot", ["", ""])[0])
	prevot_nom = str(d.get("prevot", ["", ""])[1])
	notes = d.get("notes", {})
	comptes = d.get("comptes", {})
	consignes = d.get("consignes", {})
	for c in consignes:
		sim.migrer_inventaire(consignes[c])
		for e in consignes[c].get(Inventaire.CLE, []):
			e.u = int(e.u)
			sim.prochain_uid = maxi(sim.prochain_uid, int(e.u) + 1)
	derniere_saison = int(d.get("saison", -1))
