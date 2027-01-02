class_name EtatClient
extends RefCounted
## Ce que le client sait du monde, reconstruit à partir des messages du serveur.
## Il prédit son propre déplacement (pas d'attente du serveur) et se recale sur la position
## que le serveur lui renvoie, en rejouant les entrées que celui-ci n'a pas encore traitées.
## Sert au jeu (affichage) comme aux robots clients des tests réseau.

signal evenement(ev: Dictionary)
signal perso_change
signal joueur_arrive(id: int)
signal joueur_parti(id: int)
signal oeuvre_recue(id: String)
signal teleporte

const ENTETE_INSTANTANE := 8       # temps, ack (2 moitiés), x, y, z, endurance, état
const TAILLE_AUTRE := 6            # id (2 moitiés), x, z, angle, état
const RETARD_INTERPOLATION := 0.15   # on affiche les autres joueurs 150 ms dans le passé (mouvement fluide)

var monde: Monde
var carte := {}                    # celle où l'on est : {cle, titre, md5}
var R: Dictionary
var id := 0
var pseudo := ""
var cle := ""                     # identifiant du personnage (sert à reconnaître ses bâtiments)
var bourse := 0
var karma := 0.0
var reputation := 0.0
var talents: Array = []
var niveaux := {}
var points := 0
var villageois: Array = []        # mes villageois : [{id, nom, metier, humeur}]
var reserves := {}                # id de réserve -> contenu (celles qu'on a ouvertes / les siennes)
var pos := Vector3.ZERO           # position prédite
var pos_precedente := Vector3.ZERO
var angle := 0.0
var etat := 0
var skin := "voyageur"            # la mienne, telle que le serveur la voit (skin, ou apparence composée)
var haut := 0                     # haut du corps gardé en marchant (bras croisés, mains jointes)
var jauges := {"vie": 100.0, "faim": 100.0, "soif": 100.0, "energie": 100.0, "endurance": 100.0}
var inventaire := {}
var equipement := {}              # emplacement -> exemplaire (palier 2)
var quetes := {}                  # synergie -> étape de la quête de maître
var etage := 0                    # construction : 0 au sol, 1 au premier étage…
var batiments := Batiments.new()  # murs et planchers bâtis : la prédiction des pas les respecte comme le serveur
var vue_imposee := ""             # "fp" si le serveur impose la première personne
var climat := {}                  # palier 5 : {saison, annee, jour_saison, meteo, lever, coucher, air, jours}
var temperature: Array = []       # [air, ressentie, sensation] pour son personnage
var age := 25
var age_tranche := ""
var facteur_endurance := 1.0
var charge := 0.0                 # kg portés, capacité, course possible, véhicule tenu (lot 5)
var capacite := 15.0
var peut_courir := true
var tire := 0
var liens := {}                   # joueur -> {monte, attele} : montures et attelages (lot 7)
var mode := 1                     # déplacement : 0 à pied, 1 on nage aussi, 2 en barque (voir Regles.deplacer)
var fige_jusqu := 0.0             # pendant une chute, on ne marche pas (horloge locale)
var facteur_vitesse := 1.0        # Agilité : le serveur envoie le facteur, la prédiction utilise le même
var attributs: Dictionary = {}
var reputations := {}             # palier 4 : faction -> valeur
var foi := {}                     # palier 4 : {voie, ferveur, derniere_priere}
var benedictions := {}            # palier 4 : id -> secondes restantes
var role := "joueur"              # palier 3 : joueur, mj ou test (mode MJ, touche F10)
signal climat_change
var assis := false
var veilleur_vu := false
var seq := 0
var en_attente: Array = []        # [seq, dir, course] envoyées mais pas encore acquittées
var autres := {}                  # id -> {nom, skin, tampon: [[t, x, z, angle, etat]...]}
var epuisees := {}                # id de ressource -> true
var entamees := {}                # id -> coups restants
var structures := {}              # id -> dict
var cadastre := Cadastre.new()    # parcelles (lot 8)
var oeuvres := {}                 # dessins reçus (tableaux, tapis, bas-reliefs) : id -> œuvre
var _oeuvres_demandees := {}
var connues := []                 # grottes déjà visitées (pour la carte)
var bornage := {}                 # terrain qu'on est en train de borner : {pts, titre} ({} : aucun)
var prevot := false               # ce joueur tient le registre (prévôt ou MJ)
var temps_serveur := 0.0
var _decalage_horloge := 0.0      # temps_serveur ≈ horloge locale + décalage
var duree_jour := 1200.0
var corrections := 0              # nombre de recalages (mesure de la qualité de la prédiction)
var ecart_max := 0.0
var cerveau := {}                 # pour les robots clients


func _init() -> void:
	monde = Donnees.monde
	R = Donnees.regles


