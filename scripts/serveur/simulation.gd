class_name Simulation
extends Node
## Le monde tel que le serveur le connaît. Il fait autorité : déplacements, jauges, inventaires, récolte,
## fabrication, construction, talents, bourse, karma, réputation, villageois, chat de proximité.
## Les clients n'envoient que des intentions. Tourne dans un serveur dédié (sans affichage) ou dans le jeu (mode local).

signal journal(texte: String)

const ETATS := {"repos": 0, "marche": 1, "course": 2, "action": 3, "assis": 4}
const NOMS_ROBOTS := ["Aubin", "Bérengère", "Clotaire", "Douce", "Enguerrand", "Firmine", "Gautier", "Hersende",
	"Isembard", "Jehanne", "Landry", "Mahaut", "Odon", "Pétronille", "Raoul", "Sibylle"]

var R: Dictionary
var monde: Monde
var reseau: Node
var village: Village
var joueurs := {}          # id -> Dictionary (joueurs, robots et villageois)
var ressources := {}       # id -> {type, x, z, coups, repousse_a}
var structures := {}       # id -> {id, type, x, z, angle, par, proprio, contenu?}
var prochaine_structure := 1
var temps := 0.0
var chemin_sauvegarde := ""
var cle_nakama := ""       # si renseignée : seuls les joueurs avec un jeton de compte Nakama valide entrent
var stats := {"joueurs_max": 0, "actions_ok": 0, "refus": 0, "entrees_ignorees": 0, "chats": 0, "octets_instantanes": 0, "ticks": 0}
var _grille := {}          # Vector2i(case de 16 m) -> [ids de ressources]
var _acc := 0.0
var _tick := 0
var _sauvegardes := {}     # clé de personnage -> données de joueur déconnecté
var _points_eau: Array[Vector2] = []
var _prochain_robot := 1000
var _dons := {}            # "a>b" -> temps du dernier don (karma : pas de farm)


func _init(p_reseau: Node, p_chemin_sauvegarde := "") -> void:
	reseau = p_reseau
	R = Donnees.regles
	monde = Donnees.monde
	chemin_sauvegarde = p_chemin_sauvegarde
	for r in monde.ressources:
		var id := int(r[0])
		ressources[id] = {"type": r[1], "x": float(r[2]), "z": float(r[3]), "coups": float(_coups_max(r[1])), "repousse_a": -1.0}
		var c := Vector2i(int(r[2]) >> 4, int(r[3]) >> 4)
		if not _grille.has(c):
			_grille[c] = []
		_grille[c].append(id)
	_points_eau = monde.points_eau()
	village = Village.new(self)
	village.creer_villageois()
	_charger()


func _coups_max(type: String) -> int:
	return int(Donnees.types_ressources[type].coups)


# ================================================================ boucle
func _process(delta: float) -> void:
	_acc += delta
	var n := 0
	while _acc >= Regles.PAS and n < 5:
		_acc -= Regles.PAS
		tick()
		n += 1
	if n == 5:
		_acc = 0.0   # serveur en retard : on ne rattrape pas indéfiniment


func tick() -> void:
	temps += Regles.PAS
	_tick += 1
	stats.ticks = _tick
	for j in joueurs.values():
		if j.get("pnj", false):
			_penser_villageois(j)
		elif j.robot:
			_penser_robot(j)
		_appliquer_entrees(j)
		_jauges(j, Regles.PAS)
		if not j.robot:
			_points_talent(j)
	if _tick % 20 == 0:
		_repousses()
		village.chaque_seconde()
	if _tick % int(R.tick_serveur / R.instantanes_par_seconde) == 0:
		_envoyer_instantanes()
	if _tick % 10 == 0:
		for j in joueurs.values():
			_envoyer_perso(j)
	if chemin_sauvegarde != "" and _tick % int(R.sauvegarde_toutes_les * R.tick_serveur) == 0:
		sauvegarder()


# ================================================================ joueurs
func commande(id: int, type: String, args: Array) -> void:
	if type == "rejoindre":
		if joueurs.has(id):
			return
		if cle_nakama != "":
			var infos := JetonNakama.verifier(str(args[0]), cle_nakama)
			if infos.is_empty():
				stats.refus += 1
				journal.emit("connexion refusée (#%d) : jeton de compte invalide ou expiré" % id)
				reseau.vers(id, "s_refuse", ["Compte non reconnu ou session expirée. Reconnecte-toi."])
				reseau.expulser(id)
				return
			ajouter_joueur(id, str(infos.get("usn", "")), str(args[1]), false, str(infos.uid))
		else:
			ajouter_joueur(id, str(args[0]), str(args[1]))
		return
	if not joueurs.has(id):
		return
	match type:
		"entree":
			_recevoir_entree(joueurs[id], int(args[0]), args[1], bool(args[2]))
		"action":
			_action(joueurs[id], str(args[0]), int(args[1]))
		"action_ext":
			_action_ext(joueurs[id], str(args[0]), args[1] if typeof(args[1]) == TYPE_ARRAY else [])
		"chat":
			_chat(joueurs[id], str(args[0]), str(args[1]))


func nouveau_personnage(id: int, pseudo: String, skin: String, robot: bool, cle: String, depart: Vector2) -> Dictionary:
	return {
		"id": id, "pseudo": pseudo, "skin": skin, "robot": robot, "cle": cle, "pnj": false,
		"pos": monde.position_3d(depart.x, depart.y), "angle": 0.0, "etat": "repos",
		"entrees": [], "dernier_seq": -1, "credit": 4.0, "derniere_action": -10.0, "assis": false,
		"jauges": {"vie": 100.0, "faim": 80.0, "soif": 70.0, "energie": 90.0, "endurance": 100.0},
		"inventaire": {}, "connus": {}, "veilleur": false, "cerveau": {}, "_perso_envoye": "",
		"bourse": 0, "karma": 0.0, "reputation": 0.0, "talents": [], "niveaux": {},
		"points": int(R.talents.points_depart), "temps_jeu": 0.0,
	}


