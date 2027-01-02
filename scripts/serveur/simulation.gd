class_name Simulation
extends Node
## Le monde tel que le serveur le connaît. Il fait autorité : déplacements, jauges, inventaires, récolte,
## fabrication, construction, talents, bourse, karma, réputation, villageois, chat de proximité.
## Les clients n'envoient que des intentions. Tourne dans un serveur dédié (sans affichage) ou dans le jeu (mode local).

signal journal(texte: String)

## États animés et gestes de travail : scripts/commun/gestes.gd (Gestes).
const HANCHES_AU_LIT := 0.3       # m : place des hanches sur un lit de 2 m, vers les pieds
const DUREE_RELEVER := 0.9        # s : on passe par la position assise avant de s'allonger, et avant de se relever
## Émotes : [état animé, durée en secondes (0 = jusqu'au prochain pas), texte RP affiché aux voisins]
const EMOTES := {
	"saluer": ["salue", 2.5, "salue."], "incliner": ["incline", 2.2, "s'incline."],
	"agenouiller": ["agenouille", 0.0, "pose un genou à terre."], "allonger": ["allonge", 0.0, "s'allonge."],
	"bras_croises": ["bras_croises", 0.0, "croise les bras."], "montrer": ["montre", 3.0, "montre quelque chose du doigt."],
	"danser": ["danse", 0.0, "se met à danser."], "a_genoux": ["a_genoux", 0.0, "s'agenouille."],
	"mains_jointes": ["mains_jointes", 0.0, "joint les mains."],
}
const NOMS_ROBOTS := ["Aubin", "Bérengère", "Clotaire", "Douce", "Enguerrand", "Firmine", "Gautier", "Hersende",
	"Isembard", "Jehanne", "Landry", "Mahaut", "Odon", "Pétronille", "Raoul", "Sibylle"]

var R: Dictionary
var monde: Monde
var reseau: Node
var village: Village
var artisanat: Artisanat      # palier 2 : qualité, usure, réparation, maîtres, postes publics
var agriculture: Agriculture  # palier 2 : champs, cultures, péremption
var meteo: Meteo              # palier 5 : météo et température
var vie: Vie                  # palier 5 : âge
var factions: Factions        # palier 4 : réputation par faction
var foi: Foi                  # palier 4 : autel, prière, offrandes, bénédictions
var admin: AdminMJ            # palier 3 : mode MJ (/mj)
var chantiers: Chantiers      # construction phase A : chantiers, ouvriers, étages
var gardes: Gardes            # capitale : gardes de la porte, du chemin de ronde et des rues
var faune: Faune              # animaux, créatures, bandits
var courrier: Courrier        # lettres et boîtes aux lettres
var charge: Charge            # poids d'inventaire, ballots, brouettes et charrettes (lot 5)
var eau: Eau                  # nager, ramer, pêcher, sauter et tomber (lot 6)
var chasse: Chasse            # arc, flèches et pièges (lot 6)
var elevage: Elevage          # bêtes de ferme, enclos, montures et attelages (lot 7)
var corps: Depouilles         # corps à dépecer, fouiller, enterrer (29/12)
var boites: Boites
var art: Art                  # tableaux, tapis, bas-reliefs, et ce qui s'accroche au mur (lot 7 du 29/12)
var portes: Portes            # portes, serrures, clés, enseignes (29/12)
var couture: Couture          # vêtements sur mesure, motifs des joueurs (1er janvier)
var crochetage: Crochetage    # crocheter portes et coffres, bruit, gardes (1er janvier)
var lumieres: Lumieres        # torches, lanternes, foyers (29/12)
var allure: Allure            # apparence composée : tenue portée, corpulence, âge, barbière (lot 4)
var prevot: Prevot            # parcelles, ventes, impôts, registre, usages des bâtiments (lot 8)
var batiments := Batiments.new()   # murs et planchers bâtis (collisions, hauteurs, étages)
var calendrier_debut: float: get = _lire_debut, set = _ecrire_debut   # palier 5 : date réelle (unix) de la création du monde = printemps de l'an 1
var decalage_jours: float: get = _lire_decalage, set = _ecrire_decalage     # palier 5 : avance du calendrier donnée par un MJ (/mj saison)
var unix_force := -1.0        # tests : date réelle imposée
var voyage: Voyage            # les passages vers les autres cartes (01/01)
## Plusieurs cartes, une Simulation chacune : la principale compte le temps, garde les personnages et numérote les objets pour toutes.
var carte := "val"
var maitre: Simulation = null
var secondaires: Array = []
var _climat_cle := ""
var joueurs := {}          # id -> Dictionary (joueurs, robots et villageois)
var ressources := {}       # id -> {type, x, z, coups, repousse_a}
var structures := {}       # id -> {id, type, x, z, angle, par, proprio, contenu?}
var prochaine_structure := 1
var temps: float: get = _lire_temps, set = _ecrire_temps
var _commun := {"temps": 0.0, "debut": 0.0, "decalage": 0.0, "uid": 1}
var chemin_sauvegarde := ""
var vue_imposee := "fp"   # vue à la première personne imposée aux joueurs (décision du 28/12) ; "" avec --vue-libre (le MJ garde la 3e personne)
var cle_nakama := ""       # si renseignée : seuls les joueurs avec un jeton de compte Nakama valide entrent
var stats := {"joueurs_max": 0, "actions_ok": 0, "refus": 0, "entrees_ignorees": 0, "chats": 0, "octets_instantanes": 0, "ticks": 0}
var _grille := {}          # Vector2i(case de 16 m) -> [ids de ressources]
var _acc := 0.0
var _tick := 0
var _sauvegardes := {}     # clé de personnage -> données de joueur déconnecté
var _points_eau: Array[Vector2] = []
var _prochain_robot := 1000
var _dons := {}            # "a>b" -> temps du dernier don (karma : pas de farm)
var prochain_uid: int: get = _lire_uid, set = _ecrire_uid      # numéro du prochain exemplaire d'objet unique (outil, vêtement, meuble)
var pluie_du_jour := false # a-t-il plu depuis le dernier matin ? (arrose les champs ; palier 5 : météo)


func _lire_temps() -> float: return _commun.temps
func _ecrire_temps(v: float) -> void: _commun.temps = v
func _lire_debut() -> float: return _commun.debut
func _ecrire_debut(v: float) -> void: _commun.debut = v
func _lire_decalage() -> float: return _commun.decalage
func _ecrire_decalage(v: float) -> void: _commun.decalage = v
func _lire_uid() -> int: return _commun.uid
func _ecrire_uid(v: int) -> void: _commun.uid = v


## Toutes les cartes qui vivent ensemble, la principale d'abord.
func mondes() -> Array:
	var m: Simulation = maitre if maitre else self
	return [m] + m.secondaires


func _init(p_reseau: Node, p_chemin_sauvegarde := "", p_maitre: Simulation = null) -> void:
	reseau = p_reseau
	carte = Donnees.carte_active
	maitre = p_maitre
	if maitre:
		_commun = maitre._commun
		_sauvegardes = maitre._sauvegardes
		cle_nakama = maitre.cle_nakama
		vue_imposee = maitre.vue_imposee
		maitre.secondaires.append(self)
	R = Donnees.regles
	monde = Donnees.monde
	chemin_sauvegarde = p_chemin_sauvegarde
	for r in monde.ressources + monde.menues:
		var id := int(r[0])
		ressources[id] = {"type": r[1], "x": float(r[2]), "z": float(r[3]), "coups": float(_coups_max(r[1])), "repousse_a": -1.0, "etage": int(r[6]) if r.size() > 6 else 0}
		var c := Vector2i(int(r[2]) >> 4, int(r[3]) >> 4)
		if not _grille.has(c):
			_grille[c] = []
		_grille[c].append(id)
	_points_eau = monde.points_eau()
	if maitre == null:
		calendrier_debut = unix_now()
	meteo = Meteo.new(self)
	vie = Vie.new(self)
	factions = Factions.new(self)
	foi = Foi.new(self)
	admin = AdminMJ.new(self)
	village = Village.new(self)
	village.creer_villageois()
	artisanat = Artisanat.new(self)
	agriculture = Agriculture.new(self)
	chantiers = Chantiers.new(self)
	gardes = Gardes.new(self)
	faune = Faune.new(self)
	courrier = Courrier.new(self)
	charge = Charge.new(self)
	eau = Eau.new(self)
	chasse = Chasse.new(self)
	elevage = Elevage.new(self)
	allure = Allure.new(self)
	corps = Depouilles.new(self)
	lumieres = Lumieres.new(self)
	portes = Portes.new(self)
	crochetage = Crochetage.new(self)
	couture = Couture.new(self)
	boites = Boites.new(self)
	art = Art.new(self)
	prevot = Prevot.new(self)
	voyage = Voyage.new(self)
	if maitre:
		admin.roles = maitre.admin.roles
		admin.role_pour_tous = maitre.admin.role_pour_tous
	_charger()
	# capitale : enceinte (murs, chemin de ronde, porte) et bâtiments de la ville (jamais sauvegardés)
	Capitale.installer(batiments, monde)
	batiments.obstacles = Obstacles.new(monde, ressource_presente)
	for s in Capitale.batiments_ville(monde):
		structures[int(s.id)] = s
	prevot.demarrer()
	boites.installer()
	for s in structures.values():
		portes.convertir(s)
	batiments.reconstruire(structures)


## Une ressource (arbre, rocher, buisson) est-elle là (pas abattue) ? Pour les règles de pose.
func ressource_presente(id: int) -> bool:
	return ressources.has(id) and float(ressources[id].repousse_a) < 0.0


func _coups_max(type: String) -> int:
	return int(Donnees.types_ressources[type].coups)


## Les bêtes sauvages loin de tout joueur ne bougent plus : personne ne les voit, et la carte en compte plus de cent.
func _endormir() -> void:
	var loin := float(R.get("bete_dort_a", 130.0))
	var gens := joueurs.values().filter(func(j): return not j.get("pnj", false)).map(func(j): return Vector2(j.pos.x, j.pos.z))
	for v in joueurs.values():
		if v.has("bete"):
			var ici := Vector2(v.pos.x, v.pos.z)
			v.dort_loin = not v.bete.get("raid", false) and not gens.any(func(q): return absf(q.x - ici.x) < loin and absf(q.y - ici.y) < loin)


## Une grotte où l'on entre s'inscrit pour toujours sur sa carte.
func _decouvertes() -> void:
	for j in joueurs.values():
		if int(j.get("etage", 0)) >= 0 or j.get("pnj", false) or j.robot:
			continue
		var g := Grottes.ici(Vector2(j.pos.x, j.pos.z))
		if g.is_empty() or g.nom in j.get("grottes", []):
			continue
		if not j.has("grottes"):
			j.grottes = []
		j.grottes.append(g.nom)
		_message(j, "Tu découvres : %s. Elle figure désormais sur ta carte." % g.nom, "voix")


# ================================================================ boucle
func _process(delta: float) -> void:
	Donnees.activer(carte)
	_avancer(delta)
	Donnees.activer(Donnees.carte_au_repos)


func _avancer(delta: float) -> void:
	_acc += delta
	var n := 0
	while _acc >= Regles.PAS and n < 5:
		_acc -= Regles.PAS
		tick()
		n += 1
	if n == 5:
		_acc = 0.0   # serveur en retard : on ne rattrape pas indéfiniment


func tick() -> void:
	if maitre == null:
		temps += Regles.PAS
	_tick += 1
	stats.ticks = _tick
	if _tick % 20 == 1:
		_endormir()
	for j in joueurs.values():
		if j.get("dort_loin", false):
			continue
		if j.get("pnj", false):
			_penser_villageois(j)
		elif j.robot:
			_penser_robot(j)
		_appliquer_entrees(j)
		_jauges(j, Regles.PAS)
		if not j.robot:
			_points_talent(j)
	eau.chaque_tick()
	voyage.partir()
	if _tick % 20 == 0:
		_repousses()
		village.chaque_seconde()
		faune.chaque_seconde()
		_feux()
		_decouvertes()
		courrier.chaque_seconde()
		prevot.chaque_seconde()
		charge.chaque_seconde()
		chasse.chaque_seconde()
		elevage.chaque_seconde()
		corps.chaque_seconde()
		lumieres.chaque_seconde()
		portes.chaque_seconde()
		crochetage.chaque_seconde()
		_climat_seconde()
	if _tick % int(R.tick_serveur / R.instantanes_par_seconde) == 0:
		_envoyer_instantanes()
	if _tick % 10 == 0:
		for j in joueurs.values():
			_envoyer_perso(j)
	if chemin_sauvegarde != "" and maitre == null and _tick % int(R.sauvegarde_toutes_les * R.tick_serveur) == 0:
		sauvegarder()


# ================================================================ joueurs
func commande(id: int, type: String, args: Array) -> void:
	Donnees.activer(carte)
	_commande(id, type, args)
	Donnees.activer(Donnees.carte_au_repos)


