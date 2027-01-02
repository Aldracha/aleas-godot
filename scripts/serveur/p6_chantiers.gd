class_name Chantiers
extends RefCounted
## Construction, phase A (21/12) : le CHANTIER. On pose un plan (en transparence), on y dépose les matériaux,
## puis joueurs et ouvriers PNJ montent les modules, étape par étape : sols, murs, accès à l'étage, étage suivant,
## pignons, toit. Les durées sont en heures de travail (jeu), longues : plusieurs jours réels pour une maison.
## Les ouvriers PNJ travaillent le jour, même quand leur maître n'est pas connecté (le serveur tourne en continu).
## Géométrie commune : scripts/commun/batiments.gd. Données : donnees/construction.json. Doc : docs/construction.md

var sim: Simulation
var _reserves := {}       # "idStructure:idModule" -> [id du travailleur, jusqu'à (temps)] : qui monte quoi
var _alerte_attente := {} # id de chantier -> jour de jeu de la dernière alerte « matériaux manquants »


func _init(p_sim: Simulation) -> void:
	sim = p_sim


static func D() -> Dictionary:
	return Donnees.construction


## Heures de travail (jeu) par seconde réelle, pour un travailleur d'efficacité 1.
func taux_horaire() -> float:
	return 24.0 / float(sim.R.duree_jour)


# ================================================================ poser un plan
## Le plan désigné : « remise » (tout fait) ou « u:12 » (un objet Plan du sac, dessiné à la table d'architecte).
static func resoudre(j: Dictionary, ref: String) -> Dictionary:
	if ref.begins_with("u:"):
		var e := Inventaire.trouver(j.inventaire, int(ref.substr(2)))
		return e.get("plan", {}) if e.get("o", "") == "Item_Plan" else {}
	var P: Dictionary = D().plans.get(ref, {})
	return {} if P.get("ville", false) else P


## `a` : angle libre en plus des quarts de tour, par crans de 15°, entre −45° et 45° (lot 3 du 29/12).
func poser(j: Dictionary, plan: String, x: float, z: float, r: int, a := 0.0) -> String:
	var P := resoudre(j, plan)
	if P.is_empty():
		return "Plan inconnu."
	r = posmod(r, 4)
	a = clampf(snappedf(a, PI / 12.0), -PI / 4.0, PI / 4.0) if is_finite(a) else 0.0
	var refus := Batiments.refus_plan(sim.monde, sim.structures.values(), sim.ressource_presente, j.pos, P, x, z, r, -1, sim.prevot.cad, j.cle, a)
	if refus != "":
		return refus
	var etages := 1
	for m in P.modules:
		etages = maxi(etages, int(m.n) + 1)
	var s := {"id": sim.prochaine_structure, "type": "chantier", "plan": plan if not plan.begins_with("u:") else "perso", "nom": P.nom, "x": x, "z": z, "r": r,
		"etages": etages,
		"angle": float(r) * PI * 0.5 + a, "a": a, "w": int(P.w), "d": int(P.d), "par": j.pseudo, "proprio": j.cle, "contenu": {},
		"debut": sim.temps, "lits": int(P.get("lits", _lits_estimes(P))), "modules": []}
	s.base_y = Batiments.base_y(sim.monde, s)
	if P.has("toits"):
		s.toits = P.toits
	for m in P.modules:
		var c: Dictionary = m.duplicate()
		c.f = 0.0
		c.m = false
		s.modules.append(c)
	sim.structures[s.id] = s
	sim.prochaine_structure += 1
	sim.maj_structure(s)
	sim._message(j, "Chantier posé : %s. Dépose les matériaux (E sur le chantier), puis au travail — toi ou tes ouvriers." % P.nom, "info")
	sim.journal.emit("chantier %s posé par %s (#%d)" % [plan, j.pseudo, s.id])
	return ""