static func horloge() -> float:
	return Time.get_ticks_msec() / 1000.0


func recevoir_bienvenue(d: Dictionary) -> void:
	id = int(d.id)
	pseudo = d.pseudo
	cle = d.get("cle", "")
	carte = d.get("carte", {})
	angle = float(d.get("angle", 0.0))
	pos = d.pos
	pos_precedente = pos
	temps_serveur = float(d.temps)
	_decalage_horloge = temps_serveur - horloge()
	duree_jour = float(d.duree_jour)
	jauges = d.jauges
	inventaire = d.inventaire
	veilleur_vu = d.veilleur
	skin = str(d.get("skin", "voyageur"))
	for e in d.epuisees:
		epuisees[int(e)] = true
	for k in d.entamees:
		entamees[int(k)] = int(d.entamees[k])
	for s in d.structures:
		structures[int(s.id)] = s
	Capitale.installer(batiments, monde)
	batiments.obstacles = Obstacles.new(monde, func(id): return not epuisees.has(id))
	batiments.reconstruire(structures)
	batiments.passant = cle
	for p in d.get("parcelles", []):
		cadastre.remplacer(p)
	for l in d.get("liens", []):
		liens[int(l.id)] = l
	cadastre.obligatoire = bool(d.get("parcelle_obligatoire", false))
	for j in d.joueurs:
		_ajouter_autre(j)
	climat = d.get("climat", {})
	vue_imposee = str(d.get("vue", ""))


## Un pas de déplacement local (appelé 20 fois par seconde) ; renvoie l'entrée à envoyer au serveur.
func pas_local(dir: Vector2, course: bool) -> Array:
	seq += 1
	if horloge() < fige_jusqu:
		dir = Vector2.ZERO
	if dir.length() > 1.0:
		dir = dir.normalized()
	var course_eff: bool = course and jauges.endurance > 0.0 and peut_courir
	pos_precedente = pos
	pos = Regles.deplacer(monde, R, pos, dir, course_eff, facteur_vitesse, batiments, etage, mode)
	etage = batiments.etage_apres(Vector2(pos_precedente.x, pos_precedente.z), Vector2(pos.x, pos.z), etage)
	if dir.length_squared() > 0.01:
		angle = atan2(dir.x, dir.y)
		assis = false
		if course_eff:
			jauges.endurance = maxf(0.0, jauges.endurance - R.jauges.endurance_course_par_seconde * Regles.PAS)
	else:
		jauges.endurance = minf(100.0, jauges.endurance + R.jauges.endurance_recuperation_par_seconde * Regles.PAS * facteur_endurance)
	en_attente.append([seq, dir, course])
	if en_attente.size() > 120:
		en_attente.pop_front()
	return [seq, dir, course]


func recevoir_instantane(data: PackedFloat32Array) -> void:
	temps_serveur = data[0]
	var cible_decalage := temps_serveur - horloge()
	_decalage_horloge = cible_decalage if absf(cible_decalage - _decalage_horloge) > 1.0 else lerpf(_decalage_horloge, cible_decalage, 0.1)
	# entiers envoyés en deux moitiés de 16 bits (un float32 n'en garde que 24 exacts)
	var ack := (int(data[1]) << 16) | int(data[2])
	var serveur_pos := Vector3(data[3], data[4], data[5])
	etat = int(data[7]) % 64
	haut = int(data[7]) / 1024
	var etage_serveur := Gestes.etage_du_code(int(data[7]))
	# recalage : on repart de la position du serveur et on rejoue ce qu'il n'a pas encore vu
	while not en_attente.is_empty() and en_attente[0][0] <= ack:
		en_attente.pop_front()
	var p := serveur_pos
	var e_rejeu := etage_serveur
	var endu := float(data[6])
	for e in en_attente:
		var course_eff: bool = e[2] and endu > 0.0 and peut_courir
		var p_av := p
		p = Regles.deplacer(monde, R, p, e[1], course_eff, facteur_vitesse, batiments, e_rejeu, mode)
		e_rejeu = batiments.etage_apres(Vector2(p_av.x, p_av.z), Vector2(p.x, p.z), e_rejeu)
	var ecart := p.distance_to(pos)
	if ecart > 0.02 or e_rejeu != etage:
		corrections += 1
		ecart_max = maxf(ecart_max, ecart)
		pos = p
		etage = e_rejeu
	# autres joueurs
	var t := temps_serveur
	var vus := {}
	var i := ENTETE_INSTANTANE
	while i + TAILLE_AUTRE <= data.size():
		var oid := (int(data[i]) << 16) | int(data[i + 1])
		vus[oid] = true
		if autres.has(oid):
			var tampon: Array = autres[oid].tampon
			var ef := int(data[i + 5])        # état + 64 x étage + 1024 x haut du corps (Gestes.code)
			tampon.append([t, data[i + 2], data[i + 3], data[i + 4], ef % 64, Gestes.etage_du_code(ef)])
			autres[oid].haut = ef / 1024
			while tampon.size() > 20:
				tampon.pop_front()
			autres[oid].visible = true
		i += TAILLE_AUTRE
	for oid in autres:
		if not vus.has(oid):
			autres[oid].visible = false


