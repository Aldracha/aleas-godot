class_name Logis
extends RefCounted
## Bâtiments habités (lot 8) : usage de chaque étage, étages loués, portes fermées à clé, comptoirs d'échoppe.
## Dans la structure d'un bâtiment : usages {"0": "echoppe"}, occupants {"1": {cle, nom, loyer, retard}}, a_louer {"1": loyer},
## ferme {"0": true}, entrants [clés]. Un comptoir : vente [{o, u?, ex?, n, prix}], caisse. Doc : docs/parcelles.md
## Décision du 28/12 : l'usage se choisit par le propriétaire, au menu de la porte (E) ; chaque usage a sa taille
## minimale et sa taxe (donnees/p10_parcelles.json).

var sim: Simulation
var prevot: Prevot


func _init(p_sim: Simulation, p_prevot: Prevot) -> void:
	sim = p_sim
	prevot = p_prevot


func _batiment(j: Dictionary, id: int) -> Dictionary:
	var s: Dictionary = sim.structures.get(id, {})
	if s.is_empty() or s.get("type", "") != "batiment" or Batiments.distance(s, j.pos.x, j.pos.z) > 4.0:
		return {}
	return s


# ================================================================ menu de la porte
func dialogue(j: Dictionary, s: Dictionary) -> void:
	var p := prevot.cad.en(Vector2(float(s.x), float(s.z)))
	var a_moi: bool = s.get("proprio", "") == j.cle
	var lignes := []
	var choix := []
	var qui: String = "à toi" if a_moi else ("un bâtiment de la capitale" if s.get("proprio", "") in ["", Cadastre.VILLE] else "à %s" % s.par)
	lignes.append("%s, %s%s." % [s.nom, qui, "" if p.is_empty() else " (parcelle %s)" % p.id])
	if Capitale.est_ville(s):
		lignes.append(str(Donnees.construction.plans.get(s.plan, {}).get("description", "")))
	var detail := []
	for n in int(s.get("etages", 1)):
		var m2 := int(Cadastre.surface_etage(s, n))
		if m2 <= 0:
			continue
		var occ: Dictionary = s.get("occupants", {}).get(str(n), {})
		var u: String = Donnees.parcelles.usages[Cadastre.usage(s, n)].nom if s.get("proprio", "") != "" else ""
		var morceau := "%s : %s%d m²" % ["Rez-de-chaussée" if n == 0 else "Étage %d" % n, "" if u == "" else u.to_lower() + ", ", m2]
		if occ.get("cle", "") != "":
			morceau += ", loué à %s" % occ.nom
		detail.append(morceau)
	if not detail.is_empty():
		lignes.append(" · ".join(detail) + ".")
	if a_moi:
		choix.append({"texte": "Usages, clés et étages à louer…", "type": "cad_batiment", "args": [int(s.id)]})
		if not Capitale.est_ville(s):
			choix.append({"texte": "Agrandir ou modifier…", "type": "ouvrir_architecte", "args": [int(s.id)]})
		if not s.get("contenu", {}).is_empty():
			choix.append({"texte": "Reprendre les matériaux restants", "type": "ouvrir_reserve", "args": [int(s.id)]})
	elif not p.is_empty() and p.statut == "a_vendre":
		lignes.append("À vendre %s, ou à louer %s par saison (terrain et bâtiment)." % [Donnees.monnaie(int(p.prix)), Donnees.monnaie(Cadastre.loyer(p))])
		choix.append({"texte": "Voir l'annonce", "type": "cad_ouvrir", "args": ["parcelle", p.id]})
	elif not p.is_empty() and p.get("note_pub", "") != "":
		lignes.append("(%s)" % p.note_pub)
	if not a_moi:
		for n in s.get("a_louer", {}):
			choix.append({"texte": "Louer %s : %s par saison" % ["le rez-de-chaussée" if n == "0" else "l'étage %s" % n, Donnees.monnaie(int(s.a_louer[n]))], "type": "cad_louer_etage", "args": [int(s.id), int(n)]})
		for n in s.get("occupants", {}):
			if s.occupants[n].get("cle", "") == j.cle:
				choix.append({"texte": "Mon logement (%s)…" % ("rez-de-chaussée" if n == "0" else "étage %s" % n), "type": "cad_batiment", "args": [int(s.id)]})
	choix = sim.portes.choix(j, s) + choix
	if a_moi and not p.is_empty():
		choix.append({"texte": "Ma parcelle (%s)" % p.id, "type": "cad_ouvrir", "args": ["parcelle", p.id]})
	sim._dialogue(j, str(s.nom), lignes, choix)