## Plan dessiné : un lit pour 6 m² de sol habitable (au moins 1).
static func _lits_estimes(P: Dictionary) -> int:
	var sols: int = P.modules.filter(func(m): return Batiments.def(m.t).get("famille", "") == "sol").size()
	return maxi(1, int(sols * 4 / 6))


# ================================================================ atelier d'architecte (phase C) et agrandissements (phase B)
func pres_de_la_table(j: Dictionary) -> bool:
	var A: Dictionary = D().architecte
	return Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(A.x), float(A.z))) <= float(A.portee) + 0.5


## Règles de dessin : le plan est valable, et le talent Architecture pour un plan complexe.
func refus_dessin(j: Dictionary, P: Dictionary) -> String:
	var err := Batiments.erreurs_plan(P)
	if not err.is_empty():
		return err[0]
	if Batiments.plan_complexe(P) and not str(D().architecte.talent) in j.talents:
		return "Sans le talent Architecture, un plan reste simple : un seul niveau, 6 cases au plus."
	return ""


## Dessiner un plan à la table d'architecte : un objet « Plan » dans le sac (coûte une toile).
func dessiner(j: Dictionary, brut: Dictionary) -> String:
	if not pres_de_la_table(j):
		return "Il faut être à la table d'architecte (au village)."
	var P := Batiments.plan_propre(brut)
	if P.nom == "":
		P.nom = "Plan de %s" % j.pseudo
	var refus := refus_dessin(j, P)
	if refus != "":
		return refus
	var cout: Dictionary = D().architecte.cout
	for o in cout:
		if int(j.inventaire.get(o, 0)) < int(cout[o]):
			return "Il te faut %s pour dessiner un plan." % sim._liste_objets(cout)
	for o in cout:
		sim.retirer_de(j.inventaire, o, int(cout[o]))
	var b := Batiments.bilan(P)
	P.auteur = j.pseudo
	P.materiaux = b.materiaux
	P.travail = b.travail
	P.lits = _lits_estimes(P)
	var e := Inventaire.nouvel(sim.prochain_uid, "Item_Plan", "correcte", j.pseudo)
	sim.prochain_uid += 1
	e.plan = P
	sim.ajouter_exemplaire(j.inventaire, e)
	if Batiments.plan_complexe(P):
		sim._gagner(j, str(D().architecte.talent))
	sim.pratiquer(j, "apprendre", 0.5)
	sim._message(j, "Tu dessines le plan « %s ». Il est dans ton sac : pose-le (B > Plans), donne-le ou vends-le." % P.nom, "info")
	return ""