func temps_estime() -> float:
	return horloge() + _decalage_horloge


## Position interpolée d'un autre joueur : [Vector3, angle, etat] ou [] s'il est hors de vue.
func position_autre(oid: int) -> Array:
	var a: Dictionary = autres.get(oid, {})
	if a.is_empty() or not a.visible or a.tampon.is_empty():
		return []
	var t := temps_estime() - RETARD_INTERPOLATION
	var tampon: Array = a.tampon
	var dernier: Array = tampon[-1]
	if t >= dernier[0] or tampon.size() == 1:
		return [_pos_autre(dernier[1], dernier[2], _etage_de(dernier), int(dernier[4])), dernier[3], dernier[4], _etage_de(dernier)]
	for k in range(tampon.size() - 1, 0, -1):
		var b: Array = tampon[k]
		var av: Array = tampon[k - 1]
		if t >= av[0]:
			var f := clampf((t - av[0]) / maxf(b[0] - av[0], 0.001), 0.0, 1.0)
			var x := lerpf(av[1], b[1], f)
			var z := lerpf(av[2], b[2], f)
			return [_pos_autre(x, z, _etage_de(b), int(b[4])), lerp_angle(av[3], b[3], f), b[4], _etage_de(b)]
	var premier: Array = tampon[0]
	return [_pos_autre(premier[1], premier[2], _etage_de(premier), int(premier[4])), premier[3], premier[4], _etage_de(premier)]


static func _etage_de(e: Array) -> int:
	return int(e[5]) if e.size() > 5 else 0


func _pos_autre(x: float, z: float, et: int, e := 0) -> Vector3:
	return Regles._poser(monde, x, z, batiments, et, 2 if e == Gestes.ETATS.rame else 1)


func recevoir_perso(d: Dictionary) -> void:
	for k in ["vie", "faim", "soif", "energie"]:
		jauges[k] = float(d[k])
	inventaire = d.inventaire
	assis = d.assis
	connues = d.get("grottes", [])
	bourse = int(d.get("bourse", 0))
	karma = float(d.get("karma", 0.0))
	reputation = float(d.get("reputation", 0.0))
	talents = d.get("talents", [])
	niveaux = d.get("niveaux", {})
	points = int(d.get("points", 0))
	villageois = d.get("villageois", [])
	equipement = d.get("equipement", {})
	quetes = d.get("quetes", {})
	temperature = d.get("temperature", [])
	age = int(d.get("age", 25))
	age_tranche = str(d.get("age_tranche", ""))
	facteur_endurance = float(d.get("facteur_endurance", 1.0))
	facteur_vitesse = float(d.get("facteur_vitesse", 1.0))
	charge = float(d.get("charge", 0.0))
	capacite = float(d.get("capacite", 15.0))
	peut_courir = bool(d.get("peut_courir", true))
	tire = int(d.get("tire", 0))
	mode = int(d.get("mode", 1))
	attributs = d.get("attributs", attributs)
	reputations = d.get("reputations", {})
	foi = d.get("foi", {})
	benedictions = d.get("benedictions", {})
	role = str(d.get("role", "joueur"))
	prevot = bool(d.get("prevot", false))
	perso_change.emit()


## Le dessin d'une œuvre, s'il est arrivé ; sinon on le demande (signal oeuvre_recue).
func demander_oeuvre(oid: String) -> Dictionary:
	if oeuvres.has(oid):
		return oeuvres[oid]
	var t := Time.get_ticks_msec()
	if t > int(_oeuvres_demandees.get(oid, 0)):
		_oeuvres_demandees[oid] = t + 4000
		Reseau.action_ext("art_voir", [oid])
	return oeuvres.get(oid, {})           # en solo, la réponse est immédiate


## La coupe d'un vêtement sur mesure, et l'image d'un motif ajouté par un joueur : on les demande une fois, à qui les a.
var _demandes := {}

func demander_patron(pid: String) -> void:
	_demander("cou_voir", pid)


func demander_motif(mid: String) -> void:
	_demander("cou_motif", mid)


func _demander(quoi: String, lequel: String) -> void:
	var t := Time.get_ticks_msec()
	if t > int(_demandes.get(quoi + lequel, 0)):
		_demandes[quoi + lequel] = t + 4000
		Reseau.action_ext(quoi, [lequel])