func ajouter_joueur(id: int, pseudo: String, skin: String, robot := false, compte := "") -> void:
	pseudo = _nettoyer_pseudo(pseudo)
	if pseudo == "":
		reseau.vers(id, "s_refuse", ["Nom de personnage invalide (2 à 20 lettres)."])
		return
	var cle_perso := compte if compte != "" else pseudo.to_lower()
	for j in joueurs.values():
		if j.cle == cle_perso or j.pseudo.to_lower() == pseudo.to_lower():
			reseau.vers(id, "s_refuse", ["Ce nom est déjà pris par un personnage en jeu."])
			return
	var depart := monde.point("apparition") + Vector2(randf_range(-3, 3), randf_range(-3, 3))
	var j := nouveau_personnage(id, pseudo, skin, robot, cle_perso, depart)
	var sauve: Dictionary = _sauvegardes.get(cle_perso, {})
	if not sauve.is_empty():
		j.pos = monde.position_3d(float(sauve.x), float(sauve.z))
		for k in ["jauges", "inventaire", "connus", "veilleur", "bourse", "karma", "reputation", "talents", "niveaux", "points", "temps_jeu"]:
			if sauve.has(k):
				j[k] = sauve[k]
		j.bourse = int(j.bourse)
		j.points = int(j.points)
	if j.inventaire.has("Item_Mon_Bronze"):      # anciennes sauvegardes : les pièces étaient des objets
		j.bourse += int(j.inventaire.Item_Mon_Bronze)
		j.inventaire.erase("Item_Mon_Bronze")
	joueurs[id] = j
	stats.joueurs_max = max(stats.joueurs_max, joueurs.size() - village.villageois().size())
	journal.emit("arrivée : %s (#%d)%s%s" % [pseudo, id, " [robot]" if robot else "", " [compte %s]" % compte.left(8) if compte != "" else ""])
	if not robot:
		reseau.vers(id, "s_bienvenue", [_etat_initial(j)])
	for autre in joueurs.values():
		if autre.id != id and not autre.robot:
			reseau.vers(autre.id, "s_evenement", [{"t": "arrivee", "id": id, "nom": _nom_vu_par(autre, j), "skin": skin}])
	if not robot and sauve.is_empty():
		_message(j, "Une voix, en toi : « Tu ne te souviens de rien. Va voir la silhouette encapuchonnée, près du feu du village. »", "voix")


func retirer_joueur(id: int) -> void:
	if not joueurs.has(id) or joueurs[id].get("pnj", false):
		return
	var j: Dictionary = joueurs[id]
	_memoriser(j)
	joueurs.erase(id)
	journal.emit("départ : %s (#%d)" % [j.pseudo, id])
	for autre in joueurs.values():
		if not autre.robot:
			reseau.vers(autre.id, "s_evenement", [{"t": "depart", "id": id}])


func ajouter_robot() -> int:
	_prochain_robot += 1
	var nom: String = NOMS_ROBOTS[(_prochain_robot - 1001) % NOMS_ROBOTS.size()]
	ajouter_joueur(_prochain_robot, nom, "robot_%d" % (_prochain_robot % 4), true)
	return _prochain_robot


func joueur_par_cle(cle: String) -> Dictionary:
	for j in joueurs.values():
		if j.cle == cle and not j.get("pnj", false):
			return j
	return {}


func _nettoyer_pseudo(p: String) -> String:
	var re := RegEx.create_from_string("[^\\p{L}0-9 '\\-]")
	p = re.sub(p.strip_edges(), "", true)
	return p if p.length() >= 2 and p.length() <= 20 else ""


func _nom_vu_par(observateur: Dictionary, cible: Dictionary) -> String:
	if observateur.id == cible.id or observateur.connus.has(cible.pseudo.to_lower()):
		return cible.pseudo
	return "Inconnu(e)"


func _etat_initial(j: Dictionary) -> Dictionary:
	var epuisees := []
	var entamees := {}
	for id in ressources:
		var r: Dictionary = ressources[id]
		if r.repousse_a >= 0.0:
			epuisees.append(id)
		elif r.coups < _coups_max(r.type):
			entamees[id] = ceili(r.coups)
	var autres := []
	for a in joueurs.values():
		if a.id != j.id:
			autres.append({"id": a.id, "nom": _nom_vu_par(j, a), "skin": a.skin, "pnj": a.get("pnj", false)})
	return {"id": j.id, "pseudo": j.pseudo, "cle": j.cle, "temps": temps, "duree_jour": R.duree_jour,
		"pos": j.pos, "epuisees": epuisees, "entamees": entamees, "structures": structures.values().map(_structure_publique),
		"joueurs": autres, "jauges": j.jauges, "inventaire": j.inventaire, "veilleur": j.veilleur}


static func _structure_publique(s: Dictionary) -> Dictionary:
	var p := s.duplicate()
	p.erase("contenu")      # le contenu d'une réserve n'est envoyé qu'à qui l'ouvre
	return p


# ================================================================ déplacement
func _recevoir_entree(j: Dictionary, seq: int, dir: Variant, course: bool) -> void:
	if typeof(dir) != TYPE_VECTOR2 or seq <= j.dernier_seq:
		return
	if j.entrees.size() > 30:
		stats.entrees_ignorees += 1    # client qui envoie trop vite (triche ou très gros retard)
		return
	var d: Vector2 = dir
	if d.length() > 1.0:
		d = d.normalized()             # pas de « super vitesse » possible
	j.entrees.append([seq, d, course])