## Agrandir ou modifier un bâtiment fini (ou un chantier) : `brut` est le nouveau plan complet ; `di`, `dj` le nombre
## de cases ajoutées à l'ouest et au nord (les modules existants sont décalés d'autant). Les modules gardés gardent
## leur avancement ; ceux qui disparaissent sont démolis (matériaux perdus) ; les nouveaux sont à bâtir.
func agrandir(j: Dictionary, s: Dictionary, brut: Dictionary, di: int, dj: int) -> String:
	if s.get("proprio", "") != j.cle:
		return "Ce bâtiment n'est pas le tien."
	if Batiments.distance(s, j.pos.x, j.pos.z) > 8.0:
		return "Approche-toi du bâtiment."
	if di < 0 or dj < 0 or di > Batiments.TAILLE_MAX or dj > Batiments.TAILLE_MAX:
		return "Décalage impossible."
	var P := Batiments.plan_propre(brut)
	P.nom = str(s.nom)
	var refus := refus_dessin(j, P)
	if refus != "":
		return refus
	# où tombe le nouveau plan dans le monde : son centre, exprimé dans le repère de l'ancien
	var c: float = float(D().reglages.case)
	var centre := Batiments.vers_monde(s, float(P.w) * c * 0.5 - di * c, float(P.d) * c * 0.5 - dj * c)
	var nouveau := {"id": int(s.id), "x": centre.x, "z": centre.y, "r": int(s.r), "w": int(P.w), "d": int(P.d)}
	# le nouvel emplacement : terrain sec, pas d'arbre ni d'autre construction, pas plus haut que le sol fini
	var autres := sim.structures.values().filter(func(o): return int(o.get("id", -1)) != int(s.id) and int(o.get("bat", -1)) != int(s.id))          # ses meubles ne gênent pas
	if s.get("atre") is Array:
		var essai := {"w": int(P.w), "d": int(P.d), "modules": P.modules}
		var gene := Atres.refus(essai, int(s.atre[0]) + di, int(s.atre[1]) + dj, int(s.atre[2]))
		if gene != "":
			return "Ta cheminée ne tiendrait plus (%s). Démonte-la d'abord." % gene.trim_suffix(".").to_lower()
	var t := Batiments.releve_terrain(sim.monde, nouveau)
	if not t[2]:
		return "Le sol est trop humide pour s'étendre là."
	if float(t[1]) > float(s.base_y) + 0.05:
		return "Le terrain monte trop de ce côté : le sol de l'extension serait sous terre."
	if float(s.base_y) - float(t[0]) > float(D().reglages.pente_max) + 0.6:
		return "Le terrain descend trop de ce côté."
	for o in autres:
		var ro: float = Batiments.rayon(o) if Batiments.est_batiment(o) else float(Donnees.recettes.get(o.type, {}).get("emprise", 1.0))
		if Batiments.est_batiment(o):
			if Batiments.distance(o, centre.x, centre.y) < 0.5 or Batiments._rectangles_proches(nouveau, o):
				return "Une autre construction gêne l'agrandissement."
		elif Batiments.distance(nouveau, float(o.x), float(o.z)) < ro + 0.2:
			return "Une autre construction gêne l'agrandissement."
	for res in sim.monde.ressources:
		if absf(float(res[2]) - centre.x) < 12 and absf(float(res[3]) - centre.y) < 12:
			if Batiments.distance(nouveau, float(res[2]), float(res[3])) < 0.8 and sim.ressource_presente(int(res[0])):
				return "Dégage d'abord le terrain (arbre, rocher ou buisson)."
	# modules : on garde ceux qui sont toujours dans le plan (décalés), avec leur avancement
	var anciens := {}
	for m in s.modules:
		var d2: Dictionary = m.duplicate()
		d2.i = int(m.i) + di
		d2.j = int(m.j) + dj
		anciens[_signature(d2)] = d2
	var mods := []
	var nouveaux := 0
	for m in P.modules:
		var sig := _signature(m)
		if anciens.has(sig):
			var garde: Dictionary = anciens[sig]
			for x in ["b", "r"]:                  # un pan de rive devenu milieu perd son débord : rien à rebâtir
				garde.erase(x)
				if m.has(x):
					garde[x] = m[x]
			mods.append(garde)
			anciens.erase(sig)
		else:
			var n: Dictionary = m.duplicate()
			n.f = 0.0
			n.m = false
			mods.append(n)
			nouveaux += 1
	var demolis := anciens.size()
	if nouveaux == 0 and demolis == 0:
		return "Rien n'a changé."
	arreter_tous(int(s.id))
	s.x = centre.x
	s.z = centre.y
	s.w = int(P.w)
	s.d = int(P.d)
	s.modules = mods
	if s.get("atre") is Array:
		s.atre = [int(s.atre[0]) + di, int(s.atre[1]) + dj, int(s.atre[2])]
	if P.has("toits"):
		s.toits = P.toits
	s.etages = 1 + mods.map(func(m): return int(m.n)).max()
	s.lits = maxi(int(s.get("lits", 0)), _lits_estimes(P))
	if nouveaux > 0:
		s.type = "chantier"
		s.debut = sim.temps
		if not s.has("contenu"):
			s.contenu = {}
	sim.batiments.maj(s)
	sim.maj_structure(s)
	for p in sim.joueurs.values():
		verifier_etage(p)
	sim._message(j, "Travaux : %d module%s à bâtir, %d démoli%s. Dépose les matériaux sur le chantier." % [nouveaux, "s" if nouveaux > 1 else "", demolis, "s" if demolis > 1 else ""], "info")
	sim.journal.emit("agrandissement de #%d par %s : +%d, -%d" % [s.id, j.pseudo, nouveaux, demolis])
	return ""


