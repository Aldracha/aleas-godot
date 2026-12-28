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

const PORT := 9080

var simulation: Simulation = null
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
	multiplayer.peer_disconnected.connect(simulation.retirer_joueur)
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
	simulation = Simulation.new(self, sauvegarde)
	simulation.name = "Simulation"
	simulation.journal.connect(func(t): journal.emit(t))
	add_child(simulation)


func _preparer_client(pseudo: String, skin: String, robot: bool) -> void:
	_pseudo = pseudo
	_skin = skin
	_robot = robot
	etat = EtatClient.new()
	Skins.oublier_demandes()
	Skins.demande = func(id: String): _vers_serveur("c_skin", [id])


func quitter() -> void:
	if simulation:
		simulation.sauvegarder()
		simulation.queue_free()
		simulation = null
	multiplayer.multiplayer_peer = null
	etat = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		if simulation:
			simulation.sauvegarder()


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
	if est_serveur():
		simulation.commande(_expediteur(), "rejoindre", [pseudo, skin, options])


@rpc("any_peer", "unreliable_ordered")
func c_entree(seq: int, dir: Vector2, course: bool) -> void:
	if est_serveur():
		simulation.commande(_expediteur(), "entree", [seq, dir, course])


## Première personne : là où l'on regarde (le corps se tourne même à l'arrêt).
@rpc("any_peer", "unreliable_ordered")
func c_regard(angle: float) -> void:
	if est_serveur() and simulation:
		simulation.regarder(_expediteur(), angle)


func regarder(angle: float) -> void:
	_vers_serveur("c_regard", [angle])


@rpc("any_peer", "reliable")
func c_action(type: String, cible: int) -> void:
	if est_serveur():
		simulation.commande(_expediteur(), "action", [type, cible])


@rpc("any_peer", "reliable")
func c_action_ext(type: String, args: Array) -> void:
	if est_serveur():
		simulation.commande(_expediteur(), "action_ext", [type, args])


@rpc("any_peer", "reliable")
func c_chat(mode: String, texte: String) -> void:
	if est_serveur():
		simulation.commande(_expediteur(), "chat", [mode, texte])


## Demande la skin personnelle d'un autre joueur (une fois par skin).
@rpc("any_peer", "reliable")
func c_skin(id: String) -> void:
	if est_serveur():
		simulation.commande(_expediteur(), "skin", [id])


@rpc("any_peer", "reliable")
func c_ping(t: float) -> void:
	if est_serveur():
		vers(_expediteur(), "s_pong", [t])


# ---------------------------------------------------------------- serveur -> client
@rpc("authority", "reliable")
func s_bienvenue(d: Dictionary) -> void:
	if etat:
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
func s_skin(id: String, png: PackedByteArray) -> void:
	Skins.recevoir(id, png)


@rpc("authority", "reliable")
func s_pong(t: float) -> void:
	rtt_ms = (EtatClient.horloge() - t) * 1000.0