func _commande(id: int, type: String, args: Array) -> void:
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
			ajouter_joueur(id, str(infos.get("usn", "")), str(args[1]), false, str(infos.uid), _options(args))
		else:
			ajouter_joueur(id, str(args[0]), str(args[1]), false, "", _options(args))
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
		"gestes":
			if typeof(args[0]) == TYPE_PACKED_BYTE_ARRAY and args[0].size() <= 720:
				crochetage.gestes(joueurs[id], args[0])


func nouveau_personnage(id: int, pseudo: String, skin: String, robot: bool, cle: String, depart: Vector2) -> Dictionary:
	skin = Apparence.habiller(skin, pseudo)
	return {
		"id": id, "pseudo": pseudo, "skin": skin, "robot": robot, "cle": cle, "pnj": false, "etage": 0,
		"pos": monde.position_3d(depart.x, depart.y), "angle": 0.0, "etat": "repos",
		"entrees": [], "dernier_seq": -1, "credit": 4.0, "derniere_action": -10.0, "assis": false,
		"jauges": {"vie": 100.0, "faim": 80.0, "soif": 70.0, "energie": 90.0, "endurance": 100.0},
		"inventaire": {}, "connus": {}, "veilleur": false, "cerveau": {}, "_perso_envoye": "",
		"bourse": 0, "karma": 0.0, "reputation": 0.0, "talents": [], "niveaux": {},
		"points": int(R.talents.points_depart), "temps_jeu": 0.0,
		"equipement": {}, "emote": "", "emote_fin": 0.0, "quetes": {},
		"reputations": {}, "foi": {"voie": "", "ferveur": 0, "derniere_priere": -1}, "benedictions": {}, "avertissements": {},
		"temps_actif": 0.0, "derniere_activite": temps,
	}


static func _options(args: Array) -> Dictionary:
	return args[2] if args.size() > 2 and typeof(args[2]) == TYPE_DICTIONARY else {}


## `arrive` : il vient d'une autre carte, ou sa carte est prête (Reseau) ; sinon, s'il en faut une autre, Reseau l'y envoie.
func ajouter_joueur(id: int, pseudo: String, skin: String, robot := false, compte := "", options := {}, arrive := false) -> void:
	Donnees.activer(carte)
	_ajouter_joueur(id, pseudo, skin, robot, compte, options, arrive)
	Donnees.activer(Donnees.carte_au_repos)


func _ajouter_joueur(id: int, pseudo: String, skin: String, robot: bool, compte: String, options: Dictionary, arrive: bool) -> void:
	pseudo = _nettoyer_pseudo(pseudo)
	if pseudo == "":
		reseau.vers(id, "s_refuse", ["Nom de personnage invalide (2 à 20 lettres)."])
		return
	var cle_perso := compte if compte != "" else pseudo.to_lower()
	for j in _tous_les_gens():
		if j.has("bete") or j.has("bandit"):
			continue          # « Renard » ou « Brigand » restent des noms de personnage possibles
		if j.cle == cle_perso or j.pseudo.to_lower() == pseudo.to_lower():
			reseau.vers(id, "s_refuse", ["Ce nom est déjà pris par un personnage en jeu."])
			return
	var depart := monde.point("apparition") + Vector2(randf_range(-3, 3), randf_range(-3, 3))
	var sauve: Dictionary = _sauvegardes.get(cle_perso, {})
	var essai := depart_libre() and sauve.is_empty()          # essayer une carte : un nouveau venu peut commencer ailleurs
	if essai and options.get("depart") is Array and options.depart.size() == 2 and (arrive or str(options.get("carte", carte)) == carte):
		depart = Vector2(clampf(float(options.depart[0]), 4.0, monde.taille - 4.0), clampf(float(options.depart[1]), 4.0, monde.taille - 4.0))
	var chez := str(sauve.get("carte", str(options.get("carte", mondes()[0].carte)) if essai else mondes()[0].carte))
	if not robot and not arrive and reseau.has_method("envoyer") and (chez != carte or Donnees.dessinee != null) \
			and reseau.envoyer(id, chez if Cartes.existe(chez) else carte, [pseudo, skin, false, compte, options], {}):
		return                # il lui faut d'abord la carte
	var j := nouveau_personnage(id, pseudo, skin, robot, cle_perso, depart)
	if not sauve.is_empty():
		j.pos = monde.position_3d(float(sauve.x), float(sauve.z)) if chez == carte else monde.position_3d(depart.x, depart.y)
		if sauve.has("passage"):
			var a := Donnees.dessinee.arrivee(str(sauve.passage[0]), str(sauve.passage[1])) if Donnees.dessinee else [depart, 0.0, 0]
			j.pos = monde.position_3d(a[0].x, a[0].y)
			j.angle = float(a[1])
			sauve.etage = int(a[2])
			sauve.erase("passage")
		for k in ["jauges", "inventaire", "connus", "veilleur", "bourse", "karma", "reputation", "talents", "niveaux", "points", "temps_jeu",
				"equipement", "quetes", "age_creation", "cree_jour", "esperance", "reputations", "foi", "benedictions", "avertissements",
				"attributs", "temps_actif", "etage", "grottes"]:
			if sauve.has(k):
				j[k] = sauve[k]
		j.bourse = int(j.bourse)
		j.points = int(j.points)
		j.etage = int(sauve.get("etage", 0)) if chez == carte else 0
		if j.etage != 0:
			j.pos = Regles._poser(monde, j.pos.x, j.pos.z, batiments, j.etage)
	migrer_inventaire(j.inventaire)
	j.temps_actif = float(j.get("temps_actif", 0.0))
	j.derniere_activite = temps
	if not j.has("attributs"):
		var choix := Attributs.valider_creation(options.get("attributs", {}))
		Attributs.initialiser(j, choix[0], j.temps_actif)
		if choix[1] != "":
			_message(j, "Répartition des attributs refusée (%s) : celle par défaut est appliquée." % choix[1], "info")
	if not j.has("age_creation"):
		var age_voulu: Variant = options.get("age", Donnees.vie.age_defaut if not robot else randi_range(18, 50))
		vie.initialiser(j, float(age_voulu) if typeof(age_voulu) in [TYPE_INT, TYPE_FLOAT] else float(Donnees.vie.age_defaut))
	if j.inventaire.has("Item_Mon_Bronze"):      # anciennes sauvegardes : les pièces étaient des objets
		j.bourse += int(j.inventaire.Item_Mon_Bronze)
		j.inventaire.erase("Item_Mon_Bronze")
	allure.arriver(j, skin, sauve)
	joueurs[id] = j
	stats.joueurs_max = max(stats.joueurs_max, joueurs.values().filter(func(p): return not p.get("pnj", false)).size())
	journal.emit("arrivée : %s (#%d)%s%s" % [pseudo, id, " [robot]" if robot else "", " [compte %s]" % compte.left(8) if compte != "" else ""])
	if not robot:
		reseau.vers(id, "s_bienvenue", [_etat_initial(j)])
	for autre in joueurs.values():
		if autre.id != id and not autre.robot:
			reseau.vers(autre.id, "s_evenement", [{"t": "arrivee", "id": id, "nom": _nom_vu_par(autre, j), "skin": j.skin, "main": objet_en_main(j)}])
	if not robot:
		prevot.bornage.accueillir(j)
	if not robot and sauve.is_empty() and maitre == null:
		_message(j, "Une voix, en toi : « Tu ne te souviens de rien. Va voir la silhouette encapuchonnée, près du feu du village. »", "voix")


## Commencer où l'on veut : en solo et pour les tests, pas sur un serveur.
func depart_libre() -> bool:
	return mondes()[0].admin.role_pour_tous != "" or OS.get_cmdline_user_args().has("--depart-libre")


func _tous_les_gens() -> Array:
	var l := []
	for m in mondes():
		l.append_array(m.joueurs.values())
	return l


## Il n'est plus sur cette carte ; les autres ne le voient plus. Ce qu'il est reste mémorisé.
func oublier_joueur(j: Dictionary) -> void:
	joueurs.erase(int(j.id))
	crochetage.oublier(int(j.id))
	for autre in joueurs.values():
		if not autre.robot:
			reseau.vers(autre.id, "s_evenement", [{"t": "depart", "id": int(j.id)}])


func retirer_joueur(id: int) -> void:
	Donnees.activer(carte)
	_retirer_joueur(id)
	Donnees.activer(Donnees.carte_au_repos)


func _retirer_joueur(id: int) -> void:
	if joueurs.has(id) and joueurs[id].has("monte"):
		elevage.descendre(joueurs[id])
	if joueurs.has(id) and joueurs[id].has("tire"):
		charge.lacher_vehicule(joueurs[id])
	if not joueurs.has(id) or joueurs[id].get("pnj", false):
		return
	var j: Dictionary = joueurs[id]
	_memoriser(j)
	journal.emit("départ : %s (#%d)" % [j.pseudo, id])
	oublier_joueur(j)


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
	if observateur.id == cible.id or observateur.connus.has(cible.pseudo.to_lower()) or cible.has("bete") or cible.has("bandit"):
		return cible.pseudo
	if cible.has("garde"):
		return "Garde de la ville"
	if cible.has("ferme"):                 # une bête dont on ne connaît pas le nom : son espèce
		return str(Donnees.elevage.especes.get(str(cible.ferme.get("espece", "")), {}).get("nom", "Bête"))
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
			autres.append({"id": a.id, "nom": _nom_vu_par(j, a), "skin": a.skin, "pnj": a.get("pnj", false), "bandit": a.has("bandit"), "main": objet_en_main(a)})
	return {"id": j.id, "carte": Cartes.infos(carte) if Donnees.dessinee or maitre else {"cle": carte, "titre": Cartes.titre_de(carte, carte), "md5": ""}, "angle": j.angle, "pseudo": j.pseudo, "cle": j.cle, "skin": j.skin, "temps": temps, "duree_jour": R.duree_jour,
		"pos": j.pos, "epuisees": epuisees, "entamees": entamees, "structures": structures.values().map(_structure_publique),
		"joueurs": autres, "jauges": j.jauges, "inventaire": j.inventaire, "veilleur": j.veilleur, "climat": climat_public(), "vue": vue_imposee,
		"parcelles": prevot.cad.parcelles.values(), "parcelle_obligatoire": prevot.cad.obligatoire, "liens": elevage.liens()}


static func _structure_publique(s: Dictionary) -> Dictionary:
	var p := s.duplicate()
	p.erase("contenu")      # le contenu d'une réserve n'est envoyé qu'à qui l'ouvre
	p.erase("vente")        # de même pour un comptoir et sa caisse
	p.erase("caisse")
	if p.has("ex"):
		p.objet = p.ex.o
		p.qualite = p.ex.q
		if p.ex.has("oeuvre"):
			p.oeuvre = p.ex.oeuvre
		p.erase("ex")
	if p.has("expose"):
		p.oeuvre = p.expose.oeuvre
		p.erase("expose")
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
	var avant_tout := Vector2(j.pos.x, j.pos.z)
	if j.has("chute") and not j.entrees.is_empty():
		j.dernier_seq = j.entrees[-1][0]        # en l'air : on ne marche pas
		j.entrees.clear()
	while not j.entrees.is_empty() and j.credit >= 1.0:
		var e: Array = j.entrees.pop_front()
		j.credit -= 1.0
		var dir: Vector2 = e[1]
		var course: bool = e[2] and j.jauges.endurance > 0.0 and charge.peut_courir(j)
		var avant: Vector3 = j.pos
		var avant2 := Vector2(j.pos.x, j.pos.z)
		batiments.passant = "!" if j.has("bete") or j.has("bandit") else ("*" if j.get("pnj", false) or j.robot else str(j.cle))
		j.pos = Regles.deplacer(monde, R, j.pos, dir, course, float(j.vitesse_x) if j.has("vitesse_x") else charge.vitesse(j),
			batiments, int(j.get("etage", 0)), eau.mode(j))
		j.etage = 0 if j.has("barque") else batiments.etage_apres(avant2, Vector2(j.pos.x, j.pos.z), int(j.get("etage", 0)))
		j.dernier_seq = e[0]
		if dir.length_squared() > 0.01:
			bouge = true
			j.derniere_activite = temps
			if j.has("chantier"):
				chantiers.arreter(j, "Tu poses tes outils.")
			if temps - float(j.get("regard_t", -10.0)) > 1.5:
				j.angle = atan2(dir.x, dir.y)      # (à la première personne, le corps suit le regard : regarder())
			j.assis = false
			j.emote = ""
			j.au_lit = false
			j.erase("posture_suite")
			j.etat = "course" if course else "marche"
			if course:
				j.haut = ""
				if temps < float(j.get("peur_t", -1.0)):
					j.etat = "fuite"
			if course and not j.has("monte"):
				j.jauges.endurance = maxf(0.0, j.jauges.endurance - R.jauges.endurance_course_par_seconde * Regles.PAS)
		if avant.distance_to(j.pos) < 0.001 and dir.length_squared() > 0.01:
			j.etat = "repos"
	if not bouge and j.entrees.is_empty():
		if j.etat in ["marche", "course", "fuite"]:
			j.etat = "repos"
		if j.etat == "action" and temps > maxf(float(j.get("geste_fin", 0.0)), j.derniere_action + 0.6):
			j.etat = "repos"
		if j.has("bete") and j.bete.get("en_boule", false):
			j.etat = "fuite"                    # le hérisson ne fuit pas : il se roule en boule
		if j.has("posture_suite") and temps >= float(j.posture_suite[1]):
			var suite: String = j.posture_suite[0]
			j.erase("posture_suite")
			if suite == "allonge":
				j.assis = false
				j.emote = "allonge"
				j.emote_fin = 0.0
			else:
				j.assis = false
				j.emote = ""
				j.au_lit = false
				j.etat = "repos"
		if j.assis:
			j.etat = "assis"
		elif j.emote != "":
			if j.emote_fin > 0.0 and temps >= j.emote_fin:
				j.emote = ""
				j.etat = "repos"
			else:
				j.etat = j.emote
	if not j.get("pnj", false) and not j.robot:
		eau.apres_pas(j)
		if bouge:
			voyage.apres_pas(j, avant_tout)
		if j.has("monte"):
			elevage.apres_pas(j)