static func _signature(m: Dictionary) -> String:
	return "%s|%d|%d|%d|%d|%s|%d" % [m.t, int(m.i), int(m.j), int(m.n), int(m.get("c", -1)), str(m.get("h", []).map(func(v): return snappedf(float(v), 0.01))), int(m.get("q", -1))]


# ================================================================ étapes et modules
## Clé d'ordre d'un module : on monte un étage après l'autre ; à chaque étage sols, murs, accès ; pignons et toit en dernier.
static func cle(m: Dictionary) -> int:
	return int(m.n) * 10 + int(Batiments.def(m.t).get("rang", 0))


## Modules de l'étape en cours (indices) : ceux, pas encore bâtis, de la plus petite clé.
static func etape_en_cours(s: Dictionary) -> Array:
	var kmin := 1 << 30
	for m in s.modules:
		if not Batiments.bati(m):
			kmin = mini(kmin, cle(m))
	var res := []
	for k in s.modules.size():
		var m: Dictionary = s.modules[k]
		if not Batiments.bati(m) and cle(m) == kmin:
			res.append(k)
	return res


static func avancement(s: Dictionary) -> float:
	var fait := 0.0
	var total := 0.0
	for m in s.modules:
		var r := Batiments.requis(m)
		total += r
		fait += minf(float(m.get("f", 0.0)), r)
	return fait / maxf(total, 0.001)


## Matériaux qui manquent pour lancer l'étape en cours : {objet: quantité}.
static func manquants(s: Dictionary) -> Dictionary:
	var besoin := {}
	for k in etape_en_cours(s):
		var m: Dictionary = s.modules[k]
		if m.get("m", false):
			continue
		for o in Batiments.def(m.t).get("materiaux", {}):
			besoin[o] = int(besoin.get(o, 0)) + int(Batiments.def(m.t).materiaux[o])
	var res := {}
	for o in besoin:
		var manque := int(besoin[o]) - int(s.contenu.get(o, 0))
		if manque > 0:
			res[o] = manque
	return res


## Choisit le module où travailler : de l'étape en cours, que ce travailleur sait faire (`peut(talent)`), libre
## (personne d'autre dessus) ; un module déjà approvisionné d'abord, sinon on prend ses matériaux dans le chantier.
## Renvoie l'indice, ou -1 ; `raison` reçoit la cause si rien n'est possible.
func choisir(s: Dictionary, qui: int, peut: Callable, raison: Array = []) -> int:
	var candidats := etape_en_cours(s)
	var sait := false
	for pass_m in [true, false]:
		for k in candidats:
			var m: Dictionary = s.modules[k]
			var t: String = str(Batiments.def(m.t).get("talent", ""))
			if not peut.call(t):
				continue
			sait = true
			var r: Array = _reserves.get("%d:%d" % [s.id, k], [])
			if not r.is_empty() and int(r[0]) != qui and float(r[1]) > sim.temps:
				continue
			if pass_m and not m.get("m", false):
				continue
			if not m.get("m", false):
				if not _prendre_materiaux(s, m):
					continue
			_reserves["%d:%d" % [s.id, k]] = [qui, sim.temps + 5.0]
			return k
	if candidats.is_empty():
		raison.append("Le chantier est terminé.")
	elif not sait:
		var talents := {}
		for k in candidats:
			var t: String = str(Batiments.def(s.modules[k].t).get("talent", ""))
			if t != "":
				talents[Donnees.nom_talent(t)] = true
		raison.append("L'étape en cours demande : %s." % ", ".join(talents.keys()))
	elif not manquants(s).is_empty():
		raison.append("Il manque des matériaux : %s." % sim._liste_objets(manquants(s)))
	else:
		raison.append("Les autres travaillent déjà sur tout ce qui peut se faire.")
	return -1


