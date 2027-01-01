extends Node
## Tout ce qui passe entre le client et le serveur (autoload « Reseau », même chemin partout).
## Trois façons de jouer :
##   - serveur dédié (sans affichage) : demarrer_serveur_dedie()
##   - local : le jeu héberge lui-même la simulation (solo, ou démo avec robots) : demarrer_local()
##   - client d'un serveur distant : rejoindre()
## Les fonctions c_* vont du client au serveur, les fonctions s_* du serveur au client.

signal connecte
signal echec(raison: String)
signal pret(etat: EtatClient)
signal journal(texte: String)
signal voyage(infos: Dictionary)           # le joueur change de carte : {cle, titre, md5}

const PORT := 9080

var simulation: Simulation = null      # celle où se trouve le joueur local ; sur un serveur, la principale
var principale: Simulation = null      # la carte principale : elle compte le temps et garde les personnages
var mondes := {}                       # clé de carte -> Simulation
var _ou := {}                          # joueur -> clé de la carte où il est
var _route := {}                       # joueur en chemin -> {cle, args, bagages}
var ecran_de_voyage := Callable()      # le jeu y montre un voile pendant que la carte se charge, puis appelle arriver()
var arrivees := 0                       # combien de fois le joueur est entré sur une carte, depuis qu'il joue
var _recu := {}                        # carte en cours de réception : {cle, titre, md5, l: [morceaux]}
var etat: EtatClient = null
var rtt_ms := -1.0
var _pseudo := ""
var _skin := ""
var _robot := false
var _acc_entree := 0.0
var _acc_ping := 0.0
var entree_dir := Vector2.ZERO        # rempli par le jeu (ou le cerveau du robot)
var entree_course := false
var _derniere_action_robot := 0.0
var tricheur := false                 # robot de test qui essaie de tricher (vitesse, distance, flood)


func est_serveur() -> bool:
	return multiplayer.has_multiplayer_peer() and multiplayer.is_server() and simulation != null


## Les skins personnelles (PNG jusqu'à 96 Kio) dépassent le tampon WebSocket par défaut (64 Kio).
const TAMPON := 1 << 20


func _nouveau_peer() -> WebSocketMultiplayerPeer:
	var peer := WebSocketMultiplayerPeer.new()
	peer.inbound_buffer_size = TAMPON
	peer.outbound_buffer_size = TAMPON
	return peer