func _jauges(j: Dictionary, dt: float) -> void:
	var g: Dictionary = R.jauges
	var J: Dictionary = j.jauges
	var pnj: bool = j.get("pnj", false)
	if not pnj:
		var resistance := maxf(0.5, Attributs.facteur(j, "constitution_faim_soif", "constitution"))
		# une longue discussion ne doit pas assoiffer : immobile, on consomme bien moins qu'en travaillant ou en courant
		if j.etat in ["repos", "assis", "allonge", "agenouille", "a_genoux"] or j.assis:
			resistance *= float(g.besoins_au_calme)
		elif j.etat in ["course", "fuite", "nage"]:
			resistance *= float(g.besoins_en_course)
		J.faim = maxf(0.0, J.faim - g.faim_par_minute * dt / 60.0 * resistance)
		J.soif = maxf(0.0, J.soif - g.soif_par_minute * dt / 60.0 * resistance)
	if not j.etat in ["course", "fuite", "nage"]:
		J.endurance = minf(100.0, J.endurance + g.endurance_recuperation_par_seconde * dt * (1.0 if pnj else facteur_endurance(j)))
	var repos: float = g.energie_repos_par_seconde
	if j.assis:
		repos *= g.multiplicateur_repos_assis
	elif j.emote == "allonge":
		repos *= float(g.get("multiplicateur_repos_couche", 4.0)) * (1.5 if j.get("au_lit", false) else 1.0)
	if _tick % 20 == 0:
		j["_pres_feu"] = lumieres.feu_proche(j.pos, 6.0) or j.pos.distance_to(monde.position_3d(monde.point("feu_village").x, monde.point("feu_village").y)) < 6.0
		j["_pres_abri"] = _structure_proche(j.pos, "abri", 4.0) >= 0 or _structure_proche(j.pos, "cabane", 5.0) >= 0 \
			or batiments.dedans(j.pos.x, j.pos.z).get("type", "") == "batiment"
	if j.get("_pres_feu", false):
		repos *= g.multiplicateur_repos_feu
	if j.get("_pres_abri", false):
		repos *= g.multiplicateur_repos_abri
	if not pnj:
		repos *= foi.facteur_repos(j)
	var sens: String = "" if pnj else str(j.get("temperature", [0, 0, ""])[2])
	if sens in ["froid", "froid_extreme"] and not j.get("au_lit", false):
		repos = 0.0       # palier 5 : on ne récupère pas en grelottant (un feu, un toit, des vêtements, ou un lit)
	if j.etat in ["repos", "assis", "allonge", "agenouille", "a_genoux"] or pnj:
		J.energie = minf(100.0, J.energie + repos * dt * (3.0 if pnj else 1.0))
	if pnj:
		return
	if J.faim <= 0.0 or J.soif <= 0.0:
		J.vie = maxf(0.0, J.vie - g.vie_perdue_par_seconde_si_vide * dt)
	elif J.faim > g.seuil_regen_vie and J.soif > g.seuil_regen_vie and sens != "froid_extreme":
		J.vie = minf(100.0, J.vie + g.vie_regen_par_seconde * dt)
	if J.vie <= 0.0:
		_mort(j)


func _points_talent(j: Dictionary) -> void:
	j.temps_jeu = float(j.temps_jeu) + Regles.PAS
	if temps - float(j.get("derniere_activite", 0.0)) < float(Donnees.attributs.actif.inactif_apres_s):
		j.temps_actif = float(j.get("temps_actif", 0.0)) + Regles.PAS     # GDD : seul le temps de jeu actif compte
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
	j.erase("chute")
	j.erase("boite_fin")
	if j.has("monte"):
		elevage.descendre(j)
	if j.has("barque"):
		eau.debarquer(j, true)
		j.pos = monde.position_3d(p.x, p.y)
	j.jauges = {"vie": 60.0, "faim": 50.0, "soif": 50.0, "energie": 50.0, "endurance": 100.0}
	_message(j, "Tout devient noir… puis une main froide se pose sur ton front. Le Veilleur t'a ramené au village.", "voix")
	j.etage = 0
	chantiers.arreter(j)
	reseau.vers(j.id, "s_teleporte", [j.pos, j.dernier_seq, 0])
	journal.emit("mort et retour : %s" % j.pseudo)


# ================================================================ actions simples
func _action(j: Dictionary, type: String, cible: int) -> void:
	var A: Dictionary = R.actions
	j.derniere_activite = temps
	if type == "se_lever":
		return se_lever(j)
	if temps - j.derniere_action < A.delai_entre_actions:
		return _refus(j, "")      # trop rapide : ignoré sans message
	match type:
		"recolter":
			if not _recolter(j, cible):
				return
		"boire":
			if not Regles.eau_a_boire(monde, batiments, j.pos, int(j.get("etage", 0)), A.portee_eau):
				return _refus(j, "Il n'y a pas d'eau à portée.")
			j.jauges.soif = minf(100.0, j.jauges.soif + R.jauges.boire_gain)
			_debut_action(j, j.pos.x, j.pos.z, "boire")
			var seau := outil_disponible(j, "seau")
			if not seau.is_empty() and int(seau.get("eau", 0)) < int(Donnees.objets[seau.o].get("contenance", 4)):
				seau.eau = int(Donnees.objets[seau.o].get("contenance", 4))
				user(j, seau)
				_message(j, "L'eau est froide et claire. Tu remplis aussi ton seau.", "info")
			else:
				_message(j, "L'eau est froide et claire.", "info")
		"manger":
			var objet: String = _objet_par_index(cible)
			var def_o: Dictionary = Donnees.objets.get(objet, {})
			if not (def_o.has("faim") or def_o.has("soif")) or Inventaire.est_unique(objet) or j.inventaire.get(objet, 0) <= 0:
				return _refus(j, "Tu n'as rien de tel à manger.")
			retirer_de(j.inventaire, objet, 1)
			j.jauges.faim = minf(100.0, j.jauges.faim + float(def_o.get("faim", 0)))
			j.jauges.soif = minf(100.0, j.jauges.soif + float(def_o.get("soif", 0)))
			_debut_action(j, j.pos.x, j.pos.z, "manger")
		"fabriquer":
			_fabriquer(j, _recette_par_index(cible))
		"s_asseoir":
			if j.emote == "allonge":
				j.assis = true         # allongé : on se redresse, assis
			else:
				j.assis = not j.assis
			j.emote = ""
			j.erase("posture_suite")
			j.etat = "assis" if j.assis else "repos"
		"emote":
			var cles_e := EMOTES.keys()
			if cible < 0 or cible >= cles_e.size():
				return _refus(j, "")
			var em: Array = EMOTES[cles_e[cible]]
			if Gestes.HAUTS.has(em[0]):
				# haut du corps seulement (bras croisés, mains jointes) : se garde en marchant et assis
				var arrete: bool = str(j.get("haut", "")) == em[0]
				j.haut = "" if arrete else em[0]
				if j.emote != "" and j.emote != "a_genoux" and j.emote != "agenouille":
					j.emote = ""
					j.etat = "repos"
				if not arrete:
					_chat(j, "emote", em[2])
				j.derniere_action = temps
				return
			if em[0] == "allonge" and j.emote != "allonge" and not j.get("au_lit", false):
				# on ne s'allonge qu'à partir de la position assise : debout, on s'assied d'abord
				var deja_assis: bool = j.assis
				j.assis = true
				j.emote = ""
				j.haut = ""
				j.etat = "assis"
				j.posture_suite = ["allonge", temps + (0.05 if deja_assis else DUREE_RELEVER)]
				_chat(j, "emote", em[2])
				j.derniere_action = temps
				return
			if em[0] == "allonge" and j.emote == "allonge":
				return se_lever(j)
			if j.emote == em[0] and float(em[1]) == 0.0:
				j.emote = ""          # même émote une 2e fois : on arrête (comme s'asseoir / se lever)
				j.etat = "repos"
			else:
				j.assis = false
				j.au_lit = false
				j.haut = ""
				j.erase("posture_suite")
				j.emote = em[0]
				j.emote_fin = temps + float(em[1]) if float(em[1]) > 0.0 else 0.0
				j.etat = em[0]
				_chat(j, "emote", em[2])
		"attaquer":
			var raison_a := faune.attaquer(j, cible)
			if raison_a != "":
				return _refus(j, raison_a)
		"se_presenter":
			var autre: Dictionary = joueurs.get(cible, {})
			if autre.is_empty() or j.pos.distance_to(autre.pos) > A.portee_presentation:
				return _refus(j, "Personne n'est assez proche pour t'entendre.")
			if autre.has("garde"):
				gardes.parler(j, autre)
			elif autre.has("bandit") or autre.has("bete"):
				_refus(j, "%s ne semble pas vouloir causer." % autre.pseudo)
			elif autre.get("pnj", false):
				village.parler_villageois(j, autre)
			else:
				if autre.connus.has(j.pseudo.to_lower()):
					return _refus(j, "Cette personne connaît déjà ton nom.")
				autre.connus[j.pseudo.to_lower()] = true
				pratiquer(j, "se_presenter")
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
	var refus_kg := charge.refus_prendre(j, 1.0)
	if refus_kg != "":
		_refus(j, refus_kg + " Pose quelque chose (Tab, « Poser »).")
		return false
	if Vector2(j.pos.x, j.pos.z).distance_to(Vector2(r.x, r.z)) > A.portee_recolte + 0.8:
		_refus(j, "C'est trop loin.")
		return false
	if int(r.get("etage", 0)) != mini(int(j.get("etage", 0)), 0):
		_refus(j, "C'est trop loin.")
		return false
	if j.jauges.energie < R.jauges.energie_par_action:
		_refus(j, "Tu es épuisé. Assieds-toi pour reprendre des forces.")
		return false
	var def: Dictionary = Donnees.types_ressources[r.type]
	var force := 1.0
	var outil := {}
	if def.has("outil") and not j.get("pnj", false):
		outil = outil_en_main(j, def.outil)
		if not outil.is_empty():
			force = float(Donnees.objets[outil.o].get("force", 2)) * Inventaire.effet(outil.q, "force")
		if outil.is_empty() and def.get("necessaire", false) and not j.robot:
			_refus(j, {"hache": "Il te faut une hache pour abattre un arbre.", "pioche": "Il te faut une pioche pour casser un rocher."}.get(str(def.outil), "Il te faut un outil.") + _premier_outil(j, str(def.outil)))
			return false
		if def.has("durete") and (outil.is_empty() or int(Donnees.objets[outil.o].get("palier", 1)) < int(def.durete)):
			_refus(j, "Il te faut une pioche en main." if int(def.durete) <= 1 else "Cette roche est trop dure : il te faut une pioche de bronze, ou de fer.")
			return false
		force *= foi.facteur_force(j)
	force *= Attributs.facteur(j, "force_recolte", "force")
	var talent: String = def.get("talent", "")
	var niveau: float = float(j.niveaux.get(talent, 0.0))
	r.coups -= force * Progression.efficacite(niveau)
	j.jauges.energie -= R.jauges.energie_par_action
	_debut_action(j, r.x, r.z, Gestes.de_ressource(str(def.get("outil", ""))))
	_diffuser(j.pos, 60.0, {"t": "coup", "id": cible, "par": j.id, "reste": maxi(ceili(r.coups), 0)})
	if not outil.is_empty():
		user(j, outil)
	pratiquer(j, {"hache": "abattre", "pioche": "casser"}.get(str(def.get("outil", "")), "cueillir"))
	if Progression.gagner(j.niveaux, j.talents, talent, facteur_progression(j)):
		_message(j, "Tu progresses en %s : te voilà %s." % [Donnees.nom_talent(talent).to_lower(), Progression.titre(j.niveaux[talent]).to_lower()], "info")
	if r.coups <= 0.0:
		r.repousse_a = temps + float(def.repousse) / climat_repousse(r.type)
		var butin := {}
		var gains: Dictionary = def.butin.duplicate()
		if not outil.is_empty():
			for objet in def.get("bonus_outil", {}):
				gains[objet] = int(gains.get(objet, 0)) + int(def.bonus_outil[objet])
		var bonus_perception := float(Donnees.attributs.effets.perception_cueillette) * Attributs.ecart(j, "perception") if r.type == "buisson_baies" else 0.0
		for objet in gains:
			var n := int(gains[objet])
			if randf() < niveau / 150.0 + bonus_perception:
				n += 1
			butin[objet] = n
			donner_a(j.inventaire, objet, n)
		var ev_r := {"t": "ressource", "id": cible, "epuisee": true}
		if r.type in ["pin", "chene"]:
			ev_r.vers = _sens_de_chute(Vector2(r.x, r.z), Vector2(j.pos.x, j.pos.z))
		_diffuser_tous(ev_r)
		_message(j, "Tu récupères : " + _liste_objets(butin), "info")
		prevot.recolte_chez_autrui(j, Vector2(r.x, r.z))
		# couper dans le village : on le remarque
		if Vector2(r.x, r.z).distance_to(monde.point("village")) < float(R.village.rayon_protege) and not j.get("pnj", false):
			if not j.avertissements.get("abattage", false):
				j.avertissements.abattage = true
				_message(j, "Un villageois t'interpelle : « Ces arbres-là, si près des remparts, sont au village. Pour cette fois, passe. La prochaine fois, ça se saura. »", "voix")
			else:
				factions.action(j, "abattage_village")
				modifier_karma(j, float(R.karma.abattage_village))
				_message(j, "Des villageois te regardent de travers : on ne dépouille pas le village.", "voix")
	return true