func _prendre_materiaux(s: Dictionary, m: Dictionary) -> bool:
	var mats: Dictionary = Batiments.def(m.t).get("materiaux", {})
	for o in mats:
		if int(s.contenu.get(o, 0)) < int(mats[o]):
			return false
	for o in mats:
		sim.retirer_de(s.contenu, o, int(mats[o]))
	m.m = true
	sim.signaler_reserve(s)
	sim.maj_structure(s)      # le module commencé apparaît en transparence plus marquée
	return true


## Ajoute des heures de travail sur le module k. Renvoie true s'il vient d'être bâti.
func avancer(s: Dictionary, k: int, heures: float) -> bool:
	var m: Dictionary = s.modules[k]
	if Batiments.bati(m):
		return false
	m.f = minf(float(m.get("f", 0.0)) + heures, Batiments.requis(m))
	if not Batiments.bati(m):
		return false
	_reserves.erase("%d:%d" % [s.id, k])
	if etape_en_cours(s).is_empty():
		terminer(s)
	else:
		sim.batiments.maj(s)
		sim.maj_structure(s)
	return true


func terminer(s: Dictionary) -> void:
	s.type = "batiment"
	s.erase("debut")
	sim.batiments.maj(s)
	sim.maj_structure(s)
	var p := sim.joueur_par_cle(s.get("proprio", ""))
	if not p.is_empty():
		sim._message(p, "Ton chantier est terminé : %s !" % s.nom, "voix")
	sim.journal.emit("bâtiment terminé : %s de %s (#%d)" % [s.plan, s.par, s.id])


# ================================================================ joueurs
## Le joueur se met au travail sur le chantier (en continu, jusqu'à ce qu'il bouge ou s'épuise).
func commencer(j: Dictionary, s: Dictionary) -> String:
	if s.get("type", "") != "chantier":
		return "Il n'y a plus rien à bâtir ici."
	if Batiments.distance(s, j.pos.x, j.pos.z) > float(D().reglages.portee_travail):
		return "Approche-toi du chantier."
	var raison := []
	var k := choisir(s, int(j.id), func(t): return t == "" or t in j.talents, raison)
	if k < 0:
		return raison[0] if not raison.is_empty() else "Rien à faire pour toi ici."
	j.chantier = {"id": int(s.id), "k": k}
	sim._message(j, "Tu te mets au travail : %s. (Bouge pour t'arrêter.)" % str(Batiments.def(s.modules[k].t).nom).to_lower(), "info")
	return ""


func arreter(j: Dictionary, texte := "") -> void:
	if j.has("chantier"):
		j.erase("chantier")
		if texte != "":
			sim._message(j, texte, "info")


## Chaque seconde : le joueur au travail avance son module (selon sa compétence), fatigue, progresse.
func seconde_joueur(j: Dictionary) -> void:
	var c: Dictionary = j.chantier
	var s: Dictionary = sim.structures.get(int(c.id), {})
	if s.is_empty() or s.type != "chantier":
		arreter(j, "Le chantier est fini." if not s.is_empty() else "")
		return
	if Batiments.distance(s, j.pos.x, j.pos.z) > float(D().reglages.portee_travail) + 0.5:
		arreter(j, "Tu t'éloignes du chantier.")
		return
	if float(j.jauges.energie) < 5.0:
		arreter(j, "Tu es épuisé : repose-toi avant de reprendre.")
		return
	var k := int(c.k)
	if k >= s.modules.size() or Batiments.bati(s.modules[k]) or not k in etape_en_cours(s):
		var raison := []
		k = choisir(s, int(j.id), func(t): return t == "" or t in j.talents, raison)
		if k < 0:
			arreter(j, raison[0] if not raison.is_empty() else "")
			return
		c.k = k
	_reserves["%d:%d" % [s.id, k]] = [int(j.id), sim.temps + 5.0]
	var m: Dictionary = s.modules[k]
	var talent: String = str(Batiments.def(m.t).get("talent", ""))
	var eff := Progression.efficacite(float(j.niveaux.get(talent, 0.0))) if talent != "" else 1.0
	j.jauges.energie = maxf(0.0, float(j.jauges.energie) - float(D().reglages.energie_par_seconde))
	sim.montrer_geste(j, Gestes.de_module(str(m.t)))
	j.derniere_action = sim.temps
	j.derniere_activite = sim.temps
	if sim._tick % 60 == 0:
		var p := Batiments.position_module(s, m)
		sim._debut_action(j, p.x, p.y, Gestes.de_module(str(m.t)))
		sim.pratiquer(j, "construire", 0.5)
		if talent != "":
			sim._gagner(j, talent)
	if avancer(s, k, taux_horaire() * eff):
		sim._message(j, "%s : terminé." % str(Batiments.def(m.t).nom), "info")