func recevoir_evenement(ev: Dictionary) -> void:
	match ev.t:
		"arrivee":
			_ajouter_autre(ev)
		"depart":
			autres.erase(int(ev.id))
			joueur_parti.emit(int(ev.id))
		"identite":
			if autres.has(int(ev.id)):
				autres[int(ev.id)].nom = ev.nom
		"ressource":
			if ev.epuisee:
				epuisees[int(ev.id)] = true
			else:
				epuisees.erase(int(ev.id))
			entamees.erase(int(ev.id))
		"coup":
			entamees[int(ev.id)] = int(ev.reste)
		"structure":
			structures[int(ev.s.id)] = ev.s
			if Batiments.est_batiment(ev.s):
				batiments.maj(ev.s)
		"porte":
			if structures.has(int(ev.id)):
				var sp: Dictionary = structures[int(ev.id)]
				if not sp.has("portes"):
					sp.portes = {}
				sp.portes[str(ev.c)] = ev.e
		"oeuvre":
			oeuvres[str(ev.id)] = ev.o
			OeuvresVisuel.oublier(str(ev.id))
			oeuvre_recue.emit(str(ev.id))
		"patron":                                        # la coupe d'un vêtement sur mesure
			MotifsPerso.patron_recu(str(ev.id), ev.p, demander_motif)
		"motif":
			MotifsPerso.motif_recu(str(ev.id), ev.m, demander_motif)
		"oeuvre_changee":
			if oeuvres.has(str(ev.id)):
				oeuvres.erase(str(ev.id))
				demander_oeuvre(str(ev.id))
		"structure_retiree":
			structures.erase(int(ev.id))
			batiments.retirer(int(ev.id))
		"mode":
			mode = int(ev.m)
		"lien":
			liens[int(ev.id)] = ev
		"renomme":
			if autres.has(int(ev.id)):
				autres[int(ev.id)].nom = ev.nom
		"chute":
			if int(ev.id) == id:
				fige_jusqu = horloge() + float(ev.duree)
		"bornage":
			bornage = {"pts": ev.pts, "titre": ev.titre} if ev.titre != "" else {}
		"parcelle":
			cadastre.remplacer(ev.p)
		"parcelle_retiree":
			cadastre.retirer(str(ev.id))
		"climat":
			climat = ev.c
			climat_change.emit()
		"apparence":
			if autres.has(int(ev.id)):
				autres[int(ev.id)].main = ev.main
				if ev.has("skin"):
					autres[int(ev.id)].skin = ev.skin
			elif int(ev.id) == id and ev.has("skin"):
				skin = ev.skin
		"dialogue":
			if ev.qui == "Le Veilleur":
				veilleur_vu = true
		"reserve", "reserve_maj":
			reserves[int(ev.id)] = ev.contenu
	evenement.emit(ev)


func recevoir_teleporte(p: Vector3, _ack: int, nouvel_etage := 0) -> void:
	etage = nouvel_etage
	pos = p
	pos_precedente = p
	en_attente.clear()
	teleporte.emit()


func _ajouter_autre(j: Dictionary) -> void:
	var oid := int(j.id)
	autres[oid] = {"nom": j.nom, "skin": j.skin, "pnj": j.get("pnj", false), "main": j.get("main", ""), "tampon": [], "visible": false}
	joueur_arrive.emit(oid)


# ---------------------------------------------------------------- interface « vue » pour CerveauRobot
func vue_moi(_id: int) -> Dictionary:
	return {"pos": pos, "jauges": jauges, "inventaire": inventaire, "assis": assis}


func vue_ressources_proches(p: Vector3, types: Array, rayon: float) -> Array:
	var res := []
	for r in monde.ressources:
		if r[1] in types and not epuisees.has(int(r[0])):
			var d: float = Vector2(p.x, p.z).distance_to(Vector2(r[2], r[3]))
			if d <= rayon:
				res.append([d, int(r[0]), float(r[2]), float(r[3])])
	res.sort_custom(func(a, b): return a[0] < b[0])
	return res


func vue_joueurs_proches(_id: int, rayon: float) -> Array:
	var res := []
	for oid in autres:
		var pa := position_autre(oid)
		if not pa.is_empty() and pa[0].distance_to(pos) <= rayon:
			res.append([oid, pa[0], autres[oid].nom != "Inconnu(e)"])
	return res


func vue_points_eau() -> Array[Vector2]:
	return monde.points_eau()


func vue_structure_proche(p: Vector3, type: String, rayon: float) -> int:
	for s in structures.values():
		if s.type == type and Vector2(p.x, p.z).distance_to(Vector2(s.x, s.z)) <= rayon:
			return int(s.id)
	return -1