## À qui n'a pas encore d'outil, on dit comment faire le premier (une fois).
func _premier_outil(j: Dictionary, type: String) -> String:
	if j.avertissements.get("outil_" + type, false):
		return ""
	j.avertissements["outil_" + type] = true
	return " " + str({"hache": "Ramasse du bois mort et des cailloux, tresse une corde avec les fibres des buissons, puis taille une hache de pierre (F).",
		"pioche": "Elle se taille au billot : bois, pierres et corde."}.get(type, ""))


## De quel côté tombe l'arbre : à l'opposé du bûcheron, en évitant les maisons. Tout le monde le voit tomber pareil.
func _sens_de_chute(arbre: Vector2, qui: Vector2) -> float:
	var v := arbre - qui
	var a := v.angle() if v.length() > 0.05 else randf() * TAU
	a += randf_range(-0.25, 0.25)
	for d in [0.0, 0.6, -0.6, 1.1, -1.1]:
		if batiments.segment_libre(arbre, arbre + Vector2.from_angle(a + d) * 7.0):
			return a + d
	return a


func _fabriquer(j: Dictionary, id_recette: String) -> void:
	var rec: Dictionary = Donnees.recettes.get(id_recette, {})
	if rec.is_empty():
		return _refus(j, "Recette inconnue.")
	if rec.has("place") and not j.robot:
		return _refus(j, "Utilise le mode construction (sac > Construire).")
	if rec.has("talent") and not rec.talent in j.talents:
		return _refus(j, "Il te faut le talent « %s » (touche K)." % Donnees.nom_talent(rec.talent))
	if rec.has("niveau") and float(j.niveaux.get(rec.xp, 0.0)) < float(rec.niveau):
		return _refus(j, "Il te faut le niveau %d en %s (tu en es à %d)." % [int(rec.niveau), Donnees.nom_talent(rec.xp).to_lower(), int(j.niveaux.get(rec.xp, 0.0))])
	if not _a_ingredients(j, rec):
		return _refus(j, "Il te manque : %s." % _liste_objets(rec.ingredients))
	if rec.has("station") and (_structure_proche(j.pos, rec.station, R.actions.portee_station) < 0 if rec.station != "feu_de_camp" else not lumieres.feu_proche(j.pos, float(R.actions.portee_station) + 0.6)) \
			and not (rec.station == "feu_de_camp" and Vector2(j.pos.x, j.pos.z).distance_to(monde.point("feu_village")) < R.actions.portee_station):
		return _refus(j, "Il faut être près d'un %s." % Donnees.recettes[rec.station].nom.to_lower())
	if rec.has("poste") and not artisanat.poste_proche(j.pos, rec.poste):
		return _refus(j, "Il faut être à un %s (ou dans un atelier)." % Donnees.atelier.postes[rec.poste].nom.to_lower())
	var outil_requis := {}
	if rec.has("outil") and not rec.has("place"):
		outil_requis = outil_disponible(j, rec.outil)
		if outil_requis.is_empty():
			return _refus(j, "Il te faut un outil : %s." % rec.outil)
	if rec.has("place"):
		# robots de test : pose devant eux
		var pose := Vector2(j.pos.x, j.pos.z) + Vector2(sin(j.angle), cos(j.angle)) * 3.5
		_construire(j, id_recette, pose.x, pose.y, j.angle)
		return
	_consommer(j, rec)
	var q := ""
	if rec.get("qualite", false):
		q = artisanat.tirer_qualite(float(j.niveaux.get(rec.get("xp", rec.get("talent", "")), 0.0)) \
			+ float(Donnees.attributs.effets.dexterite_qualite_niveaux) * Attributs.ecart(j, "dexterite") + prevot.logis.bonus_qualite(j))
	for objet in rec.produit:
		donner_a(j.inventaire, objet, int(rec.produit[objet]), q if q != "" else "correcte", j.cle)
		if rec.has("art"):
			art.neuve(j, Inventaire.exemplaires(j.inventaire, objet).back(), rec.art)
	if not outil_requis.is_empty():
		user(j, outil_requis)
	_gagner(j, rec.get("xp", ""))
	_message(j, "Tu as fabriqué : %s%s." % [rec.nom.to_lower(), "" if q == "" else " (%s)" % Donnees.nom_qualite(q).to_lower()], "info")
	pratiquer(j, "fabriquer_qualite" if q != "" else "fabriquer")
	_debut_action(j, j.pos.x, j.pos.z, Gestes.de_recette(rec))


func _a_ingredients(j: Dictionary, rec: Dictionary) -> bool:
	for objet in rec.ingredients:
		if j.inventaire.get(objet, 0) < int(rec.ingredients[objet]):
			return false
	return true


func _consommer(j: Dictionary, rec: Dictionary) -> void:
	for objet in rec.ingredients:
		retirer_de(j.inventaire, objet, int(rec.ingredients[objet]))


func _gagner(j: Dictionary, talent: String) -> void:
	if talent != "" and Progression.gagner(j.niveaux, j.talents, talent, 3.0 * facteur_progression(j)):
		_message(j, "Tu progresses en %s : te voilà %s." % [Donnees.nom_talent(talent).to_lower(), Progression.titre(j.niveaux[talent]).to_lower()], "info")


func _construire(j: Dictionary, id_recette: String, x: float, z: float, angle: float) -> void:
	var rec: Dictionary = Donnees.recettes.get(id_recette, {})
	if not rec.has("place"):
		return _refus(j, "Ceci ne se construit pas.")
	if rec.has("talent") and not rec.talent in j.talents:
		return _refus(j, "Il te faut le talent « %s » (touche K)." % Donnees.nom_talent(rec.talent))
	if not _a_ingredients(j, rec):
		return _refus(j, "Il te manque : %s." % _liste_objets(rec.ingredients))
	var sous_terre := int(j.get("etage", 0)) < 0
	var raison := Grottes.refus_pose(str(rec.place), j.pos, x, z, structures.values()) if sous_terre else Regles.refus_pose(monde, structures.values(),
		func(id): return ressources[id].repousse_a < 0.0, j.pos, id_recette, x, z, null if j.robot else prevot.cad, j.cle)
	if raison != "":
		return _refus(j, raison)
	_consommer(j, rec)
	var s := {"id": prochaine_structure, "type": rec.place, "x": x, "z": z, "angle": angle, "par": j.pseudo, "proprio": j.cle}
	var dans := batiments.dedans(x, z)
	if sous_terre:
		s.y = float(Grottes.ici(Vector2(x, z)).y0)
		s.etage = -1
	elif not dans.is_empty():                # un poste de travail dans un bâtiment : sur son plancher
		var y := batiments.hauteur(x, z, 0)
		s.y = monde.hauteur(x, z) if is_nan(y) else y
		s.bat = int(dans.id)
		s.etage = 0
		if rec.place == "cheminee":          # contre le mur visé ; le bâtiment s'en souvient, pour son conduit
			dans.atre = Atres.viser(dans, Vector2(x, z))
			var at := Atres.de(dans)
			var pied := Atres.au_monde(dans, at.o)
			s.x = pied.x
			s.z = pied.y
			s.angle = Atres.angle(dans)
			maj_structure(dans)
	if not sous_terre:
		prevot.signaler_pose(s)
	if rec.place == "reserve":
		s.contenu = {}
	if rec.place == "champ":
		agriculture.preparer(s)
	if Charge.est_vehicule(s) or Elevage.est_enclos(s):
		s.contenu = {}
	lumieres.poser(s)
	pratiquer(j, "construire")
	structures[prochaine_structure] = s
	prochaine_structure += 1
	_diffuser_tous({"t": "structure", "s": _structure_publique(s)})
	_gagner(j, rec.get("xp", ""))
	_debut_action(j, x, z, "creuse" if rec.place == "champ" else "marteau")
	journal.emit("%s construit : %s" % [j.pseudo, rec.place])
	_message(j, "Construction terminée : %s." % rec.nom.to_lower(), "info")


# ================================================================ meubles et structures à examiner (palier 2)
func _poser_meuble(j: Dictionary, uid: int, x: float, z: float, angle: float) -> String:
	var e := Inventaire.trouver(j.inventaire, uid)
	if e.is_empty():
		return "Tu n'as pas ce meuble sur toi."
	var def: Dictionary = Donnees.objets.get(e.o, {})
	if not def.has("meuble"):
		return "Ce n'est pas un meuble."
	if def.get("mur", false) and def.meuble != "tapis":
		return "Cela s'accroche au mur."
	if e.get("abime", false):
		return "Ce meuble est abîmé : répare-le d'abord (sac, « Réparer », à l'établi)."
	var etage := int(j.get("etage", 0))
	var raison := Regles.refus_meuble(monde, structures.values(), j.pos, j.cle, x, z, str(def.meuble), etage, prevot.cad)
	if raison == "" and def.meuble == "comptoir":
		raison = prevot.logis.refus_comptoir(x, z, etage)
	if raison != "":
		return raison
	# à l'étage : sur un plancher du bâtiment ; au rez-de-chaussée : sur le sol (du bâtiment ou du terrain)
	var y := batiments.hauteur(x, z, etage)
	if is_nan(y):
		if etage > 0:
			return "Il n'y a pas de plancher ici."
		y = monde.hauteur(x, z)
	var dans := batiments.dedans(x, z)
	retirer_exemplaire(j.inventaire, uid)
	var s := {"id": prochaine_structure, "type": def.meuble, "x": x, "z": z, "angle": angle, "par": j.pseudo, "proprio": j.cle, "ex": e,
		"etage": etage, "y": y, "bat": int(dans.id) if not dans.is_empty() else -1, "pose_t": temps}
	if def.meuble == "coffre" or def.get("rangement", false):
		s.contenu = {}
	lumieres.poser(s)
	structures[prochaine_structure] = s
	prochaine_structure += 1
	_diffuser_tous({"t": "structure", "s": _structure_publique(s)})
	_debut_action(j, x, z)
	_message(j, "Tu installes %s." % Donnees.nom_objet(e.o).to_lower(), "info")
	return ""


func retirer_structure(s: Dictionary) -> void:
	structures.erase(int(s.id))
	if s.type == "cheminee" and structures.has(int(s.get("bat", -1))):
		var maison: Dictionary = structures[int(s.bat)]
		maison.erase("atre")
		maj_structure(maison)
	if Batiments.est_batiment(s):
		batiments.retirer(int(s.id))
	_diffuser_tous({"t": "structure_retiree", "id": int(s.id)})


func maj_structure(s: Dictionary) -> void:
	if Batiments.est_batiment(s):
		batiments.maj(s)
		boites.accorder(s)
	_diffuser_tous({"t": "structure", "s": _structure_publique(s)})