func _appliquer_entrees(j: Dictionary) -> void:
	# crédit de pas : au plus un pas de déplacement par tick (+ petite réserve pour la gigue réseau)
	j.credit = minf(j.credit + 1.0, 6.0)
	var bouge := false
	while not j.entrees.is_empty() and j.credit >= 1.0:
		var e: Array = j.entrees.pop_front()
		j.credit -= 1.0
		var dir: Vector2 = e[1]
		var course: bool = e[2] and j.jauges.endurance > 0.0
		var avant: Vector3 = j.pos
		j.pos = Regles.deplacer(monde, R, j.pos, dir, course)
		j.dernier_seq = e[0]
		if dir.length_squared() > 0.01:
			bouge = true
			j.angle = atan2(dir.x, dir.y)
			j.assis = false
			j.etat = "course" if course else "marche"
			if course:
				j.jauges.endurance = maxf(0.0, j.jauges.endurance - R.jauges.endurance_course_par_seconde * Regles.PAS)
		if avant.distance_to(j.pos) < 0.001 and dir.length_squared() > 0.01:
			j.etat = "repos"
	if not bouge and j.entrees.is_empty():
		if j.etat in ["marche", "course"]:
			j.etat = "repos"
		if j.etat == "action" and temps - j.derniere_action > 0.6:
			j.etat = "repos"
		if j.assis:
			j.etat = "assis"


func _jauges(j: Dictionary, dt: float) -> void:
	var g: Dictionary = R.jauges
	var J: Dictionary = j.jauges
	var pnj: bool = j.get("pnj", false)
	if not pnj:
		J.faim = maxf(0.0, J.faim - g.faim_par_minute * dt / 60.0)
		J.soif = maxf(0.0, J.soif - g.soif_par_minute * dt / 60.0)
	if j.etat != "course":
		J.endurance = minf(100.0, J.endurance + g.endurance_recuperation_par_seconde * dt)
	var repos: float = g.energie_repos_par_seconde
	if j.assis:
		repos *= g.multiplicateur_repos_assis
	if _tick % 20 == 0:
		j["_pres_feu"] = _structure_proche(j.pos, "feu_de_camp", 6.0) >= 0 or j.pos.distance_to(monde.position_3d(monde.point("feu_village").x, monde.point("feu_village").y)) < 6.0
		j["_pres_abri"] = _structure_proche(j.pos, "abri", 4.0) >= 0 or _structure_proche(j.pos, "cabane", 5.0) >= 0
	if j.get("_pres_feu", false):
		repos *= g.multiplicateur_repos_feu
	if j.get("_pres_abri", false):
		repos *= g.multiplicateur_repos_abri
	if j.etat in ["repos", "assis"] or pnj:
		J.energie = minf(100.0, J.energie + repos * dt * (3.0 if pnj else 1.0))
	if pnj:
		return
	if J.faim <= 0.0 or J.soif <= 0.0:
		J.vie = maxf(0.0, J.vie - g.vie_perdue_par_seconde_si_vide * dt)
	elif J.faim > g.seuil_regen_vie and J.soif > g.seuil_regen_vie:
		J.vie = minf(100.0, J.vie + g.vie_regen_par_seconde * dt)
	if J.vie <= 0.0:
		_mort(j)


func _points_talent(j: Dictionary) -> void:
	j.temps_jeu = float(j.temps_jeu) + Regles.PAS
	var periode: float = float(R.talents.minutes_par_point) * 60.0
	if j.temps_jeu >= periode:
		j.temps_jeu -= periode
		j.points = int(j.points) + 1
		_message(j, "Tu sens que tu pourrais apprendre quelque chose de nouveau. (+1 point de talent — touche K)", "voix")


func _mort(j: Dictionary) -> void:
	# mode Sécurisé du GDD : pas de mort définitive, le Veilleur ramène le personnage
	var p := monde.point("apparition")
	j.pos = monde.position_3d(p.x, p.y)
	j.entrees.clear()
	j.jauges = {"vie": 60.0, "faim": 50.0, "soif": 50.0, "energie": 50.0, "endurance": 100.0}
	_message(j, "Tout devient noir… puis une main froide se pose sur ton front. Le Veilleur t'a ramené au village.", "voix")
	reseau.vers(j.id, "s_teleporte", [j.pos, j.dernier_seq])
	journal.emit("mort et retour : %s" % j.pseudo)


# ================================================================ actions simples
func _action(j: Dictionary, type: String, cible: int) -> void:
	var A: Dictionary = R.actions
	if temps - j.derniere_action < A.delai_entre_actions:
		return _refus(j, "")      # trop rapide : ignoré sans message
	match type:
		"recolter":
			if not _recolter(j, cible):
				return
		"boire":
			if not monde.eau_proche(j.pos.x, j.pos.z, A.portee_eau):
				return _refus(j, "Il n'y a pas d'eau à portée.")
			j.jauges.soif = minf(100.0, j.jauges.soif + R.jauges.boire_gain)
			_debut_action(j, j.pos.x, j.pos.z)
			_message(j, "L'eau est froide et claire.", "info")
		"manger":
			var objet: String = _objet_par_index(cible)
			var def_o: Dictionary = Donnees.objets.get(objet, {})
			if not (def_o.has("faim") or def_o.has("soif")) or j.inventaire.get(objet, 0) <= 0:
				return _refus(j, "Tu n'as rien de tel à manger.")
			retirer_de(j.inventaire, objet, 1)
			j.jauges.faim = minf(100.0, j.jauges.faim + float(def_o.get("faim", 0)))
			j.jauges.soif = minf(100.0, j.jauges.soif + float(def_o.get("soif", 0)))
			_debut_action(j, j.pos.x, j.pos.z)
		"fabriquer":
			_fabriquer(j, _recette_par_index(cible))
		"s_asseoir":
			j.assis = not j.assis
			j.etat = "assis" if j.assis else "repos"
		"se_presenter":
			var autre: Dictionary = joueurs.get(cible, {})
			if autre.is_empty() or j.pos.distance_to(autre.pos) > A.portee_presentation:
				return _refus(j, "Personne n'est assez proche pour t'entendre.")
			if autre.get("pnj", false):
				village.parler_villageois(j, autre)
			else:
				if autre.connus.has(j.pseudo.to_lower()):
					return _refus(j, "Cette personne connaît déjà ton nom.")
				autre.connus[j.pseudo.to_lower()] = true
				if not autre.robot:
					reseau.vers(autre.id, "s_evenement", [{"t": "identite", "id": j.id, "nom": j.pseudo}])
				_message(autre, "%s se présente à toi." % j.pseudo, "info")
				_message(j, "Tu te présentes.", "info")
				if autre.robot and not j.connus.has(autre.pseudo.to_lower()):
					autre.cerveau["repondre_a"] = j.id   # politesse : le robot se présente en retour
		"veilleur":
			var v := monde.point("veilleur")
			if Vector2(j.pos.x, j.pos.z).distance_to(v) > A.portee_veilleur + 1.0:
				return _refus(j, "Le Veilleur est trop loin.")
			_dialogue_veilleur(j)
		_:
			return _refus(j, "Action inconnue.")
	j.derniere_action = temps
	stats.actions_ok += 1