func demarrer_serveur_dedie(port := PORT, sauvegarde := "user://monde_serveur.json", cle_nakama := "") -> int:
	var peer := _nouveau_peer()
	var err := peer.create_server(port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	multiplayer.server_relay = false      # les clients ne peuvent pas s'envoyer de messages entre eux
	_creer_simulation(sauvegarde)
	simulation.cle_nakama = cle_nakama
	multiplayer.peer_disconnected.connect(_deconnecte)
	for cle in Cartes.cles() if _plusieurs() else []:      # un serveur charge tout d'avance : personne n'attend, ailleurs, qu'une carte s'ouvre
		ouvrir_monde(cle)
	journal.emit("serveur en écoute sur le port %d" % port)
	return OK


func demarrer_local(pseudo: String, skin: String, robots := 0, sauvegarde := "user://monde_local.json", options := {}) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_creer_simulation(sauvegarde)
	_preparer_client(pseudo, skin, false)
	simulation.admin.role_pour_tous = "test"     # en solo, tout est permis pour tester
	simulation.ajouter_joueur(1, pseudo, skin, false, "", options)
	for i in robots:
		simulation.ajouter_robot()


## `jeton` : jeton de session Nakama (serveurs avec comptes) ; sinon le pseudo suffit.
## `options` : choix de création du personnage (âge…), utilisés seulement s'il est nouveau.
func rejoindre(adresse: String, pseudo: String, skin: String, robot := false, jeton := "", options := {}) -> void:
	_preparer_client(pseudo, skin, robot)
	var identite := jeton if jeton != "" else pseudo
	var peer := _nouveau_peer()
	var err := peer.create_client(adresse)
	if err != OK:
		echec.emit("Adresse invalide : %s" % adresse)
		return
	multiplayer.multiplayer_peer = peer
	multiplayer.connected_to_server.connect(func():
		connecte.emit()
		c_rejoindre.rpc_id(1, identite, _skin, options), CONNECT_ONE_SHOT)
	multiplayer.connection_failed.connect(func(): echec.emit("Connexion impossible à %s" % adresse), CONNECT_ONE_SHOT)
	multiplayer.server_disconnected.connect(func(): echec.emit("Le serveur a fermé la connexion."), CONNECT_ONE_SHOT)


func _creer_simulation(sauvegarde: String) -> void:
	Donnees.revenir_au_val()
	Cartes.oublier()
	if _plusieurs():
		Donnees.preparer(Cartes.PRINCIPALE, Cartes.texte(Cartes.PRINCIPALE))
	simulation = Simulation.new(self, sauvegarde)
	simulation.name = "Simulation"
	principale = simulation
	mondes = {simulation.carte: simulation}
	_ou.clear()
	_route.clear()
	simulation.journal.connect(func(t): journal.emit(t))
	add_child(simulation)


# ---------------------------------------------------------------- plusieurs cartes
## Les cartes dessinées s'ajoutent à celle du jeu (pas aux vieilles cartes d'essai : --carte vallee).
func _plusieurs() -> bool:
	return Donnees.carte_active == Cartes.PRINCIPALE and (Donnees.carte == Donnees.CARTE or Donnees.dessinee != null)


func ouvrir_monde(cle: String) -> Simulation:
	if mondes.has(cle):
		return mondes[cle]
	var t := Time.get_ticks_msec()
	Donnees.preparer(cle, Cartes.texte(cle))
	Donnees.activer(cle)
	var ch := principale.chemin_sauvegarde
	var s := Simulation.new(self, "" if ch == "" else "%s-%s.json" % [ch.trim_suffix(".json"), cle], principale)
	s.name = "Carte_%d" % mondes.size()
	s.journal.connect(func(x): journal.emit("[%s] %s" % [cle, x]))
	mondes[cle] = s
	add_child(s)
	Donnees.activer(Donnees.carte_au_repos)
	journal.emit("carte ouverte : %s (%d ms)" % [cle, Time.get_ticks_msec() - t])
	return s


func monde_de(id: int) -> Simulation:
	return mondes.get(str(_ou.get(id, "")), principale)


func _deconnecte(id: int) -> void:
	monde_de(id).retirer_joueur(id)
	_ou.erase(id)
	_route.erase(id)


## Le joueur part pour cette carte : on la lui annonce, il répond quand il l'a chargée (c_pret), et il y entre.
## args : ceux d'ajouter_joueur, après le numéro. Faux si l'on ne peut pas.
func envoyer(id: int, cle: String, args: Array, bagages: Dictionary) -> bool:
	if not _plusieurs() and not mondes.has(cle):
		return false
	_route[id] = {"cle": cle, "args": args, "bagages": bagages}
	_ou.erase(id)
	vers(id, "s_voyage", [Cartes.infos(cle)])
	return true


func _entrer(id: int) -> void:
	if not _route.has(id):
		return
	var R: Dictionary = _route[id]
	_route.erase(id)
	var s := ouvrir_monde(str(R.cle))
	_ou[id] = str(R.cle)
	if id == multiplayer.get_unique_id():
		simulation = s
	Donnees.activer(s.carte)
	s.ajouter_joueur(id, R.args[0], R.args[1], R.args[2], R.args[3], R.args[4], true)
	Donnees.activer(s.carte)
	if s.joueurs.has(id):
		s.voyage.deballer(s.joueurs[id], R.bagages)
	Donnees.activer(Donnees.carte_au_repos)


## Côté joueur : la carte annoncée est-elle là ? Sinon on la demande au serveur.
func arriver(i: Dictionary) -> void:
	var t: Variant = Cartes.retrouver(i)
	if t == null:
		_recu = {"i": i, "l": []}
		_vers_serveur("c_demander_carte", [str(i.cle)])
		return
	Donnees.preparer(str(i.cle), t)
	_vers_serveur("c_pret", [])


func _preparer_client(pseudo: String, skin: String, robot: bool) -> void:
	_pseudo = pseudo
	_skin = skin
	_robot = robot
	etat = EtatClient.new()


func quitter() -> void:
	if principale:
		principale.sauvegarder()
		for s in mondes.values():
			s.set_process(false)
			s.queue_free()
	simulation = null
	principale = null
	mondes = {}
	_ou.clear()
	_route.clear()
	multiplayer.multiplayer_peer = null
	etat = null
	arrivees = 0
	ecran_de_voyage = Callable()
	Donnees.revenir_au_val()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if principale:
			principale.sauvegarder()


# ---------------------------------------------------------------- boucle client (20 pas / s)
func _process(delta: float) -> void:
	if etat == null or etat.id == 0:
		return
	_acc_entree += delta
	var n := 0
	while _acc_entree >= Regles.PAS and n < 4:
		_acc_entree -= Regles.PAS
		n += 1
		if _robot:
			var dec := CerveauRobot.decider(etat, etat.id, etat.cerveau, etat.temps_estime())
			entree_dir = dec.dir
			entree_course = dec.course
			if dec.has("action") and EtatClient.horloge() - _derniere_action_robot > 0.8:
				_derniere_action_robot = EtatClient.horloge()
				action(dec.action[0], dec.action[1])
			if dec.has("chat"):
				chat(dec.chat[0], dec.chat[1])
		var e := etat.pas_local(entree_dir, entree_course)
		_vers_serveur("c_entree", e)
		if tricheur:
			# tente d'aller 8 fois plus vite, d'envoyer 5 pas par tick et de récolter à distance
			for k in 5:
				var f := etat.pas_local(entree_dir * 8.0, true)
				_vers_serveur("c_entree", f)
			if randi() % 20 == 0:
				action("recolter", randi() % Donnees.monde.ressources.size())
	if n == 4:
		_acc_entree = 0.0
	_acc_ping += delta
	if _acc_ping > 2.0 and not est_serveur():
		_acc_ping = 0.0
		_vers_serveur("c_ping", [EtatClient.horloge()])


func action(type: String, cible: int) -> void:
	_vers_serveur("c_action", [type, cible])


## Action à plusieurs paramètres (construire, acheter, déposer, débloquer un talent…)
func action_ext(type: String, args: Array) -> void:
	_vers_serveur("c_action_ext", [type, args])


func chat(mode: String, texte: String) -> void:
	_vers_serveur("c_chat", [mode, texte])


func _vers_serveur(methode: StringName, args: Array) -> void:
	if est_serveur():
		callv(methode, args)          # mode local : appel direct, sans réseau
	elif multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		Callable(self, "rpc_id").callv([1, methode] + args)


## Envoi du serveur vers un joueur (appel direct si c'est le joueur local).
func vers(id: int, methode: StringName, args: Array) -> void:
	if id == multiplayer.get_unique_id():
		callv(methode, args)
	else:
		Callable(self, "rpc_id").callv([id, methode] + args)


func expulser(id: int) -> void:
	get_tree().create_timer(0.5).timeout.connect(func():
		if multiplayer.has_multiplayer_peer() and multiplayer.multiplayer_peer is WebSocketMultiplayerPeer:
			multiplayer.multiplayer_peer.disconnect_peer(id))


func _expediteur() -> int:
	var id := multiplayer.get_remote_sender_id()
	return multiplayer.get_unique_id() if id == 0 else id


# ---------------------------------------------------------------- client -> serveur
@rpc("any_peer", "reliable")
func c_rejoindre(pseudo: String, skin: String, options: Dictionary) -> void:
	if est_serveur() and not _route.has(_expediteur()):
		monde_de(_expediteur()).commande(_expediteur(), "rejoindre", [pseudo, skin, options])


@rpc("any_peer", "unreliable_ordered")
func c_entree(seq: int, dir: Vector2, course: bool) -> void:
	if est_serveur():
		monde_de(_expediteur()).commande(_expediteur(), "entree", [seq, dir, course])


## Première personne : là où l'on regarde (le corps se tourne même à l'arrêt).
@rpc("any_peer", "unreliable_ordered")
func c_regard(angle: float) -> void:
	if est_serveur() and simulation:
		monde_de(_expediteur()).regarder(_expediteur(), angle)


func regarder(angle: float) -> void:
	_vers_serveur("c_regard", [angle])


@rpc("any_peer", "reliable")
func c_action(type: String, cible: int) -> void:
	if est_serveur():
		monde_de(_expediteur()).commande(_expediteur(), "action", [type, cible])


@rpc("any_peer", "reliable")
func c_action_ext(type: String, args: Array) -> void:
	if est_serveur():
		monde_de(_expediteur()).commande(_expediteur(), "action_ext", [type, args])


@rpc("any_peer", "reliable")
func c_chat(mode: String, texte: String) -> void:
	if est_serveur():
		monde_de(_expediteur()).commande(_expediteur(), "chat", [mode, texte])


## Crochetage : les gestes de la main, par paquets (Serrures.coder).
@rpc("any_peer", "reliable")
func c_gestes(b: PackedByteArray) -> void:
	if est_serveur():
		monde_de(_expediteur()).commande(_expediteur(), "gestes", [b])


func gestes(b: PackedByteArray) -> void:
	_vers_serveur("c_gestes", [b])


## La carte annoncée est chargée chez le joueur : il peut entrer.
@rpc("any_peer", "reliable")
func c_pret() -> void:
	if est_serveur():
		_entrer(_expediteur())


const MORCEAU := 200000


@rpc("any_peer", "reliable")
func c_demander_carte(cle: String) -> void:
	if not est_serveur() or str(_route.get(_expediteur(), {}).get("cle", "")) != cle:       # seulement celle où on l'envoie
		return
	var brut := Cartes.texte(cle).to_utf8_buffer()
	var o := brut.compress(FileAccess.COMPRESSION_DEFLATE)
	var n := ceili(o.size() / float(MORCEAU))
	for k in n:
		vers(_expediteur(), "s_carte", [k, n, brut.size(), o.slice(k * MORCEAU, (k + 1) * MORCEAU)])


@rpc("any_peer", "reliable")
func c_ping(t: float) -> void:
	if est_serveur():
		vers(_expediteur(), "s_pong", [t])


# ---------------------------------------------------------------- serveur -> client
## On change de carte (ou l'on arrive sur un serveur qui a la sienne).
@rpc("authority", "reliable")
func s_voyage(i: Dictionary) -> void:
	if etat == null:
		return
	voyage.emit(i)
	if ecran_de_voyage.is_valid() and etat.id != 0:
		ecran_de_voyage.call(i)
	else:
		arriver(i)


@rpc("authority", "reliable")
func s_carte(k: int, n: int, taille: int, o: PackedByteArray) -> void:
	if _recu.is_empty() or taille > 1 << 26:
		return
	_recu.l.append(o)
	if k + 1 < n:
		return
	var tout := PackedByteArray()
	for x in _recu.l:
		tout.append_array(x)
	var t := tout.decompress(taille, FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8()
	var i: Dictionary = _recu.i
	_recu = {}
	if t.md5_text() != str(i.md5):
		echec.emit("La carte « %s » est arrivée abîmée." % i.titre)
		return
	Cartes.garder(str(i.md5), t)
	arriver(i)


@rpc("authority", "reliable")
func s_bienvenue(d: Dictionary) -> void:
	if etat:
		var cle := str(d.get("carte", {}).get("cle", Donnees.carte_active))
		if Donnees._rangees.has(cle):
			Donnees.activer(cle)
			Donnees.carte_au_repos = cle
		if etat.id != 0 or etat.monde != Donnees.monde:           # une autre carte : on repart d'un état neuf
			var seq := etat.seq
			etat = EtatClient.new()
			etat.seq = seq                     # on continue de compter : un pas d'avant, encore en route, ne doit pas masquer les suivants
		arrivees += 1
		etat.recevoir_bienvenue(d)
		pret.emit(etat)


@rpc("authority", "reliable")
func s_refuse(raison: String) -> void:
	echec.emit(raison)


@rpc("authority", "unreliable_ordered")
func s_instantane(data: PackedFloat32Array) -> void:
	if etat and etat.id != 0:
		etat.recevoir_instantane(data)


@rpc("authority", "reliable")
func s_perso(d: Dictionary) -> void:
	if etat:
		etat.recevoir_perso(d)


@rpc("authority", "reliable")
func s_evenement(ev: Dictionary) -> void:
	if etat:
		etat.recevoir_evenement(ev)


@rpc("authority", "reliable")
func s_teleporte(p: Vector3, ack: int, etage: int) -> void:
	if etat:
		etat.recevoir_teleporte(p, ack, etage)


@rpc("authority", "reliable")
func s_pong(t: float) -> void:
	rtt_ms = (EtatClient.horloge() - t) * 1000.0