# ================================================================ usages, clés, entrants
## Celui qui décide à cet étage : l'occupant pour sa porte ; l'usage reste au propriétaire (décision du 28/12).
func usage(j: Dictionary, id: int, n: int, u: String) -> String:
	var s := _batiment(j, id)
	if s.is_empty() or s.get("proprio", "") != j.cle:
		return "Seul le propriétaire choisit l'usage."
	var e := Cadastre.refus_usage(s, n, u)
	if e != "":
		return e
	if Cadastre.usage(s, n) == "echoppe" and u != "echoppe" and sim.structures.values().any(func(c): return c.type == "comptoir" and int(c.get("bat", -1)) == id and int(c.get("etage", 0)) == n):
		return "Retire d'abord le comptoir."
	if not s.has("usages"):
		s.usages = {}
	s.usages[str(n)] = u
	sim.maj_structure(s)
	var def: Dictionary = Donnees.parcelles.usages[u]
	sim._message(j, "%s : %s. %s Taxe : %s par saison." % ["Rez-de-chaussée" if n == 0 else "Étage %d" % n, def.nom.to_lower(), def.effet,
		Donnees.monnaie(maxi(1, roundi(Cadastre.surface_etage(s, n) * float(def.taxe_m2))))], "info")
	return ""


func fermer(j: Dictionary, id: int, n: int, oui: bool) -> String:
	var s := _batiment(j, id)
	if n == 0:
		return "La porte de la rue a sa serrure : E, à la porte."
	if s.is_empty() or Cadastre.maitre_etage(s, n) != j.cle:
		return "Ce n'est pas ton étage."
	if not s.has("ferme"):
		s.ferme = {}
	s.ferme[str(n)] = oui
	sim.maj_structure(s)
	sim._message(j, "Tu %s ton étage." % ("fermes" if oui else "laisses ouvert"), "info")
	return ""


func entrant(j: Dictionary, id: int, nom: String, oui: bool) -> String:
	var s := _batiment(j, id)
	if s.is_empty() or s.get("proprio", "") != j.cle:
		return "Seul le propriétaire en décide."
	var cle: String = sim.courrier.cle_de(nom)
	if cle == "":
		return "Personne ne connaît « %s »." % nom
	var l: Array = s.get("entrants", [])
	l.erase(cle)
	if oui:
		if l.size() >= 12:
			return "Douze personnes au plus."
		l.append(cle)
	s.entrants = l
	sim.maj_structure(s)
	sim._message(j, "%s %s monter aux étages fermés." % [prevot.nom_de(cle), "peut maintenant" if oui else "ne peut plus"], "info")
	return ""


# ================================================================ étages à louer
func proposer(j: Dictionary, id: int, n: int, loyer: int) -> String:
	var s := _batiment(j, id)
	if s.is_empty() or s.get("proprio", "") != j.cle:
		return "Ce bâtiment n'est pas à toi."
	if Cadastre.surface_etage(s, n) <= 0.0:
		return "Il n'y a pas de plancher à cet étage."
	if s.get("occupants", {}).has(str(n)):
		return "Cet étage est déjà loué."
	if not s.has("a_louer"):
		s.a_louer = {}
	if loyer <= 0:
		s.a_louer.erase(str(n))
	else:
		s.a_louer[str(n)] = mini(loyer, 100000)
	sim.maj_structure(s)
	return ""