func _recolter(j: Dictionary, cible: int) -> bool:
	var A: Dictionary = R.actions
	var r: Dictionary = ressources.get(cible, {})
	if r.is_empty():
		_refus(j, "Il n'y a rien à récolter ici.")
		return false
	if r.repousse_a >= 0.0:
		_refus(j, "Il ne reste plus rien ici.")
		return false
	if Vector2(j.pos.x, j.pos.z).distance_to(Vector2(r.x, r.z)) > A.portee_recolte + 0.8:
		_refus(j, "C'est trop loin.")
		return false
	if j.jauges.energie < R.jauges.energie_par_action:
		_refus(j, "Tu es épuisé. Assieds-toi pour reprendre des forces.")
		return false
	var def: Dictionary = Donnees.types_ressources[r.type]
	var force := 1.0
	if def.has("outil"):
		for o in ["Item_Out_HacheFer", "Item_Out_HachePierre"]:
			if j.inventaire.get(o, 0) > 0:
				force = float(Donnees.objets[o].get("force", 2))
				break
	var talent: String = def.get("talent", "")
	var niveau: float = float(j.niveaux.get(talent, 0.0))
	r.coups -= force * Progression.efficacite(niveau)
	j.jauges.energie -= R.jauges.energie_par_action
	_debut_action(j, r.x, r.z)
	_diffuser(j.pos, 60.0, {"t": "coup", "id": cible, "par": j.id, "reste": maxi(ceili(r.coups), 0)})
	if Progression.gagner(j.niveaux, j.talents, talent):
		_message(j, "Tu progresses en %s : te voilà %s." % [Donnees.nom_talent(talent).to_lower(), Progression.titre(j.niveaux[talent]).to_lower()], "info")
	if r.coups <= 0.0:
		r.repousse_a = temps + float(def.repousse)
		var butin := {}
		for objet in def.butin:
			var n := int(def.butin[objet])
			if randf() < niveau / 150.0:
				n += 1
			butin[objet] = n
			donner_a(j.inventaire, objet, n)
		_diffuser_tous({"t": "ressource", "id": cible, "epuisee": true})
		_message(j, "Tu récupères : " + _liste_objets(butin), "info")
		# couper dans le village : on le remarque
		if Vector2(r.x, r.z).distance_to(monde.point("village")) < float(R.village.rayon_protege) and not j.get("pnj", false):
			modifier_reputation(j, float(R.reputation.abattage_village))
			modifier_karma(j, float(R.karma.abattage_village))
			_message(j, "Des villageois te regardent de travers : on ne dépouille pas le village.", "voix")
	return true


func _fabriquer(j: Dictionary, id_recette: String) -> void:
	var rec: Dictionary = Donnees.recettes.get(id_recette, {})
	if rec.is_empty():
		return _refus(j, "Recette inconnue.")
	if rec.has("place") and not j.robot:
		return _refus(j, "Utilise le mode construction (sac > Construire).")
	if rec.has("talent") and not rec.talent in j.talents:
		return _refus(j, "Il te faut le talent « %s » (touche K)." % Donnees.nom_talent(rec.talent))
	if not _a_ingredients(j, rec):
		return _refus(j, "Il te manque : %s." % _liste_objets(rec.ingredients))
	if rec.has("station") and _structure_proche(j.pos, rec.station, R.actions.portee_station) < 0 \
			and not (rec.station == "feu_de_camp" and Vector2(j.pos.x, j.pos.z).distance_to(monde.point("feu_village")) < R.actions.portee_station):
		return _refus(j, "Il faut être près d'un %s." % Donnees.recettes[rec.station].nom.to_lower())
	if rec.has("place"):
		# robots de test : pose devant eux
		var pose := Vector2(j.pos.x, j.pos.z) + Vector2(sin(j.angle), cos(j.angle)) * 3.5
		_construire(j, id_recette, pose.x, pose.y, j.angle)
		return
	_consommer(j, rec)
	for objet in rec.produit:
		donner_a(j.inventaire, objet, int(rec.produit[objet]))
	_gagner(j, rec.get("xp", ""))
	_message(j, "Tu as fabriqué : %s." % rec.nom.to_lower(), "info")
	_debut_action(j, j.pos.x, j.pos.z)


func _a_ingredients(j: Dictionary, rec: Dictionary) -> bool:
	for objet in rec.ingredients:
		if j.inventaire.get(objet, 0) < int(rec.ingredients[objet]):
			return false
	return true


func _consommer(j: Dictionary, rec: Dictionary) -> void:
	for objet in rec.ingredients:
		retirer_de(j.inventaire, objet, int(rec.ingredients[objet]))