func _agir_structure(j: Dictionary, type: String, s: Dictionary) -> String:
	var a_moi: bool = s.get("proprio", "") == j.cle
	match type:
		"examiner":
			if Batiments.est_batiment(s):
				chantiers.dialogue(j, s)
			elif s.type == "champ":
				agriculture.dialogue(j, s)
			elif s.type == "boite_aux_lettres":
				courrier.dialogue(j, s)
			elif s.type == "feu_de_camp":
				feu_dialogue(j, s)
			elif Depouilles.est_corps(s):
				corps.dialogue(j, s)
			elif s.type == "tombe":
				corps.lire_tombe(j, s)
			elif Lumieres.est_lumiere(s) or Lumieres.est_foyer(s):
				lumieres.dialogue(j, s)
			elif s.type == "comptoir":
				prevot.logis.ouvrir_comptoir(j, s)
			elif s.type in ["chevalet", "tableau", "tapis", "relief"]:
				art.dialogue(j, s)
			elif Charge.est_vehicule(s):
				charge.dialogue(j, s)
			elif Chasse.est_piege(s):
				chasse.dialogue(j, s)
			elif Elevage.est_enclos(s):
				elevage.dialogue_enclos(j, s)
			elif s.type == "abri":
				var reste := (float(s.get("fin_reelle", 0.0)) - unix_now()) / 3600.0
				_dialogue(j, "Abri de fortune", ["L'abri de %s.%s" % [s.get("par", "?"), " Sans entretien, il tiendra encore %d h (réelles)." % ceili(reste) if s.has("fin_reelle") else ""]],
					[{"texte": "Consolider (3 bois)", "type": "cad_consolider", "args": [int(s.id)]}] if s.has("fin_reelle") else [])
			elif s.type in ["lit", "table", "tabouret", "coffre"] or Donnees.meubles.types.has(s.type):
				var choix := []
				var usage_m: String = Donnees.meubles.types.get(s.type, {}).get("usage", "")
				if s.type == "lit" or usage_m == "lit":
					choix.append({"texte": "Se coucher", "type": "se_coucher", "args": [int(s.id)]})
				if s.type == "tabouret" or usage_m == "assise":
					choix.append({"texte": "S'asseoir", "type": "s_asseoir_meuble", "args": [int(s.id)]})
				if Crochetage.est_coffre(s):
					if crochetage.acces(j, s):
						choix.append({"texte": "Ouvrir le coffre" if s.type == "coffre" else "Ouvrir", "type": "ouvrir_reserve", "args": [int(s.id)]})
					elif not Crochetage.crochet(j.inventaire).is_empty():
						choix.append({"texte": "Crocheter : %s" % Serrures.niveau(int(Crochetage.serrure_de(s).n)).nom.to_lower(), "type": "crocheter", "args": ["coffre", int(s.id), -1]})
					if a_moi:
						for n in Portes.serrures_du_sac(j.inventaire):
							choix.append({"texte": "Poser dessus : %s" % Serrures.niveau(n).nom.to_lower(), "type": "serrure_coffre", "args": [int(s.id), n]})
				if a_moi:
					choix.append({"texte": "Reprendre (dans le sac)", "type": "ramasser", "args": [int(s.id)]})
				var e: Dictionary = s.get("ex", {})
				_dialogue(j, Donnees.nom_objet(e.get("o", "")), ["%s, posé par %s." % [Inventaire.decrire(e), s.par] if not e.is_empty() else s.type], choix)
			else:
				return "Rien de particulier."
		"ramasser":
			if not a_moi:
				return "Ce n'est pas à toi."
			if not s.has("ex"):
				return "Cela ne se ramasse pas."
			if s.has("contenu") and not Inventaire.objets(s.get("contenu", {})).is_empty():
				return "Vide d'abord le coffre." if s.type == "coffre" else "Vide-le d'abord."
			if s.has("expose"):
				return "Reprends d'abord la toile."
			if s.type == "boite_aux_lettres" and not s.get("courrier", []).is_empty():
				return "Relève d'abord ton courrier."
			if s.type == "comptoir":
				if not s.get("vente", []).is_empty() or int(s.get("caisse", 0)) > 0:
					return "Vide d'abord le comptoir et sa caisse."
			# un meuble se règle librement quelques minutes après la pose ; ensuite il est fixé : le démonter l'abîme
			# (ce qui s'accroche et les tapis s'enlèvent sans dommage)
			var fixe: bool = temps - float(s.get("pose_t", -INF)) > float(R.village.get("meuble_reglage_s", 180.0)) and not s.get("mur", false) and s.type != "tapis"
			if fixe:
				s.ex.abime = true
			ajouter_exemplaire(j.inventaire, s.ex)
			retirer_structure(s)
			_message(j, ("Tu démontes %s : il est fixé depuis longtemps, il faudra le réparer avant de le reposer." if fixe
				else "Tu reprends %s.") % Donnees.nom_objet(s.ex.o).to_lower(), "info")
		"se_coucher":
			if s.type != "lit" and Donnees.meubles.types.get(s.type, {}).get("usage", "") != "lit":
				return "Ce n'est pas un lit."
			# allongé DANS le lit : les hanches un peu après le milieu, la tête sur l'oreiller, les pieds au bout
			var al := float(s.get("angle", 0.0))
			var yl := float(s.get("y", monde.hauteur(s.x, s.z)))
			j.pos = Vector3(float(s.x) + sin(al) * HANCHES_AU_LIT, yl, float(s.z) + cos(al) * HANCHES_AU_LIT)
			j.angle = al
			j.etage = int(s.get("etage", 0))
			j.entrees.clear()
			reseau.vers(j.id, "s_teleporte", [j.pos, j.dernier_seq, int(j.get("etage", 0))])
			j.assis = true               # on s'assied sur le lit, puis on s'allonge
			j.emote = ""
			j.haut = ""
			j.etat = "assis"
			j.posture_suite = ["allonge", temps + DUREE_RELEVER]
			j.au_lit = true
			_message(j, "Tu t'allonges. Tu récupères bien mieux ainsi. (Un pas pour te lever.)", "info")
		"s_asseoir_meuble":
			var ou_m := Vector2(float(s.x), float(s.z))
			if int(Donnees.meubles.types.get(s.type, {}).get("places", 1)) > 1:
				# un banc : la place libre la plus proche
				var cote := Vector2(cos(float(s.angle)), -sin(float(s.angle))) * 0.38
				var a_cote := (Vector2(j.pos.x, j.pos.z) - ou_m).dot(cote) >= 0.0
				var place := ou_m + (cote if a_cote else -cote)
				if joueurs.values().any(func(x): return x.id != j.id and x.assis and Vector2(x.pos.x, x.pos.z).distance_to(place) < 0.3):
					place = ou_m + (-cote if a_cote else cote)
				ou_m = place
			j.pos = Vector3(ou_m.x, float(s.get("y", monde.hauteur(s.x, s.z))), ou_m.y)
			if s.type != "tabouret":
				j.angle = float(s.get("angle", j.angle))
			j.etage = int(s.get("etage", 0))
			j.entrees.clear()
			reseau.vers(j.id, "s_teleporte", [j.pos, j.dernier_seq, int(j.get("etage", 0))])
			j.emote = ""
			j.assis = true
			j.etat = "assis"
		"arroser":
			return agriculture.arroser(j, s)
		"recolter_champ":
			return agriculture.recolter(j, s)
	return ""