func louer(j: Dictionary, id: int, n: int) -> String:
	var s := _batiment(j, id)
	if s.is_empty() or not s.get("a_louer", {}).has(str(n)) or s.proprio == j.cle:
		return "Ce n'est pas à louer."
	var l := int(s.a_louer[str(n)])
	if int(j.bourse) < l:
		return "Le premier loyer est de %s." % Donnees.monnaie(l)
	j.bourse -= l
	prevot.mouvement(s.proprio, l)
	s.a_louer.erase(str(n))
	if not s.has("occupants"):
		s.occupants = {}
	s.occupants[str(n)] = {"cle": j.cle, "nom": j.pseudo, "loyer": l, "retard": 0}
	sim.maj_structure(s)
	sim.portes.donner_cles(s, j.cle, 1)
	sim._message(j, "Te voilà chez toi : %s de « %s », %s par saison." % ["le rez-de-chaussée" if n == 0 else "l'étage %d" % n, s.nom, Donnees.monnaie(l)], "info")
	prevot.prevenir(s.proprio, "%s loue %s de « %s »." % [j.pseudo, "le rez-de-chaussée" if n == 0 else "l'étage %d" % n, s.nom])
	return ""


## Le locataire s'en va, ou le propriétaire met fin au bail (l'occupant garde la saison payée : prévenu par lettre).
func liberer(j: Dictionary, id: int, n: int) -> String:
	var s := _batiment(j, id)
	var o: Dictionary = s.get("occupants", {}).get(str(n), {})
	if o.is_empty():
		return "Cet étage est libre."
	if o.cle == j.cle:
		_partir(s, n)
		return ""
	if s.proprio != j.cle:
		return "Tu n'as pas à en décider."
	o.fin = true
	sim.maj_structure(s)
	prevot.prevenir(o.cle, "%s met fin à ton bail (« %s ») à la fin de la saison." % [j.pseudo, s.nom], true)
	sim._message(j, "%s partira à la fin de la saison, qu'il a payée." % o.nom, "info")
	return ""


func _partir(s: Dictionary, n: int) -> void:
	var o: Dictionary = s.occupants[str(n)]
	s.occupants.erase(str(n))
	if s.has("ferme"):
		s.ferme.erase(str(n))
	# ses meubles le suivent : en consigne chez le prévôt
	for m in sim.structures.values():
		if m.get("proprio", "") == o.cle and int(m.get("bat", -1)) == int(s.id) and int(m.get("etage", 0)) == n and m.has("ex"):
			if not prevot.consignes.has(o.cle):
				prevot.consignes[o.cle] = {}
			var c: Dictionary = prevot.consignes[o.cle]
			if m.type == "comptoir":
				vider_comptoir(m, o.cle)
			for obj in Inventaire.objets(m.get("contenu", {})):
				sim.transferer(m.contenu, c, obj, int(m.contenu[obj]))
			sim.ajouter_exemplaire(c, m.ex)
			sim.retirer_structure(m)
	sim.maj_structure(s)
	prevot.prevenir(o.cle, "Tu quittes « %s ». Tes affaires t'attendent en consigne, chez le prévôt." % s.nom)


func percevoir() -> void:
	for s in sim.structures.values():
		for n in s.get("occupants", {}).keys():
			var o: Dictionary = s.occupants[n]
			if o.get("fin", false):
				_partir(s, int(n))
			elif prevot.mouvement(o.cle, -int(o.loyer)):
				o.retard = 0
				if s.proprio in ["", Cadastre.VILLE]:
					prevot.caisse += int(o.loyer)
				else:
					prevot.mouvement(s.proprio, int(o.loyer))
				prevot.prevenir(o.cle, "Loyer de « %s » : %s." % [s.nom, Donnees.monnaie(int(o.loyer))])
			else:
				o.retard = int(o.get("retard", 0)) + 1
				if int(o.retard) >= int(Prevot.reg("saisons_impayees_max")):
					_partir(s, int(n))
				else:
					prevot.prevenir(o.cle, "Tu n'as pas pu payer le loyer de « %s » (%s). À la prochaine saison, il faudra partir." % [s.nom, Donnees.monnaie(int(o.loyer))], true)