func _gagner(j: Dictionary, talent: String) -> void:
	if talent != "" and Progression.gagner(j.niveaux, j.talents, talent, 3.0):
		_message(j, "Tu progresses en %s : te voilà %s." % [Donnees.nom_talent(talent).to_lower(), Progression.titre(j.niveaux[talent]).to_lower()], "info")


func _construire(j: Dictionary, id_recette: String, x: float, z: float, angle: float) -> void:
	var rec: Dictionary = Donnees.recettes.get(id_recette, {})
	if not rec.has("place"):
		return _refus(j, "Ceci ne se construit pas.")
	if rec.has("talent") and not rec.talent in j.talents:
		return _refus(j, "Il te faut le talent « %s » (touche K)." % Donnees.nom_talent(rec.talent))
	if not _a_ingredients(j, rec):
		return _refus(j, "Il te manque : %s." % _liste_objets(rec.ingredients))
	var raison := Regles.refus_pose(monde, structures.values(), func(id): return ressources[id].repousse_a < 0.0, j.pos, id_recette, x, z)
	if raison != "":
		return _refus(j, raison)
	_consommer(j, rec)
	var s := {"id": prochaine_structure, "type": rec.place, "x": x, "z": z, "angle": angle, "par": j.pseudo, "proprio": j.cle}
	if rec.place == "reserve":
		s.contenu = {}
	structures[prochaine_structure] = s
	prochaine_structure += 1
	_diffuser_tous({"t": "structure", "s": _structure_publique(s)})
	_gagner(j, rec.get("xp", ""))
	_debut_action(j, x, z)
	journal.emit("%s construit : %s" % [j.pseudo, rec.place])
	_message(j, "Construction terminée : %s." % rec.nom.to_lower(), "info")


func _dialogue_veilleur(j: Dictionary) -> void:
	if not j.veilleur:
		j.veilleur = true
		donner_a(j.inventaire, "Item_Vet_TuniqueVeilleur", 1)
		j.bourse += int(R.monnaie.don_veilleur)
		reseau.vers(j.id, "s_evenement", [{"t": "dialogue", "qui": "Le Veilleur", "lignes": [
			"Te voilà enfin réveillé. N'aie pas peur : ceux qui arrivent ici ont tous traversé la même nuit.",
			"Tu as tout oublié, ton nom de jadis comme le reste. C'est le prix du passage.",
			"Prends cette tunique et ces quelques pièces. Ce village t'accueillera le temps d'apprendre.",
			"Bois à la rivière, cueille les baies, ramasse du bois et de la pierre. Un feu, puis un abri : c'est ainsi qu'on commence.",
			"Tes talents sont à toi : choisis ce que tu veux devenir (touche K). Aldebert, l'intendant, paie ceux qui aident le village.",
			"Et quand tu croiseras quelqu'un… présente-toi. Ici, un nom se donne, il ne se devine pas.",
		]}])
	else:
		reseau.vers(j.id, "s_evenement", [{"t": "dialogue", "qui": "Le Veilleur", "lignes": [
			["Les voix oubliées veillent sur toi.", "La rivière ne ment jamais : suis-la si tu te perds.",
			"Le feu protège de la nuit. Pas de tout le reste.", "On te regarde, au village. Ce que tu fais compte.",
			"%s, dit-on de toi. Et ton âme… %s." % [Donnees.titre_seuil(R.reputation.titres, j.reputation), Donnees.titre_seuil(R.karma.titres, j.karma).to_lower()]][randi() % 5]]}])


# ================================================================ actions étendues (plusieurs paramètres)
func _action_ext(j: Dictionary, type: String, a: Array) -> void:
	var A: Dictionary = R.actions
	var erreur := ""
	match type:
		"construire":
			if temps - j.derniere_action < A.delai_entre_actions:
				return
			if not _args(a, [TYPE_INT, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT]):
				return
			_construire(j, _recette_par_index(a[0]), a[1], a[2], a[3])
			j.derniere_action = temps
			return
		"debloquer":
			if not _args(a, [TYPE_STRING]):
				return
			erreur = Progression.refus_deblocage(j.talents, j.points, a[0])
			if erreur == "":
				j.points -= int(Donnees.talents[a[0]].cout)
				j.talents.append(a[0])
				_message(j, "Talent acquis : %s." % Donnees.nom_talent(a[0]), "info")
		"parler":
			if not _args(a, [TYPE_STRING]):
				return
			var qui: String = a[0]
			if not qui in ["marchande", "intendant"]:
				return
			if Vector2(j.pos.x, j.pos.z).distance_to(monde.point(qui)) > A.portee_veilleur + 1.0:
				erreur = "C'est trop loin."
			else:
				village.parler(j, qui)
		"commerce":
			if Vector2(j.pos.x, j.pos.z).distance_to(monde.point("marchande")) > A.portee_veilleur + 1.5:
				erreur = "Berthe est trop loin."
			else:
				reseau.vers(j.id, "s_evenement", [village.catalogue(j)])
		"acheter", "vendre":
			if not _args(a, [TYPE_INT, TYPE_INT]):
				return
			var objet := _objet_par_index(a[0])
			var qte := clampi(a[1], 1, 99)
			if Vector2(j.pos.x, j.pos.z).distance_to(monde.point("marchande")) > A.portee_veilleur + 1.5:
				erreur = "Berthe est trop loin."
			else:
				erreur = village.acheter(j, objet, qte) if type == "acheter" else village.vendre(j, objet, qte)
				if erreur == "":
					reseau.vers(j.id, "s_evenement", [village.catalogue(j)])
		"livrer":
			if not _args(a, [TYPE_INT]):
				return
			if Vector2(j.pos.x, j.pos.z).distance_to(monde.point("intendant")) > A.portee_veilleur + 1.5:
				erreur = "Aldebert est trop loin."
			else:
				erreur = village.livrer(j, a[0])
		"ouvrir_reserve", "deposer", "retirer":
			if a.is_empty() or typeof(a[0]) != TYPE_INT:
				return
			var s: Dictionary = structures.get(a[0], {})
			if s.is_empty() or s.type != "reserve":
				erreur = "Ce n'est pas une réserve."
			elif Vector2(j.pos.x, j.pos.z).distance_to(Vector2(s.x, s.z)) > A.portee_station + 0.5:
				erreur = "La réserve est trop loin."
			elif type == "ouvrir_reserve":
				reseau.vers(j.id, "s_evenement", [{"t": "reserve", "id": s.id, "contenu": s.contenu, "proprio": s.par, "a_moi": s.proprio == j.cle}])
			else:
				if not _args(a, [TYPE_INT, TYPE_INT, TYPE_INT]):
					return
				erreur = _transferer_reserve(j, s, type == "deposer", _objet_par_index(a[1]), clampi(a[2], 1, 999))
		"donner":
			if not _args(a, [TYPE_INT, TYPE_INT, TYPE_INT]):
				return
			erreur = _donner_a_joueur(j, a[0], _objet_par_index(a[1]), clampi(a[2], 1, 999))
		"recruter", "renvoyer":
			if not _args(a, [TYPE_INT]):
				return
			var v: Dictionary = joueurs.get(a[0], {})
			if not v.get("pnj", false) or j.pos.distance_to(v.pos) > A.portee_presentation:
				erreur = "Cette personne est trop loin."
			else:
				erreur = village.recruter(j, v) if type == "recruter" else village.renvoyer(j, v)
		"metier":
			if not _args(a, [TYPE_INT, TYPE_STRING]):
				return
			var v: Dictionary = joueurs.get(a[0], {})
			if not v.get("pnj", false) or j.pos.distance_to(v.pos) > A.portee_presentation:
				erreur = "Cette personne est trop loin."
			else:
				erreur = village.changer_metier(j, v, a[1])
		_:
			erreur = "Action inconnue."
	if erreur != "":
		_refus(j, erreur)
	else:
		stats.actions_ok += 1