# ================================================================ ouvriers PNJ (village.gd les fait marcher)
## Le travail d'un ouvrier : renvoie [chantier, indice du module] ou [] s'il n'y a rien pour lui.
func pour_ouvrier(v: Dictionary, metier: Dictionary) -> Array:
	var peut: Array = metier.get("chantier", [])
	var meilleur := []
	var dmin := INF
	for s in sim.structures.values():
		if s.get("type", "") != "chantier" or s.get("proprio", "") != v.vill.maitre:
			continue
		var raison := []
		var k := choisir(s, int(v.id), func(t): return t in peut, raison)
		if k < 0:
			_alerter(s, raison)
			continue
		var d := Vector2(v.pos.x, v.pos.z).distance_to(Vector2(float(s.x), float(s.z)))
		if d < dmin:
			dmin = d
			meilleur = [s, k]
	return meilleur


## Une fois par jour de jeu au plus, le maître apprend que ses ouvriers attendent (s'il est connecté).
func _alerter(s: Dictionary, raison: Array) -> void:
	var jour := Regles.jour(sim.temps, float(sim.R.duree_jour))
	if raison.is_empty() or int(_alerte_attente.get(int(s.id), -1)) == jour:
		return
	_alerte_attente[int(s.id)] = jour
	var p := sim.joueur_par_cle(s.get("proprio", ""))
	if not p.is_empty() and not str(raison[0]).begins_with("Les autres"):
		sim._message(p, "Tes ouvriers attendent sur le chantier (%s) : %s" % [s.nom, raison[0]], "info")


## Une seconde de travail d'un ouvrier, à son rythme et selon son niveau dans son métier.
func seconde_ouvrier(v: Dictionary, s: Dictionary, k: int, metier: Dictionary) -> void:
	var talent: String = str(metier.get("talent", ""))
	var eff := Progression.efficacite(float(v.niveaux.get(talent, 0.0))) if talent != "" else 1.0
	_reserves["%d:%d" % [s.id, k]] = [int(v.id), sim.temps + 5.0]
	if sim._tick % 100 == 0 and talent != "":
		Progression.gagner(v.niveaux, [talent], talent)
	avancer(s, k, taux_horaire() * eff)


func ouvrier_au_travail(h: float) -> bool:
	return h >= float(D().reglages.debut_journee) and h < float(D().reglages.fin_journee)