# ================================================================ effets des usages
## Usage de l'étage où se trouve ce point ("" hors d'un bâtiment fini).
func usage_ici(pos: Vector3, etage: int) -> String:
	var b := sim.batiments.dedans(pos.x, pos.z)
	if b.is_empty() or b.get("type", "") != "batiment" or b.get("proprio", "") == "":
		return ""
	return Cadastre.usage(b, etage)


func bonus_qualite(j: Dictionary) -> float:
	return float(Donnees.parcelles.usages.atelier.bonus_niveau) if usage_ici(j.pos, int(j.get("etage", 0))) == "atelier" else 0.0


func refus_comptoir(x: float, z: float, etage: int) -> String:
	return "" if usage_ici(Vector3(x, 0, z), etage) == "echoppe" else "Un comptoir se pose dans une échoppe : choisis d'abord cet usage, au menu de la porte."


# ================================================================ comptoir d'échoppe
func ouvrir_comptoir(j: Dictionary, s: Dictionary) -> void:
	var l := []
	for v in s.get("vente", []):
		l.append({"o": v.o, "n": int(v.n), "prix": int(v.prix), "desc": Inventaire.decrire(v.ex) if v.has("ex") else Donnees.nom_objet(v.o)})
	var a_moi: bool = s.proprio == j.cle
	sim.reseau.vers(j.id, "s_evenement", [{"t": "comptoir", "id": int(s.id), "vente": l, "a_moi": a_moi, "par": s.par, "caisse": int(s.get("caisse", 0)) if a_moi else 0}])


func _comptoir(j: Dictionary, id: int) -> Dictionary:
	var s: Dictionary = sim.structures.get(id, {})
	if s.is_empty() or s.type != "comptoir" or Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(s.x), float(s.z))) > 3.5 or int(s.get("etage", 0)) != int(j.get("etage", 0)):
		return {}
	return s


## Mettre en vente : un objet ordinaire (uid = -1) ou un exemplaire précis.
func mettre_en_vente(j: Dictionary, id: int, objet: String, uid: int, n: int, prix: int) -> String:
	var s := _comptoir(j, id)
	if s.is_empty() or s.proprio != j.cle:
		return "Ce comptoir n'est pas à toi."
	if not s.has("vente"):
		s.vente = []
	if s.vente.size() >= 24:
		return "Le comptoir est plein."
	prix = clampi(prix, 1, 100000)
	if uid >= 0:
		var e := sim.retirer_exemplaire(j.inventaire, uid)
		if e.is_empty():
			return "Tu n'as pas cet objet."
		s.vente.append({"o": e.o, "ex": e, "n": 1, "prix": prix})
	else:
		n = mini(n, int(j.inventaire.get(objet, 0)))
		if n <= 0 or Inventaire.est_unique(objet):
			return "Tu n'en as pas."
		sim.retirer_de(j.inventaire, objet, n)
		var deja: Array = s.vente.filter(func(v): return v.o == objet and int(v.prix) == prix and not v.has("ex"))
		if deja.is_empty():
			s.vente.append({"o": objet, "n": n, "prix": prix})
		else:
			deja[0].n = int(deja[0].n) + n
	ouvrir_comptoir(j, s)
	return ""


func retirer(j: Dictionary, id: int, i: int) -> String:
	var s := _comptoir(j, id)
	if s.is_empty() or s.proprio != j.cle or i < 0 or i >= s.get("vente", []).size():
		return "Ce comptoir n'est pas à toi."
	_rendre(s.vente[i], j.inventaire)
	s.vente.remove_at(i)
	ouvrir_comptoir(j, s)
	return ""


func _rendre(v: Dictionary, inv: Dictionary) -> void:
	if v.has("ex"):
		sim.ajouter_exemplaire(inv, v.ex)
	else:
		sim.donner_a(inv, v.o, int(v.n))