## Vérifie le nombre et le type des paramètres reçus du réseau (un client peut envoyer n'importe quoi).
static func _args(a: Array, types: Array) -> bool:
	if a.size() != types.size():
		return false
	for i in types.size():
		if types[i] == TYPE_FLOAT and typeof(a[i]) == TYPE_INT:
			a[i] = float(a[i])
		if typeof(a[i]) != types[i]:
			return false
		if types[i] == TYPE_FLOAT and (is_nan(a[i]) or is_inf(a[i])):
			return false
	return true


func _transferer_reserve(j: Dictionary, s: Dictionary, deposer: bool, objet: String, qte: int) -> String:
	if objet == "":
		return "Objet inconnu."
	var source: Dictionary = j.inventaire if deposer else s.contenu
	var dest: Dictionary = s.contenu if deposer else j.inventaire
	qte = mini(qte, int(source.get(objet, 0)))
	if qte <= 0:
		return "Il n'y en a pas."
	retirer_de(source, objet, qte)
	donner_a(dest, objet, qte)
	if not deposer and s.proprio != j.cle:
		# se servir chez les autres : c'est possible… et ça se sait
		modifier_karma(j, float(R.karma.vol))
		modifier_reputation(j, float(R.reputation.vol))
		var proprio := joueur_par_cle(s.proprio)
		if not proprio.is_empty():
			_message(proprio, "%s a pris %d %s dans ta réserve !" % [_nom_vu_par(proprio, j), qte, Donnees.nom_objet(objet).to_lower()], "voix")
		_message(j, "Tu te sers dans la réserve de %s. Ta conscience pèse un peu plus lourd." % s.par, "voix")
		journal.emit("vol : %s chez %s (%d %s)" % [j.pseudo, s.par, qte, objet])
	signaler_reserve(s)
	reseau.vers(j.id, "s_evenement", [{"t": "reserve", "id": s.id, "contenu": s.contenu, "proprio": s.par, "a_moi": s.proprio == j.cle}])
	return ""


func _donner_a_joueur(j: Dictionary, cible: int, objet: String, qte: int) -> String:
	var autre: Dictionary = joueurs.get(cible, {})
	if autre.is_empty() or autre.get("pnj", false) or j.pos.distance_to(autre.pos) > 3.5:
		return "Personne n'est assez près pour recevoir."
	if objet == "" or int(j.inventaire.get(objet, 0)) < qte:
		return "Tu n'en as pas assez."
	retirer_de(j.inventaire, objet, qte)
	donner_a(autre.inventaire, objet, qte)
	var cle := "%s>%s" % [j.cle, autre.cle]
	if temps - float(_dons.get(cle, -1e9)) > 120.0:
		_dons[cle] = temps
		modifier_karma(j, float(R.karma.don))
	_message(autre, "%s te donne %d %s." % [_nom_vu_par(autre, j), qte, Donnees.nom_objet(objet).to_lower()], "info")
	_message(j, "Tu donnes %d %s." % [qte, Donnees.nom_objet(objet).to_lower()], "info")
	return ""


# ================================================================ outils communs
func _debut_action(j: Dictionary, x: float, z: float) -> void:
	j.etat = "action"
	j.assis = false
	if Vector2(x - j.pos.x, z - j.pos.z).length() > 0.1:
		j.angle = atan2(x - j.pos.x, z - j.pos.z)


func _refus(j: Dictionary, raison: String) -> void:
	stats.refus += 1
	if raison != "" and not j.robot:
		reseau.vers(j.id, "s_evenement", [{"t": "refus", "texte": raison}])
	if j.robot:
		j.cerveau["refus"] = raison


func donner_a(d: Dictionary, objet: String, n: int) -> void:
	d[objet] = int(d.get(objet, 0)) + n


func retirer_de(d: Dictionary, objet: String, n: int) -> void:
	var reste := int(d.get(objet, 0)) - n
	if reste <= 0:
		d.erase(objet)
	else:
		d[objet] = reste