func _dialogue(j: Dictionary, qui: String, lignes: Array, choix: Array) -> void:
	if not j.robot:
		reseau.vers(j.id, "s_evenement", [{"t": "dialogue", "qui": qui, "lignes": lignes, "choix": choix}])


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
	j.derniere_activite = temps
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
			erreur = Progression.refus_deblocage(j.talents, j.points, a[0], j.attributs)
			if erreur == "":
				j.points -= int(Donnees.talents[a[0]].cout)
				j.talents.append(a[0])
				pratiquer(j, "apprendre")
				_message(j, "Talent acquis : %s." % Donnees.nom_talent(a[0]), "info")
		"parler":
			if not _args(a, [TYPE_STRING]):
				return
			var qui: String = a[0]
			if qui in ["marchande", "intendant"]:
				if Vector2(j.pos.x, j.pos.z).distance_to(monde.point(qui)) > A.portee_veilleur + 1.0:
					erreur = "C'est trop loin."
				else:
					village.parler(j, qui)
			elif qui == "prevot":
				if Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(Donnees.parcelles.prevot.x), float(Donnees.parcelles.prevot.z))) > A.portee_veilleur + 1.0:
					erreur = "C'est trop loin."
				else:
					prevot.dialogue(j)
			elif qui == "eleveuse":
				if not elevage.chez_l_eleveuse(j):
					erreur = "C'est trop loin."
				else:
					elevage.parler(j)
			elif qui == "barbiere":
				if not allure.chez_la_barbiere(j):
					erreur = "C'est trop loin."
				else:
					allure.parler(j)
			elif artisanat.est_maitre(qui):
				erreur = artisanat.parler(j, qui)
			else:
				return
		"apprendre":
			if not _args(a, [TYPE_STRING, TYPE_STRING]):
				return
			erreur = artisanat.apprendre(j, a[0], a[1])
		"autel", "prier_choix", "voies_choix":
			if not _args(a, [TYPE_STRING]):
				return
			erreur = foi.dialogue(j, a[0]) if type == "autel" else foi.dialogue_choix(j, a[0], "prier" if type == "prier_choix" else "voie")
		"prier":
			if a.is_empty() or typeof(a[0]) != TYPE_STRING:
				return
			erreur = foi.prier(j, a[0], str(a[1]) if a.size() > 1 else "")
		"offrir":
			if not _args(a, [TYPE_STRING, TYPE_INT]):
				return
			erreur = foi.offrir(j, a[0], _objet_par_index(a[1]))
		"suivre_voie":
			if not _args(a, [TYPE_STRING]):
				return
			erreur = foi.suivre(j, a[0])
		"renoncer":
			erreur = foi.renoncer(j)
		"equiper":
			if not _args(a, [TYPE_INT]):
				return
			erreur = equiper(j, a[0])
		"desequiper":
			if not _args(a, [TYPE_STRING]):
				return
			erreur = desequiper(j, a[0])
		"reparer":
			if not _args(a, [TYPE_INT]):
				return
			erreur = artisanat.reparer(j, a[0])
		"poser":
			if not _args(a, [TYPE_INT, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT]):
				return
			erreur = _poser_meuble(j, a[0], a[1], a[2], a[3])
		"ecrire_lettre":
			if not _args(a, [TYPE_STRING, TYPE_STRING, TYPE_BOOL]):
				return
			erreur = courrier.ecrire(j, a[0], a[1], a[2])
		"lire_lettre":
			if not _args(a, [TYPE_INT]):
				return
			erreur = courrier.lire(j, a[0])
		"torche":
			erreur = lumieres.basculer(j)
		"porte":
			if not _args(a, [TYPE_INT, TYPE_INT]):
				return
			erreur = portes.basculer(j, a[0], a[1])
		"porte_serrure":
			if not _args(a, [TYPE_INT, TYPE_INT]) and not _args(a, [TYPE_INT, TYPE_INT, TYPE_INT]):
				return
			erreur = portes.poser_serrure(j, a[0], a[1], a[2] if a.size() > 2 else 1)
		"crocheter":
			if not _args(a, [TYPE_STRING, TYPE_INT, TYPE_INT]) or not a[0] in ["porte", "coffre", "etude"]:
				return
			erreur = crochetage.commencer(j, a[0], a[1], a[2])
		"crocheter_fin":
			crochetage.arreter(j)
		"serrure_coffre":
			if not _args(a, [TYPE_INT, TYPE_INT]):
				return
			erreur = crochetage.poser_sur_coffre(j, a[0], a[1])
		"porte_verrou":
			if not _args(a, [TYPE_INT, TYPE_INT, TYPE_BOOL]):
				return
			erreur = portes.verrouiller(j, a[0], a[1], a[2])
		"cle_double":
			if not _args(a, [TYPE_INT]):
				return
			erreur = portes.doubler(j, a[0])
		"enseigne":
			if not _args(a, [TYPE_INT, TYPE_STRING, TYPE_STRING, TYPE_STRING, TYPE_STRING]):
				return
			erreur = portes.enseigne(j, a[0], a[1], a[2], a[3], a[4])
		"donner_ex":
			if not _args(a, [TYPE_INT, TYPE_INT]):
				return
			erreur = _donner_exemplaire(j, a[0], a[1])
		"corps_depecer", "corps_fouiller", "corps_enterrer", "corps_trainer", "lum_recharger", "lum_remplir", "lum_demonter":
			if not _args(a, [TYPE_INT]):
				return
			match type:
				"corps_depecer":
					erreur = corps.depecer(j, a[0])
				"corps_fouiller":
					erreur = corps.fouiller(j, a[0])
				"corps_enterrer":
					erreur = corps.enterrer(j, a[0])
				"corps_trainer":
					erreur = corps.trainer(j, a[0])
				"lum_recharger":
					erreur = lumieres.recharger(j, a[0])
				"lum_remplir":
					erreur = lumieres.recharger(j, a[0], 99)
				"lum_demonter":
					erreur = lumieres.demonter(j, a[0])
		"feu_bois", "feu_disperser":
			if a.is_empty() or typeof(a[0]) != TYPE_INT:
				return
			var sf: Dictionary = structures.get(a[0], {})
			if sf.is_empty() or sf.type != "feu_de_camp":
				erreur = "Il n'y a pas de feu ici."
			elif Vector2(j.pos.x, j.pos.z).distance_to(Vector2(sf.x, sf.z)) > A.portee_station:
				erreur = "Approche-toi du feu."
			elif type == "feu_bois":
				erreur = feu_bois(j, sf)
			else:
				retirer_structure(sf)
				_message(j, "Tu disperses le feu.", "info")
		"poster_lettre", "relever_courrier":
			if a.is_empty() or typeof(a[0]) != TYPE_INT:
				return
			var bl: Dictionary = structures.get(a[0], {})
			if bl.is_empty() or bl.type != "boite_aux_lettres":
				erreur = "Il n'y a pas de boîte aux lettres ici."
			elif Vector2(j.pos.x, j.pos.z).distance_to(Vector2(bl.x, bl.z)) > A.portee_station + 0.8:
				erreur = "Approche-toi de la boîte."
			elif type == "relever_courrier":
				erreur = courrier.relever(j, bl)
			elif a.size() == 2 and typeof(a[1]) == TYPE_INT:
				erreur = courrier.poster(j, bl, a[1])
		"examiner", "ramasser", "se_coucher", "s_asseoir_meuble", "arroser", "recolter_champ":
			if a.is_empty() or typeof(a[0]) != TYPE_INT:
				return
			var st: Dictionary = structures.get(a[0], {})
			if st.is_empty():
				erreur = "Il n'y a rien ici."
			elif (Batiments.distance(st, j.pos.x, j.pos.z) > float(Donnees.construction.reglages.portee_travail) if Batiments.est_batiment(st)
					else Vector2(j.pos.x, j.pos.z).distance_to(Vector2(st.x, st.z)) > A.portee_station + float(Donnees.recettes.get(st.type, {}).get("emprise", 0.5))):
				erreur = "C'est trop loin."
			else:
				erreur = _agir_structure(j, type, st)
		"semer":
			if not _args(a, [TYPE_INT, TYPE_STRING]):
				return
			var champ: Dictionary = structures.get(a[0], {})
			if champ.is_empty() or champ.type != "champ" or Vector2(j.pos.x, j.pos.z).distance_to(Vector2(champ.x, champ.z)) > A.portee_station + 3.2:
				erreur = "Il n'y a pas de champ à portée."
			else:
				erreur = agriculture.semer(j, champ, a[1])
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
		"prendre_chemin":
			erreur = voyage.prendre(j)
		"ouvrir_reserve", "deposer", "retirer":
			if a.is_empty() or typeof(a[0]) != TYPE_INT:
				return
			var s: Dictionary = structures.get(a[0], {})
			var rangement: bool = Donnees.meubles.types.get(s.get("type", ""), {}).get("usage", "") == "rangement"
			if s.is_empty() or not (s.type in ["reserve", "coffre", "chantier", "batiment", "ballot"] or rangement or Charge.est_vehicule(s) or Elevage.est_enclos(s)):
				erreur = "Ce n'est pas une réserve."
			elif (s.type == "coffre" or rangement) and not crochetage.acces(j, s):
				erreur = "Le coffre est fermé à clé."
			elif s.type == "batiment" and (s.get("proprio", "") != j.cle or type == "deposer"):
				erreur = "Le bâtiment est fini : seul son propriétaire reprend ce qui reste."
			elif (Batiments.distance(s, j.pos.x, j.pos.z) > float(Donnees.construction.reglages.portee_travail) if Batiments.est_batiment(s)
					else Vector2(j.pos.x, j.pos.z).distance_to(Vector2(s.x, s.z)) > A.portee_station + 0.5):
				erreur = "La réserve est trop loin."
			elif type == "ouvrir_reserve":
				if s.get("proprio", "") == j.cle:
					crochetage.remarquer(j, s, "rayures")
				reseau.vers(j.id, "s_evenement", [{"t": "reserve", "id": s.id, "contenu": s.contenu, "proprio": s.par, "a_moi": s.proprio == j.cle or s.proprio == "", "max": charge.contenance(s)}])
			else:
				if not _args(a, [TYPE_INT, TYPE_INT, TYPE_INT]):
					return
				erreur = _transferer_reserve(j, s, type == "deposer", _objet_par_index(a[1]), clampi(a[2], 1, 999))
		"sauter":
			if not _args(a, [TYPE_FLOAT]):
				return
			erreur = eau.sauter(j, a[0])
		"tirer":
			if not _args(a, [TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT, TYPE_FLOAT]):
				return
			erreur = chasse.tirer(j, Vector3(a[0], a[1], a[2]), a[3])
		"pecher":
			erreur = eau.pecher(j)
		"piege_appater":
			if not _args(a, [TYPE_INT, TYPE_STRING]):
				return
			erreur = chasse.appater(j, a[0], a[1])
		"piege_relever", "piege_demonter", "ramasser_fleche":
			if not _args(a, [TYPE_INT]):
				return
			if type == "ramasser_fleche":
				var fl: Dictionary = structures.get(a[0], {})
				if not fl.is_empty() and fl.type == "fleche" and Vector2(j.pos.x, j.pos.z).distance_to(Vector2(float(fl.x), float(fl.z))) < 3.0:
					donner_a(j.inventaire, "Item_Mun_Fleche", 1)
					retirer_structure(fl)
			else:
				erreur = chasse.relever(j, a[0]) if type == "piege_relever" else chasse.demonter(j, a[0])
		"lacher":
			if not _args(a, [TYPE_STRING, TYPE_INT, TYPE_INT]):
				return
			erreur = charge.lacher(j, a[0], a[1], clampi(a[2], 1, 9999))
		"vehicule":
			if not _args(a, [TYPE_INT]):
				return
			erreur = charge.lacher_vehicule(j) if j.has("tire") else charge.prendre(j, structures.get(a[0], {}))
		"poser_plan":
			if not a.size() in [4, 5] or typeof(a[0]) != TYPE_STRING or not typeof(a[1]) in [TYPE_FLOAT, TYPE_INT] \
					or not typeof(a[2]) in [TYPE_FLOAT, TYPE_INT] or typeof(a[3]) != TYPE_INT:
				return
			erreur = chantiers.poser(j, a[0], float(a[1]), float(a[2]), a[3], float(a[4]) if a.size() == 5 and typeof(a[4]) == TYPE_FLOAT else 0.0)
		"travailler_chantier", "abandonner_chantier":
			if not _args(a, [TYPE_INT]):
				return
			var s: Dictionary = structures.get(a[0], {})
			if not Batiments.est_batiment(s):
				erreur = "Il n'y a pas de chantier ici."
			elif type == "travailler_chantier":
				erreur = chantiers.commencer(j, s)
			else:
				erreur = chantiers.abandonner(j, s)
		"dessiner_plan":
			if a.size() != 1 or typeof(a[0]) != TYPE_DICTIONARY:
				return
			erreur = chantiers.dessiner(j, a[0])
		"agrandir":
			if a.size() != 4 or typeof(a[0]) != TYPE_INT or typeof(a[1]) != TYPE_DICTIONARY or typeof(a[2]) != TYPE_INT or typeof(a[3]) != TYPE_INT:
				return
			var s: Dictionary = structures.get(a[0], {})
			erreur = chantiers.agrandir(j, s, a[1], a[2], a[3]) if Batiments.est_batiment(s) else "Il n'y a pas de bâtiment ici."
		"ouvrir_architecte":
			if not _args(a, [TYPE_INT]):
				return
			var s: Dictionary = structures.get(a[0], {})
			if not Batiments.est_batiment(s) or s.get("proprio", "") != j.cle:
				erreur = "Ce bâtiment n'est pas le tien."
			else:
				reseau.vers(j.id, "s_evenement", [{"t": "architecte", "id": int(s.id)}])
		"acces":
			if not _args(a, [TYPE_INT, TYPE_INT]):
				return
			var s: Dictionary = structures.get(a[0], {})
			erreur = chantiers.acces(j, s, a[1]) if Batiments.est_batiment(s) else "Il n'y a rien ici."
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
			erreur = elevage.action(j, type, a) if type.begins_with("elv_") else prevot.bornage.action(j, type, a) if type.begins_with("bor_") else prevot.action(j, type, a) if type.begins_with("cad_") or type.begins_with("cpt_") else allure.action(j, type, a) if type.begins_with("app_") else art.action(j, type, a) if type.begins_with("art_") else couture.action(j, type, a) if type.begins_with("cou_") else "Action inconnue."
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
	if qte <= 0 or objet == Inventaire.CLE:
		return "Il n'y en a pas."
	# ce qui tient : on prend ou on dépose ce qui rentre, plutôt que de tout refuser
	var kg := float(Donnees.objets.get(objet, {}).get("poids", 0.0))
	while qte > 1 and (charge.refus_deposer(s, objet, qte) if deposer else charge.refus_prendre(j, kg * qte)) != "":
		qte -= maxi(1, qte / 8)
	var refus_kg := charge.refus_deposer(s, objet, qte) if deposer else charge.refus_prendre(j, kg * qte)
	if refus_kg != "":
		return refus_kg
	transferer(source, dest, objet, qte)
	if not deposer and s.proprio != j.cle and s.proprio != "" and not Cadastre.droit(prevot.cad.en(Vector2(float(s.x), float(s.z))), j.cle, "coffres"):
		# se servir chez les autres : c'est possible… et ça se sait
		modifier_karma(j, float(R.karma.vol))
		factions.action(j, "vol")
		var proprio := joueur_par_cle(s.proprio)
		if not proprio.is_empty():
			_message(proprio, "%s a pris %d %s dans ta réserve !" % [_nom_vu_par(proprio, j), qte, Donnees.nom_objet(objet).to_lower()], "voix")
		_message(j, "Tu te sers dans la réserve de %s. Ta conscience pèse un peu plus lourd." % s.par, "voix")
		journal.emit("vol : %s chez %s (%d %s)" % [j.pseudo, s.par, qte, objet])
	signaler_reserve(s)
	reseau.vers(j.id, "s_evenement", [{"t": "reserve", "id": s.id, "contenu": s.contenu, "proprio": s.par, "a_moi": s.proprio == j.cle or s.proprio == "", "max": charge.contenance(s)}])
	return ""


func _donner_a_joueur(j: Dictionary, cible: int, objet: String, qte: int) -> String:
	var autre: Dictionary = joueurs.get(cible, {})
	if autre.is_empty() or autre.get("pnj", false) or j.pos.distance_to(autre.pos) > 3.5:
		return "Personne n'est assez près pour recevoir."
	if objet == "" or int(j.inventaire.get(objet, 0)) < qte:
		return "Tu n'en as pas assez."
	if charge.refus_objets(autre, {objet: qte}) != "":
		return "%s est déjà trop chargé pour en prendre autant." % _nom_vu_par(j, autre)
	transferer(j.inventaire, autre.inventaire, objet, qte)
	var cle := "%s>%s" % [j.cle, autre.cle]
	if temps - float(_dons.get(cle, -1e9)) > 120.0:
		_dons[cle] = temps
		modifier_karma(j, float(R.karma.don))
	_message(autre, "%s te donne %d %s." % [_nom_vu_par(autre, j), qte, Donnees.nom_objet(objet).to_lower()], "info")
	_message(j, "Tu donnes %d %s." % [qte, Donnees.nom_objet(objet).to_lower()], "info")
	return ""


## Donner cet exemplaire-là (une clé, une lettre, l'outil qu'on a choisi).
func _donner_exemplaire(j: Dictionary, cible: int, uid: int) -> String:
	var autre: Dictionary = joueurs.get(cible, {})
	if autre.is_empty() or autre.get("pnj", false) or j.pos.distance_to(autre.pos) > 3.5:
		return "Personne n'est assez près pour recevoir."
	var e := Inventaire.trouver(j.inventaire, uid)
	if e.is_empty():
		return "Tu n'as pas cet objet sur toi."
	retirer_exemplaire(j.inventaire, uid)
	ajouter_exemplaire(autre.inventaire, e)
	_message(autre, "%s te donne : %s." % [_nom_vu_par(autre, j), Inventaire.decrire(e).to_lower()], "info")
	_message(j, "Tu donnes : %s." % Inventaire.decrire(e).to_lower(), "info")
	return ""