# ================================================================ dialogues, abandon, accès aux étages
func dialogue(j: Dictionary, s: Dictionary) -> void:
	if s.type == "batiment":
		sim.prevot.logis.dialogue(j, s)
		return
	var a_moi: bool = s.get("proprio", "") == j.cle
	var lignes := []
	var choix := []
	if s.type == "chantier":
		var faits: int = s.modules.filter(func(m): return Batiments.bati(m)).size()
		lignes.append("Chantier : %s, de %s. %d %% fait (%d modules sur %d)." % [s.nom, s.par, roundi(avancement(s) * 100.0), faits, s.modules.size()])
		var en_cours := {}
		for k in etape_en_cours(s):
			en_cours[str(Batiments.def(s.modules[k].t).nom).to_lower()] = true
		lignes.append("Étape en cours : %s." % ", ".join(en_cours.keys()))
		var man := manquants(s)
		lignes.append("Il manque : %s." % sim._liste_objets(man) if not man.is_empty() else "Les matériaux de cette étape sont là.")
		choix.append({"texte": "Travailler", "type": "travailler_chantier", "args": [int(s.id)]})
		choix.append({"texte": "Déposer des matériaux", "type": "ouvrir_reserve", "args": [int(s.id)]})
		if a_moi:
			choix.append({"texte": "Abandonner le chantier (matériaux rendus)", "type": "abandonner_chantier", "args": [int(s.id)]})
	sim.maj_structure(s)
	sim._dialogue(j, s.nom, lignes, choix)


func abandonner(j: Dictionary, s: Dictionary) -> String:
	if s.get("proprio", "") != j.cle:
		return "Ce chantier n'est pas le tien."
	if s.type != "chantier":
		return "Le bâtiment est fini."
	for o in Inventaire.objets(s.contenu):
		sim.transferer(s.contenu, j.inventaire, o, int(s.contenu[o]))
	arreter_tous(int(s.id))
	sim.batiments.retirer(int(s.id))
	sim.retirer_structure(s)
	sim._message(j, "Tu abandonnes le chantier ; tu reprends les matériaux qui n'ont pas servi.", "info")
	return ""


func arreter_tous(id: int) -> void:
	for p in sim.joueurs.values():
		if p.has("chantier") and int(p.chantier.id) == id:
			arreter(p, "Le chantier est abandonné.")


## Monter ou descendre par l'escalier ou l'échelle (module k du bâtiment s).
func acces(j: Dictionary, s: Dictionary, k: int) -> String:
	if k < 0 or k >= s.modules.size():
		return "Il n'y a rien ici."
	var m: Dictionary = s.modules[k]
	if Batiments.def(m.t).get("famille", "") != "acces" or not Batiments.bati(m):
		return "Ce n'est pas un passage vers l'étage."
	var n := int(m.n)
	var etage := int(j.get("etage", 0))
	var bas := Batiments.centre_case(s, int(m.i), int(m.j))
	var haut_k := Batiments.arrivee_haut(m)
	var haut := Batiments.centre_case(s, haut_k.x, haut_k.y)
	var ici := Vector2(j.pos.x, j.pos.z)
	var nom := "l'escalier" if m.t == "escalier" else "l'échelle"
	if etage == n and ici.distance_to(bas) < 2.0 and not Cadastre.peut_entrer(s, n + 1, j.cle):
		return "L'étage est fermé à clé."
	if etage == n and ici.distance_to(bas) < 2.0:
		if is_nan(sim.batiments.hauteur(haut.x, haut.y, n + 1)):
			return "L'étage n'a pas encore de plancher."
		_changer_etage(j, n + 1, haut)
		sim._message(j, "Tu montes par %s." % nom, "info")
		return ""
	if etage == n + 1 and ici.distance_to(haut) < 2.0:
		_changer_etage(j, n, bas)
		sim._message(j, "Tu descends par %s." % nom, "info")
		return ""
	return "Approche-toi de %s." % nom


func _changer_etage(j: Dictionary, etage: int, ou: Vector2) -> void:
	j.etage = etage
	j.pos = Regles._poser(sim.monde, ou.x, ou.y, sim.batiments, etage)
	j.entrees.clear()
	j.assis = false
	sim.reseau.vers(j.id, "s_teleporte", [j.pos, j.dernier_seq, etage])


## Un personnage à l'étage d'un bâtiment qui disparaît (ou d'un plancher qui n'existe plus) redescend au sol.
func verifier_etage(j: Dictionary) -> void:
	if int(j.get("etage", 0)) > 0 and is_nan(sim.batiments.hauteur(j.pos.x, j.pos.z, int(j.etage))):
		_changer_etage(j, 0, Vector2(j.pos.x, j.pos.z))