func modifier_reputation(j: Dictionary, delta: float) -> void:
	var avant := Donnees.titre_seuil(R.reputation.titres, j.reputation)
	j.reputation = clampf(float(j.reputation) + delta, -100.0, 100.0)
	var apres := Donnees.titre_seuil(R.reputation.titres, j.reputation)
	if apres != avant:
		_message(j, "Au village, on te considère désormais comme : %s." % apres.to_lower(), "voix")


func modifier_reputation_cle(cle: String, delta: float) -> void:
	var j := joueur_par_cle(cle)
	if not j.is_empty():
		modifier_reputation(j, delta)
	elif _sauvegardes.has(cle):
		_sauvegardes[cle].reputation = clampf(float(_sauvegardes[cle].get("reputation", 0.0)) + delta, -100.0, 100.0)


func modifier_karma(j: Dictionary, delta: float) -> void:
	j.karma = clampf(float(j.karma) + delta, -100.0, 100.0)


func reserves_de(cle: String) -> Array:
	return structures.values().filter(func(s): return s.type == "reserve" and s.get("proprio", "") == cle)


func reserve_proche_de(cle: String, pos: Vector3) -> Dictionary:
	var meilleur := {}
	var d := INF
	for s in reserves_de(cle):
		var e := Vector2(pos.x, pos.z).distance_to(Vector2(s.x, s.z))
		if e < d:
			d = e
			meilleur = s
	return meilleur


func structure_proche_de(pos: Vector3, type: String, rayon: float) -> Dictionary:
	var id := _structure_proche(pos, type, rayon)
	return structures.get(id, {})


## Prévient le propriétaire (s'il est là) que le contenu de sa réserve a changé.
func signaler_reserve(s: Dictionary) -> void:
	var p := joueur_par_cle(s.get("proprio", ""))
	if not p.is_empty() and not p.robot:
		reseau.vers(p.id, "s_evenement", [{"t": "reserve_maj", "id": s.id, "contenu": s.contenu}])


func _liste_objets(d: Dictionary) -> String:
	var parts := []
	for o in d:
		parts.append("%d %s" % [int(d[o]), Donnees.nom_objet(o).to_lower()])
	return ", ".join(parts)


## Les objets et recettes sont désignés par leur rang dans le fichier de données (un entier transite mieux).
static func _objet_par_index(i: int) -> String:
	var cles := Donnees.objets.keys()
	return cles[i] if i >= 0 and i < cles.size() else ""


static func _recette_par_index(i: int) -> String:
	var cles := Donnees.recettes.keys()
	return cles[i] if i >= 0 and i < cles.size() else ""


func _structure_proche(pos: Vector3, type: String, rayon: float, toutes := false) -> int:
	for s in structures.values():
		if (toutes or s.type == type) and Vector2(pos.x, pos.z).distance_to(Vector2(s.x, s.z)) <= rayon:
			return s.id
	return -1


func _repousses() -> void:
	for id in ressources:
		var r: Dictionary = ressources[id]
		if r.repousse_a >= 0.0 and temps >= r.repousse_a:
			r.repousse_a = -1.0
			r.coups = float(_coups_max(r.type))
			_diffuser_tous({"t": "ressource", "id": id, "epuisee": false})


# ================================================================ chat de proximité
const MODES_CHAT := ["chuchoter", "dire", "crier", "emote", "hrp"]


func _chat(j: Dictionary, mode: String, texte: String) -> void:
	texte = texte.strip_edges().replace("[", "(").replace("]", ")").left(int(R.chat.longueur_max))
	if texte == "" or not mode in MODES_CHAT:
		return
	stats.chats += 1
	var global := mode == "hrp"
	var portee: float = 1e9 if global else float(R.chat[mode])
	var vu: float = float(R.chat.chuchotement_visible) if mode == "chuchoter" else 0.0
	for autre in joueurs.values():
		var d: float = j.pos.distance_to(autre.pos)
		if autre.robot:
			if autre.id != j.id and d <= portee:
				autre.cerveau["entendu"] = [j.id, texte]
			continue
		if d <= portee:
			var nom: String = j.pseudo if global else _nom_vu_par(autre, j)
			reseau.vers(autre.id, "s_evenement", [{"t": "chat", "de": j.id, "nom": nom, "mode": mode, "texte": texte}])
		elif d <= vu:
			# on voit les lèvres bouger, sans entendre : de la matière pour le RP (et la méfiance)
			reseau.vers(autre.id, "s_evenement", [{"t": "chat", "de": j.id, "nom": _nom_vu_par(autre, j), "mode": "chuchotement_vu", "texte": ""}])


func _message(j: Dictionary, texte: String, genre: String) -> void:
	if not j.robot:
		reseau.vers(j.id, "s_evenement", [{"t": "message", "texte": texte, "genre": genre}])


func _diffuser(pos: Vector3, rayon: float, ev: Dictionary) -> void:
	for autre in joueurs.values():
		if not autre.robot and autre.pos.distance_to(pos) <= rayon:
			reseau.vers(autre.id, "s_evenement", [ev])


func _diffuser_tous(ev: Dictionary) -> void:
	for autre in joueurs.values():
		if not autre.robot:
			reseau.vers(autre.id, "s_evenement", [ev])


# ================================================================ envois
func _envoyer_instantanes() -> void:
	var vis2: float = R.distance_visibilite * R.distance_visibilite
	for o in joueurs.values():
		if o.robot:
			continue
		# Un float32 ne garde que 24 bits exacts : les identifiants réseau (jusqu'à 32 bits) et le numéro
		# d'entrée acquitté sont donc coupés en deux moitiés de 16 bits, chacune exacte.
		var ack: int = maxi(o.dernier_seq, 0)
		var data := PackedFloat32Array([temps, ack >> 16, ack & 0xFFFF, o.pos.x, o.pos.y, o.pos.z, o.jauges.endurance, ETATS[o.etat]])
		for p in joueurs.values():
			if p.id != o.id and o.pos.distance_squared_to(p.pos) < vis2:
				data.append_array([p.id >> 16, p.id & 0xFFFF, p.pos.x, p.pos.z, p.angle, ETATS[p.etat]])
		stats.octets_instantanes += data.size() * 4
		reseau.vers(o.id, "s_instantane", [data])