# ================================================================ outils communs
## Se relever : allongé -> assis -> debout ; assis -> debout.
func se_lever(j: Dictionary) -> void:
	if j.emote == "allonge" or (j.has("posture_suite") and j.posture_suite[0] == "allonge"):
		if j.has("posture_suite") and j.posture_suite[0] == "debout":
			return
		j.emote = ""
		j.assis = true
		j.etat = "assis"
		j.posture_suite = ["debout", temps + DUREE_RELEVER]
	elif j.has("posture_suite"):
		return
	else:
		j.assis = false
		j.au_lit = false
		j.emote = ""
		j.etat = "repos"


## Regard d'un joueur à la première personne : son corps se tourne vers là où il regarde (sans marcher).
func regarder(id: int, angle: float) -> void:
	var j: Dictionary = joueurs.get(id, {})
	if j.is_empty() or not is_finite(angle) or j.assis or j.emote == "allonge" or j.has("posture_suite"):
		return
	j.angle = wrapf(angle, -PI, PI)
	j.regard_t = temps


## Montre un geste de travail (l'état « action » dure le temps du geste, ou jusqu'au prochain pas).
func montrer_geste(j: Dictionary, geste: String) -> void:
	j.etat = "action"
	j.geste = geste
	j.geste_fin = temps + Gestes.duree(geste)


func _debut_action(j: Dictionary, x: float, z: float, geste := "frappe") -> void:
	montrer_geste(j, geste)
	j.haut = ""
	j.emote = ""
	j.erase("posture_suite")
	j.assis = false
	if Vector2(x - j.pos.x, z - j.pos.z).length() > 0.1:
		j.angle = atan2(x - j.pos.x, z - j.pos.z)


func _refus(j: Dictionary, raison: String) -> void:
	stats.refus += 1
	if raison != "" and not j.robot:
		reseau.vers(j.id, "s_evenement", [{"t": "refus", "texte": raison}])
	if j.robot:
		j.cerveau["refus"] = raison


## Ajoute n objets à un inventaire. Les objets uniques y entrent comme exemplaires neufs de la qualité donnée.
func donner_a(d: Dictionary, objet: String, n: int, q := "correcte", fabricant := "") -> void:
	if n <= 0:
		return
	if Inventaire.est_unique(objet):
		for i in n:
			ajouter_exemplaire(d, Inventaire.nouvel(prochain_uid, objet, q, fabricant))
			prochain_uid += 1
		if Serrures.de_l_objet(objet) > 0:
			portes.graver(d)
		return
	d[objet] = int(d.get(objet, 0)) + n


func ajouter_exemplaire(d: Dictionary, e: Dictionary) -> void:
	if not d.has(Inventaire.CLE):
		d[Inventaire.CLE] = []
	d[Inventaire.CLE].append(e)
	d[e.o] = int(d.get(e.o, 0)) + 1


## Retire n objets ; pour les objets uniques, renvoie les exemplaires retirés (les moins bons et les plus usés d'abord).
func retirer_de(d: Dictionary, objet: String, n: int) -> Array:
	if Inventaire.est_unique(objet):
		return prendre_exemplaires(d, objet, n)
	var reste := int(d.get(objet, 0)) - n
	if reste <= 0:
		d.erase(objet)
	else:
		d[objet] = reste
	return []


func prendre_exemplaires(d: Dictionary, objet: String, n: int) -> Array:
	var ex: Array = d.get(Inventaire.CLE, [])
	var candidats := ex.filter(func(e): return e.o == objet)
	candidats.sort_custom(func(a, b):
		var ra := Inventaire.rang_qualite(a.q)
		var rb := Inventaire.rang_qualite(b.q)
		return ra < rb if ra != rb else float(a.d) < float(b.d))
	var pris := candidats.slice(0, n)
	for e in pris:
		ex.erase(e)
	_recompter(d, objet)
	return pris


func retirer_exemplaire(d: Dictionary, uid: int) -> Dictionary:
	var e := Inventaire.trouver(d, uid)
	if not e.is_empty():
		d[Inventaire.CLE].erase(e)
		_recompter(d, e.o)
	return e


func _recompter(d: Dictionary, objet: String) -> void:
	var n := Inventaire.exemplaires(d, objet).size()
	if n > 0:
		d[objet] = n
	else:
		d.erase(objet)
	if d.has(Inventaire.CLE) and d[Inventaire.CLE].is_empty():
		d.erase(Inventaire.CLE)


## Déplace n objets d'un inventaire à l'autre, exemplaires compris (qualité et usure conservées).
func transferer(source: Dictionary, dest: Dictionary, objet: String, n: int) -> void:
	if Inventaire.est_unique(objet):
		for e in prendre_exemplaires(source, objet, n):
			ajouter_exemplaire(dest, e)
	else:
		retirer_de(source, objet, n)
		donner_a(dest, objet, n)


## Anciennes sauvegardes (et JSON relu) : un objet unique compté sans exemplaire en reçoit un, de qualité correcte.
func migrer_inventaire(d: Dictionary) -> void:
	for e in d.get(Inventaire.CLE, []):
		e.u = int(e.u)
		prochain_uid = maxi(prochain_uid, int(e.u) + 1)
	for objet in Inventaire.objets(d):
		if Inventaire.est_unique(objet):
			var manque := int(d[objet]) - Inventaire.exemplaires(d, objet).size()
			for i in maxi(manque, 0):
				if not d.has(Inventaire.CLE):
					d[Inventaire.CLE] = []
				d[Inventaire.CLE].append(Inventaire.nouvel(prochain_uid, objet))
				prochain_uid += 1
			_recompter(d, objet)
		else:
			d[objet] = int(d[objet])


# ================================================================ équipement (palier 2)
func equiper(j: Dictionary, uid: int) -> String:
	var e := Inventaire.trouver(j.inventaire, uid)
	if e.is_empty():
		return "Tu n'as pas cet objet sur toi."
	var place: String = Donnees.objets.get(e.o, {}).get("emplacement", "")
	if place == "":
		return "Cela ne s'équipe pas."
	retirer_exemplaire(j.inventaire, uid)
	if j.equipement.has(place):
		j.equipement[place].erase("allume")
		ajouter_exemplaire(j.inventaire, j.equipement[place])
	j.equipement[place] = e
	if place in ["main", "main_g"]:
		_signaler_apparence(j)
	else:
		allure.maj(j)
	return ""


func desequiper(j: Dictionary, place: String) -> String:
	if not j.equipement.has(place):
		return "Rien à retirer."
	j.equipement[place].erase("allume")
	ajouter_exemplaire(j.inventaire, j.equipement[place])
	j.equipement.erase(place)
	if place in ["main", "main_g"]:
		_signaler_apparence(j)
	else:
		allure.maj(j)
	return ""


func objet_en_main(j: Dictionary) -> String:
	var e: Dictionary = j.get("equipement", {}).get("main", {})
	return ("" if e.is_empty() else str(e.o)) + ("/" + Lumieres.TORCHE if Lumieres.torche_allumee(j) else "")


func _signaler_apparence(j: Dictionary) -> void:
	_diffuser(j.pos, float(R.distance_visibilite), {"t": "apparence", "id": j.id, "main": objet_en_main(j)})


## Outil du bon type en main. S'il est dans le sac, on le prend en main (le meilleur) ; sinon {}.
func outil_en_main(j: Dictionary, type: String) -> Dictionary:
	var m: Dictionary = j.equipement.get("main", {})
	if not m.is_empty() and Donnees.objets.get(m.o, {}).get("outil", "") == type:
		return m
	var e := _meilleur_outil(j.inventaire, type)
	if e.is_empty():
		return {}
	equiper(j, int(e.u))
	_message(j, "Tu prends %s en main." % Donnees.nom_objet(e.o).to_lower(), "info")
	return e


## Outil du bon type, en main ou dans le sac, sans changer ce qu'on tient (fabrication).
func outil_disponible(j: Dictionary, type: String) -> Dictionary:
	var m: Dictionary = j.equipement.get("main", {})
	if not m.is_empty() and Donnees.objets.get(m.o, {}).get("outil", "") == type:
		return m
	return _meilleur_outil(j.inventaire, type)


func _meilleur_outil(d: Dictionary, type: String) -> Dictionary:
	var meilleur := {}
	for e in Inventaire.exemplaires(d):
		if Donnees.objets.get(e.o, {}).get("outil", "") == type:
			if meilleur.is_empty() or Inventaire.effet(e.q, "force") * float(Donnees.objets[e.o].get("force", 1)) > Inventaire.effet(meilleur.q, "force") * float(Donnees.objets[meilleur.o].get("force", 1)):
				meilleur = e
	return meilleur


## Use un exemplaire (outil, vêtement) ; il se brise à 0. Renvoie false s'il s'est brisé.
func user(j: Dictionary, e: Dictionary, n := 1.0) -> bool:
	if float(e.get("m", 0)) <= 0.0:
		return true
	e.d = maxf(0.0, float(e.d) - n)
	if e.d > 0.0:
		return true
	var place := ""
	for p in j.equipement:
		if j.equipement[p] == e:
			place = p
	if place != "":
		j.equipement.erase(place)
		if place in ["main", "main_g"]:
			_signaler_apparence(j)
		else:
			allure.maj(j)
	else:
		retirer_exemplaire(j.inventaire, int(e.u))
	_message(j, "%s se brise ! (Un objet usé se répare au poste où il se fabrique, avant d'en arriver là.)" % Donnees.nom_objet(e.o), "voix")
	return false


## Chaleur apportée par les vêtements portés (°C ressentis), pour la température (palier 5).
func chaleur_vetements(j: Dictionary) -> float:
	var c := 0.0
	for p in j.get("equipement", {}):
		var e: Dictionary = j.equipement[p]
		c += Inventaire.chaleur(e) * (0.7 + 0.3 * Inventaire.effet(e.q, "force"))
	return c


# ================================================================ climat et âge (palier 5)
func unix_now() -> float:
	return maitre.unix_now() if maitre else unix_force if unix_force >= 0.0 else Time.get_unix_time_from_system()


## Jours (réels) écoulés depuis la création du monde, avance des MJ comprise : la base du calendrier.
func jours_calendrier() -> float:
	return (unix_now() - calendrier_debut) / 86400.0 + decalage_jours


func saison_actuelle() -> String:
	return Calendrier.date(jours_calendrier())[1]


## Repousse des ressources selon la saison : 1 = normale ; les baies ne repoussent (presque) pas en hiver.
func climat_repousse(type: String) -> float:
	var s := Calendrier.saison(jours_calendrier())
	if type in s.get("sans_repousse", []):
		return 0.05
	return maxf(0.05, float(s.get("repousse", 1.0)))


# ================================================================ attributs (GDD v0.3 §2.3.1)
## Une action sollicite des attributs : ils progressent par la pratique (voir Attributs.pratiquer).
func pratiquer(j: Dictionary, action: String, multiplicateur := 1.0) -> void:
	if j.get("pnj", false) or not j.has("attributs"):
		return
	for id in Attributs.pratiquer(j, action, float(j.get("temps_actif", 0.0)), multiplicateur):
		_message(j, "Ta %s progresse : %d." % [Donnees.attributs.liste[id].nom.to_lower(), Attributs.niveau(j, id)], "voix")


## Vitesse de progression des compétences : âge (palier 5) et Intellect.
func facteur_progression(j: Dictionary) -> float:
	return vie.facteur_progression(j) * Attributs.facteur(j, "intellect_progression", "intellect")


## Récupération de l'endurance : âge (palier 5) et Constitution.
func facteur_endurance(j: Dictionary) -> float:
	return vie.facteur_endurance(j) * Attributs.facteur(j, "constitution_endurance", "constitution")


## Chaleur apportée par les bénédictions (palier 4 : foi).
func bonus_chaleur(j: Dictionary) -> float:
	return foi.bonus_chaleur(j)


func climat_public() -> Dictionary:
	var jours := jours_calendrier()
	var d := Calendrier.date(jours)
	var s := Calendrier.saison(jours)
	var v := monde.centre_de_vie()
	return {"jours": snappedf(jours, 0.001), "annee": d[0], "saison": d[1], "aspect": str(Donnees.climat.get("aspect", "")) if str(Donnees.climat.get("aspect", "")) != "" else d[1], "jour_saison": d[3], "meteo": meteo.actuelle,
		"lever": s.lever, "coucher": s.coucher, "air": snappedf(meteo.temperature_air(monde.position_3d(v.x, v.y)), 0.1)}