func acheter(j: Dictionary, id: int, i: int, n: int, prix_vu: int) -> String:
	var s := _comptoir(j, id)
	if s.is_empty() or i < 0 or i >= s.get("vente", []).size():
		return "Cet article n'est plus là."
	var v: Dictionary = s.vente[i]
	if int(v.prix) != prix_vu:
		ouvrir_comptoir(j, s)
		return "Le prix a changé."
	n = clampi(n, 1, int(v.n))
	var total := n * int(v.prix)
	if int(j.bourse) < total:
		return "Il te faut %s." % Donnees.monnaie(total)
	j.bourse -= total
	s.caisse = int(s.get("caisse", 0)) + total
	if v.has("ex"):
		sim.ajouter_exemplaire(j.inventaire, v.ex)
	else:
		sim.donner_a(j.inventaire, v.o, n)
	v.n = int(v.n) - n
	if int(v.n) <= 0:
		s.vente.remove_at(i)
	sim._message(j, "Tu achètes %d %s pour %s." % [n, Donnees.nom_objet(v.o).to_lower(), Donnees.monnaie(total)], "info")
	prevot.prevenir(s.proprio, "On a acheté %d %s à ton comptoir (%s)." % [n, Donnees.nom_objet(v.o).to_lower(), Donnees.monnaie(total)])
	sim.pratiquer(j, "commercer")
	ouvrir_comptoir(j, s)
	return ""


func relever(j: Dictionary, id: int) -> String:
	var s := _comptoir(j, id)
	if s.is_empty() or s.proprio != j.cle:
		return "Ce comptoir n'est pas à toi."
	var n := int(s.get("caisse", 0))
	if n <= 0:
		return "La caisse est vide."
	j.bourse += n
	s.caisse = 0
	sim._message(j, "Tu relèves la caisse : %s." % Donnees.monnaie(n), "info")
	ouvrir_comptoir(j, s)
	return ""


## Saisie, départ, démontage : la marchandise et la caisse reviennent à leur propriétaire.
func vider_comptoir(s: Dictionary, cle: String) -> void:
	if int(s.get("caisse", 0)) > 0:
		prevot.mouvement(cle, int(s.caisse))
		s.caisse = 0
	if s.get("vente", []).is_empty():
		return
	if not prevot.consignes.has(cle):
		prevot.consignes[cle] = {}
	for v in s.vente:
		_rendre(v, prevot.consignes[cle])
	s.vente = []


# ================================================================ actions venues du client
func action(j: Dictionary, type: String, a: Array) -> String:
	var I := TYPE_INT
	match type:
		"cad_batiment":
			if Simulation._args(a, [I]):
				var s := _batiment(j, a[0])
				if s.is_empty():
					return "Approche-toi du bâtiment."
				sim.reseau.vers(j.id, "s_evenement", [{"t": "batiment", "id": a[0]}])
		"cad_usage":
			if Simulation._args(a, [I, I, TYPE_STRING]):
				return usage(j, a[0], a[1], a[2])
		"cad_fermer":
			if Simulation._args(a, [I, I, TYPE_BOOL]):
				return fermer(j, a[0], a[1], a[2])
		"cad_entrant":
			if Simulation._args(a, [I, TYPE_STRING, TYPE_BOOL]):
				return entrant(j, a[0], a[1], a[2])
		"cad_proposer_etage":
			if Simulation._args(a, [I, I, I]):
				return proposer(j, a[0], a[1], a[2])
		"cad_louer_etage":
			if Simulation._args(a, [I, I]):
				return louer(j, a[0], a[1])
		"cad_liberer_etage":
			if Simulation._args(a, [I, I]):
				return liberer(j, a[0], a[1])
		"cpt_vendre":
			if Simulation._args(a, [I, TYPE_STRING, I, I, I]):
				return mettre_en_vente(j, a[0], a[1], a[2], a[3], a[4])
		"cpt_retirer":
			if Simulation._args(a, [I, I]):
				return retirer(j, a[0], a[1])
		"cpt_acheter":
			if Simulation._args(a, [I, I, I, I]):
				return acheter(j, a[0], a[1], a[2], a[3])
		"cpt_relever":
			if Simulation._args(a, [I]):
				return relever(j, a[0])
	return ""