func _envoyer_perso(j: Dictionary) -> void:
	if j.robot:
		return
	var J: Dictionary = j.jauges
	var mes_villageois := []
	for v in village.villageois_de(j.cle):
		mes_villageois.append({"id": v.id, "nom": v.pseudo, "metier": v.vill.metier, "humeur": int(v.vill.humeur)})
	var etat := {"vie": snappedf(J.vie, 0.1), "faim": snappedf(J.faim, 0.1), "soif": snappedf(J.soif, 0.1),
		"energie": snappedf(J.energie, 0.1), "inventaire": j.inventaire, "assis": j.assis,
		"bourse": j.bourse, "karma": snappedf(j.karma, 0.1), "reputation": snappedf(j.reputation, 0.1),
		"talents": j.talents, "niveaux": j.niveaux, "points": j.points, "villageois": mes_villageois}
	var cle := str(etat)
	if cle != j._perso_envoye:
		j._perso_envoye = cle
		reseau.vers(j.id, "s_perso", [etat])


# ================================================================ sauvegarde
func _memoriser(j: Dictionary) -> void:
	if j.robot:
		return
	_sauvegardes[j.cle] = {"x": j.pos.x, "z": j.pos.z, "jauges": j.jauges, "inventaire": j.inventaire,
		"connus": j.connus, "veilleur": j.veilleur, "bourse": j.bourse, "karma": j.karma, "reputation": j.reputation,
		"talents": j.talents, "niveaux": j.niveaux, "points": j.points, "temps_jeu": j.temps_jeu}


func sauvegarder() -> void:
	if chemin_sauvegarde == "":
		return
	for j in joueurs.values():
		_memoriser(j)
	var res := {}
	for id in ressources:
		var r: Dictionary = ressources[id]
		if r.repousse_a >= 0.0 or r.coups < _coups_max(r.type):
			res[str(id)] = [r.coups, r.repousse_a]
	var data := {"version": 2, "temps": temps, "ressources": res, "structures": structures.values(),
		"joueurs": _sauvegardes, "village": village.exporter()}
	var f := FileAccess.open(chemin_sauvegarde, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func _charger() -> void:
	if chemin_sauvegarde == "" or not FileAccess.file_exists(chemin_sauvegarde):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(chemin_sauvegarde))
	if typeof(data) != TYPE_DICTIONARY:
		return
	temps = float(data.get("temps", 0.0))
	for k in data.get("ressources", {}):
		var id := int(k)
		if ressources.has(id):
			ressources[id].coups = float(data.ressources[k][0])
			ressources[id].repousse_a = float(data.ressources[k][1])
	for s in data.get("structures", []):
		s.id = int(s.id)
		if not s.has("proprio"):
			s.proprio = str(s.get("par", "")).to_lower()
		if s.type == "reserve" and not s.has("contenu"):
			s.contenu = {}
		structures[s.id] = s
		prochaine_structure = max(prochaine_structure, s.id + 1)
	_sauvegardes = data.get("joueurs", {})
	village.importer(data.get("village", {}))
	journal.emit("monde rechargé : %d structures, %d personnages connus" % [structures.size(), _sauvegardes.size()])


# ================================================================ robots (joueurs simulés) et villageois
## Interface commune lue par CerveauRobot (le client robot en réseau fournit la même).
func vue_moi(id: int) -> Dictionary:
	return joueurs[id]


func vue_ressources_proches(pos: Vector3, types: Array, rayon: float) -> Array:
	var res := []
	var c0 := Vector2i(int(pos.x - rayon) >> 4, int(pos.z - rayon) >> 4)
	var c1 := Vector2i(int(pos.x + rayon) >> 4, int(pos.z + rayon) >> 4)
	for cx in range(c0.x, c1.x + 1):
		for cz in range(c0.y, c1.y + 1):
			for id in _grille.get(Vector2i(cx, cz), []):
				var r: Dictionary = ressources[id]
				if r.repousse_a < 0.0 and r.type in types:
					var d := Vector2(pos.x, pos.z).distance_to(Vector2(r.x, r.z))
					if d <= rayon:
						res.append([d, id, r.x, r.z])
	res.sort_custom(func(a, b): return a[0] < b[0])
	return res


func vue_joueurs_proches(id: int, rayon: float) -> Array:
	var moi: Dictionary = joueurs[id]
	var res := []
	for p in joueurs.values():
		if p.id != id and not p.get("pnj", false) and moi.pos.distance_to(p.pos) <= rayon:
			res.append([p.id, p.pos, moi.connus.has(p.pseudo.to_lower())])
	return res


func vue_points_eau() -> Array[Vector2]:
	return _points_eau


func vue_structure_proche(pos: Vector3, type: String, rayon: float) -> int:
	return _structure_proche(pos, type, rayon)


func _penser_robot(j: Dictionary) -> void:
	var dec := CerveauRobot.decider(self, j.id, j.cerveau, temps)
	_appliquer_decision(j, dec)


func _penser_villageois(j: Dictionary) -> void:
	_appliquer_decision(j, village.penser(j))


func _appliquer_decision(j: Dictionary, dec: Dictionary) -> void:
	j.entrees.append([j.dernier_seq + 1 + j.entrees.size(), dec.dir, dec.course])
	if dec.has("action"):
		_action(j, dec.action[0], dec.action[1])
	if dec.has("chat"):
		_chat(j, dec.chat[0], dec.chat[1])