func _climat_seconde() -> void:
	meteo.entretenir()
	for j in joueurs.values():
		if not j.get("pnj", false):
			meteo.appliquer(j)
			foi.entretenir(j)
			if j.has("chantier"):
				chantiers.seconde_joueur(j)
			chantiers.verifier_etage(j)
			if j.etat == "course":
				pratiquer(j, "courir")
			elif j.etat == "danse":
				pratiquer(j, "danser", 0.2)
			if _tick % 1200 == 0 and temps - float(j.get("derniere_activite", 0.0)) < float(Donnees.attributs.actif.inactif_apres_s):
				for id in Attributs.regresser(j, float(j.get("temps_actif", 0.0))):
					_message(j, "Faute d'entretien, ta %s baisse : %d." % [Donnees.attributs.liste[id].nom.to_lower(), Attributs.niveau(j, id)], "info")
	if _tick % 200 == 0:
		for j in joueurs.values():
			vie.verifier(j)
			allure.entretenir(j, 200.0 * Regles.PAS)
	var c := climat_public()
	var cle := "%s|%s|%d|%d" % [c.saison, c.meteo, c.jour_saison, int(c.air)]
	if cle != _climat_cle:
		_climat_cle = cle
		_diffuser_tous({"t": "climat", "c": c})


## Réputation au village du Gué (palier 1) ; les autres factions passent par `factions` (palier 4).
func modifier_reputation(j: Dictionary, delta: float, faction := Factions.VILLAGE) -> void:
	factions.modifier(j, faction, delta)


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
		if (toutes or (s.type == type and not s.get("eteint", false))) and Vector2(pos.x, pos.z).distance_to(Vector2(s.x, s.z)) <= rayon:
			return s.id
	return -1


## Feux de camp : ils brûlent un temps, on les recharge en bois ; éteints, ils ne chauffent plus, puis les cendres disparaissent.
func _feux() -> void:
	var F: Dictionary = R.feu
	for s in structures.values():
		if s.type != "feu_de_camp" or s.get("dessine", false):        # celui d'une carte dessinée ne s'éteint pas
			continue
		if not s.has("fin"):
			s.fin = temps + float(F.duree_initiale_s)          # feux d'avant (sauvegardes) : ils finissent de brûler
		if not s.get("eteint", false) and temps >= float(s.fin):
			s.eteint = true
			s.eteint_t = temps
			maj_structure(s)
		elif s.get("eteint", false) and temps >= float(s.eteint_t) + float(F.cendres_s):
			retirer_structure(s)


func feu_dialogue(j: Dictionary, s: Dictionary) -> void:
	var lignes := []
	var choix := []
	if s.get("eteint", false):
		lignes.append("Le feu est éteint : il ne reste que des cendres.")
		choix.append({"texte": "Rallumer (%d bois)" % int(R.feu.rallumer_bois), "type": "feu_bois", "args": [int(s.id)]})
	else:
		lignes.append("Le feu brûle encore %d minutes." % ceili((float(s.get("fin", temps)) - temps) / 60.0))
		choix.append({"texte": "Remettre du bois (1 bois : +%d min)" % int(float(R.feu.bois_s) / 60.0), "type": "feu_bois", "args": [int(s.id)]})
	choix.append({"texte": "Disperser le feu", "type": "feu_disperser", "args": [int(s.id)]})
	_dialogue(j, "Feu de camp", lignes, choix)


func feu_bois(j: Dictionary, s: Dictionary) -> String:
	var F: Dictionary = R.feu
	var n := int(F.rallumer_bois) if s.get("eteint", false) else 1
	if int(j.inventaire.get("Item_Res_Bois", 0)) < n:
		return "Il te faut %d bois." % n
	if not s.get("eteint", false) and float(s.fin) - temps > float(F.max_s) - float(F.bois_s):
		return "Le feu a déjà de quoi brûler longtemps."
	retirer_de(j.inventaire, "Item_Res_Bois", n)
	if s.get("eteint", false):
		s.erase("eteint")
		s.erase("eteint_t")
		s.fin = temps + float(F.duree_initiale_s)
		_message(j, "Tu rallumes le feu.", "info")
	else:
		s.fin = float(s.fin) + float(F.bois_s)
		_message(j, "Tu remets du bois : le feu brûlera encore %d minutes." % ceili((float(s.fin) - temps) / 60.0), "info")
	maj_structure(s)
	return ""


func _repousses() -> void:
	for id in ressources:
		var r: Dictionary = ressources[id]
		if r.repousse_a >= 0.0 and temps >= r.repousse_a:
			r.repousse_a = -1.0
			r.coups = float(_coups_max(r.type))
			_diffuser_tous({"t": "ressource", "id": id, "epuisee": false})


# ================================================================ chat de proximité
const MODES_CHAT := ["chuchoter", "dire", "crier", "emote", "hrp", "mj"]


func _chat(j: Dictionary, mode: String, texte: String) -> void:
	texte = texte.strip_edges().replace("[", "(").replace("]", ")").left(int(R.chat.longueur_max))
	if texte == "" or not mode in MODES_CHAT:
		return
	j.derniere_activite = temps
	if mode == "mj":
		_message(j, admin.executer(j, texte), "mj")
		return
	stats.chats += 1
	var global := mode == "hrp"
	var portee: float = 1e9 if global else float(R.chat[mode])
	var vu: float = float(R.chat.chuchotement_visible) if mode == "chuchoter" else 0.0
	for autre in (_tous_les_gens() if global else joueurs.values()):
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
		var data := PackedFloat32Array([temps, ack >> 16, ack & 0xFFFF, o.pos.x, o.pos.y, o.pos.z, o.jauges.endurance, Gestes.code(o)])
		for p in joueurs.values():
			if p.id != o.id and o.pos.distance_squared_to(p.pos) < vis2:
				# état (ou geste) + 64 x étage + 1024 x haut du corps : voir Gestes.code
				data.append_array([p.id >> 16, p.id & 0xFFFF, p.pos.x, p.pos.z, p.angle, Gestes.code(p)])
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
		"talents": j.talents, "niveaux": j.niveaux, "points": j.points, "villageois": mes_villageois,
		"equipement": j.equipement, "quetes": j.quetes,
		"temperature": j.get("temperature", []), "age": int(vie.age(j)), "age_tranche": vie.tranche(j),
		"facteur_endurance": facteur_endurance(j), "attributs": Attributs.vue(j),
		"facteur_vitesse": charge.vitesse(j), "charge": snappedf(float(j.get("charge", 0.0)), 0.1), "capacite": snappedf(float(j.get("capacite", 15.0)), 0.1),
		"peut_courir": charge.peut_courir(j), "tire": int(j.get("tire", 0)), "mode": eau.mode(j),
		"reputations": factions.toutes(j), "foi": foi.publique(j), "benedictions": foi.restantes(j), "role": admin.role(j), "prevot": prevot.est_prevot(j),
		"grottes": j.get("grottes", [])}
	var cle := str(etat)
	if cle != j._perso_envoye:
		j._perso_envoye = cle
		reseau.vers(j.id, "s_perso", [etat])


# ================================================================ sauvegarde
func _memoriser(j: Dictionary) -> void:
	if j.robot:
		return
	_sauvegardes[j.cle] = {"carte": carte, "x": j.pos.x, "z": j.pos.z, "etage": int(j.get("etage", 0)), "pseudo": j.pseudo, "skin": j.skin, "jauges": j.jauges, "inventaire": j.inventaire,
		"connus": j.connus, "veilleur": j.veilleur, "bourse": j.bourse, "karma": j.karma, "reputation": j.reputation,
		"talents": j.talents, "niveaux": j.niveaux, "points": j.points, "temps_jeu": j.temps_jeu,
		"equipement": j.equipement, "quetes": j.quetes,
		"age_creation": j.get("age_creation", 25.0), "cree_jour": j.get("cree_jour", 0.0), "esperance": j.get("esperance", 70.0),
		"reputations": j.reputations, "foi": j.foi, "benedictions": j.benedictions, "avertissements": j.avertissements,
		"attributs": j.get("attributs", {}), "temps_actif": j.get("temps_actif", 0.0), "apparence": j.get("apparence", {}), "corpulence": j.get("corpulence", 0.0),
		"grottes": j.get("grottes", [])}


func sauvegarder() -> void:
	if chemin_sauvegarde == "":
		return
	if maitre == null:
		for m in mondes():                          # les voyageurs sont dans la sauvegarde principale, où qu'ils soient
			for j in m.joueurs.values():
				if not j.get("pnj", false):
					m._memoriser(j)
		for m in secondaires:
			m.sauvegarder()
	Donnees.activer(carte)
	_sauvegarder()
	Donnees.activer(Donnees.carte_au_repos)


func _sauvegarder() -> void:
	var res := {}
	for id in ressources:
		var r: Dictionary = ressources[id]
		if r.repousse_a >= 0.0 or r.coups < _coups_max(r.type):
			res[str(id)] = [r.coups, r.repousse_a]
	var data := {"version": 3, "carte": Donnees.edition_carte(), "temps": temps, "ressources": res, "structures": structures.values().filter(func(s): return not Capitale.est_ville(s) and s.type != "fleche"),
		"joueurs": _sauvegardes if maitre == null else {}, "village": village.exporter(), "prochain_uid": prochain_uid, "courrier": courrier.exporter(), "cadastre": prevot.exporter(), "art": art.exporter(), "couture": couture.exporter(), "elevage": elevage.exporter(),
		"calendrier": {"debut": calendrier_debut, "decalage_jours": decalage_jours},
		"meteo": {"actuelle": meteo.actuelle, "jusqu_a": meteo.jusqu_a, "forcee": meteo.forcee, "temperature_forcee": meteo.temperature_forcee},
		}
	var f := FileAccess.open(chemin_sauvegarde, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func _charger() -> void:
	if chemin_sauvegarde == "" or not FileAccess.file_exists(chemin_sauvegarde):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(chemin_sauvegarde))
	if typeof(data) != TYPE_DICTIONARY:
		return
	if maitre == null and str(data.get("carte", "vallee")) != Donnees.edition_carte():
		data = Demenagement.preparer(data, chemin_sauvegarde, monde)
		journal.emit(str(data.get("demenagement", "")))
	prochain_uid = maxi(prochain_uid, int(data.get("prochain_uid", 1)))
	if maitre == null:
		temps = float(data.get("temps", 0.0))
		var cal: Dictionary = data.get("calendrier", {})
		calendrier_debut = float(cal.get("debut", calendrier_debut))
		decalage_jours = float(cal.get("decalage_jours", 0.0))
	var met: Dictionary = data.get("meteo", {})
	meteo.actuelle = str(met.get("actuelle", "beau"))
	meteo.jusqu_a = float(met.get("jusqu_a", 0.0))
	meteo.forcee = str(met.get("forcee", ""))
	meteo.temperature_forcee = float(met.get("temperature_forcee", Meteo.PAS_DE_FORCAGE))
	for k in data.get("ressources", {}):
		var id := int(k)
		if ressources.has(id):
			ressources[id].coups = float(data.ressources[k][0])
			ressources[id].repousse_a = float(data.ressources[k][1])
	for s in data.get("structures", []):
		s.id = int(s.id)
		if not s.has("proprio"):
			s.proprio = str(s.get("par", "")).to_lower()
		s.erase("tireur")
		if (s.type in ["reserve", "coffre"] or Donnees.meubles.types.get(s.type, {}).get("usage", "") == "rangement") and not s.has("contenu"):
			s.contenu = {}
		if s.has("contenu"):
			migrer_inventaire(s.contenu)
		if s.has("ex"):
			s.ex.u = int(s.ex.u)
			prochain_uid = maxi(prochain_uid, int(s.ex.u) + 1)
		if Capitale.est_ville(s):
			continue
		structures[s.id] = s
		prochaine_structure = max(prochaine_structure, s.id + 1)
	if maitre == null:
		_sauvegardes = data.get("joueurs", {})
	for cle in (_sauvegardes if maitre == null else {}):
		migrer_inventaire(_sauvegardes[cle].get("inventaire", {}))
		for p in _sauvegardes[cle].get("equipement", {}):
			var e: Dictionary = _sauvegardes[cle].equipement[p]
			e.u = int(e.u)
			prochain_uid = maxi(prochain_uid, int(e.u) + 1)
	village.importer(data.get("village", {}))
	courrier.importer(data.get("courrier", {}))
	prevot.importer(data.get("cadastre", {}))
	elevage.importer(data.get("elevage", []))
	art.importer(data.get("art", {}))
	couture.importer(data.get("couture", {}))
	for s2 in structures.values():
		for e in s2.get("courrier", []):
			e.u = int(e.u)
			prochain_uid = maxi(prochain_uid, int(e.u) + 1)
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
	if j.has("garde"):
		_appliquer_decision(j, gardes.penser(j))
	elif j.has("ferme"):
		_appliquer_decision(j, elevage.penser(j))
	elif j.has("bete") or j.has("bandit"):
		_appliquer_decision(j, faune.penser(j))
	else:
		_appliquer_decision(j, village.penser(j))


func _appliquer_decision(j: Dictionary, dec: Dictionary) -> void:
	j.entrees.append([j.dernier_seq + 1 + j.entrees.size(), dec.dir, dec.course])
	if dec.has("action"):
		_action(j, dec.action[0], dec.action[1])
	if dec.has("chat"):
		_chat(j, dec.chat[0], dec.chat[1])
