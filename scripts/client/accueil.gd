extends Control
## Écran d'accueil + aiguillage selon la ligne de commande :
##   godot --headless -- --serveur [--port 9080]                       serveur dédié
##   godot --headless -- --robot --adresse ws://hote:9080 --nom Aubin   client robot (tests de charge)

const SKINS := ["voyageur", "voyageuse", "robot_0", "robot_1", "robot_2", "robot_3"]

var _pseudo: LineEdit
var _adresse: LineEdit
var _email: LineEdit
var _mdp: LineEdit
var _nakama: LineEdit
var _robots: SpinBox
var _skin: OptionButton
var _age: SpinBox
var _statut: Label


func _ready() -> void:
	var args := _arguments()
	if args.has("serveur"):
		_lancer_serveur(int(args.get("port", Reseau.PORT)))
		return
	if args.has("simulation"):
		_simulation_sans_affichage(int(args.get("robots", 8)), float(args.get("duree", 60)))
		return
	if args.has("robot"):
		_lancer_robot(args.get("adresse", "ws://127.0.0.1:%d" % Reseau.PORT), args.get("nom", "Robot"))
		return
	_construire_interface()
	if args.has("skin"):
		_skin.selected = max(0, SKINS.find(str(args.skin)))
	if args.has("nom"):
		_pseudo.text = str(args.nom)
	if args.has("rejoindre"):   # connexion directe : --rejoindre ws://127.0.0.1:9080 --nom Jehan [--skin voyageuse]
		_adresse.text = str(args.rejoindre)
		_rejoindre.call_deferred()
		return
	if args.has("demo"):        # démarrage direct (tests, captures d'écran)
		_pseudo.text = str(args.get("nom", "Jehan"))
		_robots.value = int(args.get("robots", 6))
		_jouer_local.call_deferred()


static func _arguments() -> Dictionary:
	var res := {}
	var liste := OS.get_cmdline_user_args()
	var i := 0
	while i < liste.size():
		var a: String = liste[i]
		if a.begins_with("--"):
			var cle := a.substr(2)
			if i + 1 < liste.size() and not liste[i + 1].begins_with("--"):
				res[cle] = liste[i + 1]
				i += 1
			else:
				res[cle] = true
		i += 1
	return res


# ---------------------------------------------------------------- modes sans affichage
func _lancer_serveur(port: int) -> void:
	Reseau.journal.connect(func(t): print("[serveur %.1f] %s" % [Reseau.simulation.temps if Reseau.simulation else 0.0, t]))
	var err := Reseau.demarrer_serveur_dedie(port, "user://monde_serveur.json", str(_arguments().get("nakama-cle", "")))
	if err != OK:
		printerr("impossible d'ouvrir le port %d (erreur %d)" % [port, err])
		get_tree().quit(1)
		return
	# mode MJ : --mj "Nom1,Nom2" (rôle mj), --mj-test (ces noms ont aussi le rôle test), --mj-tous (tout le monde est test)
	var a := _arguments()
	Reseau.simulation.admin.configurer(str(a.get("mj", "")) if typeof(a.get("mj", "")) == TYPE_STRING else "", a.has("mj-test"), a.has("mj-tous"))
	if a.has("mj") or a.has("mj-tous"):
		print("[serveur] mode MJ : %s%s" % [str(Reseau.simulation.admin.roles), " (tout le monde : test)" if a.has("mj-tous") else ""])
	var duree := float(_arguments().get("duree", 0))
	if duree > 0:
		get_tree().create_timer(duree).timeout.connect(func():
			print("[serveur] bilan ", JSON.stringify(Reseau.simulation.stats))
			Reseau.simulation.sauvegarder()
			get_tree().quit())


func _lancer_robot(adresse: String, nom: String) -> void:
	var refus := {}
	Reseau.echec.connect(func(r): print("[robot %s] échec : %s" % [nom, r]); get_tree().quit(2))
	Reseau.pret.connect(func(e: EtatClient):
		print("[robot %s] connecté, id %d, %d autres joueurs" % [nom, e.id, e.autres.size()])
		e.evenement.connect(func(ev):
			if ev.t == "chat":
				print("[robot %s] entend %s (%s) : %s" % [nom, ev.nom, ev.mode, ev.texte])
			elif ev.t == "refus":
				refus[ev.texte] = refus.get(ev.texte, 0) + 1
			elif ev.t == "identite":
				print("[robot %s] apprend le nom : %s" % [nom, ev.nom])))
	Reseau.tricheur = _arguments().has("tricheur")
	var args := _arguments()
	var jeton := ""
	if args.has("compte"):
		var c := Comptes.new()
		c.adresse = str(args.get("nakama", c.adresse))
		add_child(c)
		c.connexion(str(args.compte), str(args.get("mdp", "motdepasse123")), nom)
		var r: Array = await c.termine
		if r[1] != "":
			print("[robot %s] compte : %s" % [nom, r[1]])
			get_tree().quit(3)
			return
		jeton = r[0]
		print("[robot %s] compte Nakama ouvert" % nom)
	if args.has("jeton-falsifie"):
		jeton = jeton.left(jeton.length() - 6) + "AAAAAA" if jeton != "" else "faux.jeton.signe"
	Reseau.rejoindre(adresse, nom, "robot_%d" % (hash(nom) % 4), true, jeton)
	var duree := float(_arguments().get("duree", 0))
	if duree > 0:
		get_tree().create_timer(duree).timeout.connect(func():
			var e := Reseau.etat
			# joueurs (pas les villageois) réellement affichés : reçus dans les instantanés, pas seulement annoncés
			var visibles := 0
			if e:
				for a in e.autres.values():
					if not a.pnj and a.visible and not a.tampon.is_empty():
						visibles += 1
			print("[robot %s] bilan %s" % [nom, JSON.stringify({"rtt_ms": snappedf(Reseau.rtt_ms, 0.1), "corrections": e.corrections if e else -1,
				"ecart_max": snappedf(e.ecart_max, 0.01) if e else -1, "inventaire": e.inventaire if e else {}, "autres_vus": e.autres.size() if e else 0, "joueurs_visibles": visibles, "refus": refus, "jauges": e.jauges if e else {}})])
			get_tree().quit())


## Robots seuls, sans réseau ni affichage : vérifie qu'ils vivent leur vie (récolte, eau, feu…).
func _simulation_sans_affichage(n: int, duree: float) -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	Reseau._creer_simulation("")
	var sim := Reseau.simulation
	for i in n:
		sim.ajouter_robot()
	var pas := 0
	while sim.temps < duree:
		sim.tick()
		pas += 1
		if pas % 400 == 0 or (OS.has_environment("DBG") and pas % 20 == 0 and sim.temps > 30 and sim.temps < 36):
			for j in sim.joueurs.values():
				print("t=%4.0f %-10s pos=(%5.1f,%5.1f) but=%-7s inv=%s faim=%.0f soif=%.0f nrj=%.0f refus=%s c=%s" % [sim.temps, j.pseudo,
					j.pos.x, j.pos.z, j.cerveau.get("but", ""), j.inventaire, j.jauges.faim, j.jauges.soif, j.jauges.energie, j.cerveau.get("refus", ""), str(j.cerveau).left(260) if OS.has_environment("DBG") else ""])
	print("bilan ", JSON.stringify(sim.stats), " structures=", sim.structures.size())
	get_tree().quit()


# ---------------------------------------------------------------- interface
func _construire_interface() -> void:
	var fond := ColorRect.new()
	fond.color = Color("1b1f1a")
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var boite := VBoxContainer.new()
	boite.custom_minimum_size = Vector2(420, 0)
	boite.add_theme_constant_override("separation", 10)
	centre.add_child(boite)

	var titre := Label.new()
	titre.text = "ALÉAS"
	titre.add_theme_font_size_override("font_size", 56)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boite.add_child(titre)
	var sous := Label.new()
	sous.text = "Prototype de phase 0 — « Ce jeu ne raconte pas une histoire, il raconte la vôtre. »"
	sous.autowrap_mode = TextServer.AUTOWRAP_WORD
	sous.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sous.modulate = Color(1, 1, 1, 0.7)
	boite.add_child(sous)

	_pseudo = _champ(boite, "Nom de ton personnage", "Jehan")
	_skin = OptionButton.new()
	for s in ["Voyageur", "Voyageuse", "Bûcheron", "Herboriste", "Pêcheur", "Tisserande"]:
		_skin.add_item(s)
	boite.add_child(_etiquette("Apparence (skin provisoire)"))
	boite.add_child(_skin)
	_age = SpinBox.new()
	_age.min_value = 15
	_age.max_value = 60
	_age.value = 25
	_age.suffix = "ans"
	boite.add_child(_etiquette("Âge du personnage à sa création (il vieillit avec les saisons)"))
	boite.add_child(_age)

	boite.add_child(_etiquette("Jouer seul : le monde tourne dans ton navigateur, avec des robots pour voisins"))
	var ligne := HBoxContainer.new()
	boite.add_child(ligne)
	_robots = SpinBox.new()
	_robots.min_value = 0
	_robots.max_value = 15
	_robots.value = 6
	_robots.suffix = "robots"
	_robots.custom_minimum_size.x = 140
	ligne.add_child(_robots)
	var solo := Button.new()
	solo.text = "Jouer dans la vallée"
	solo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	solo.pressed.connect(_jouer_local)
	ligne.add_child(solo)

	_adresse = _champ(boite, "Rejoindre un serveur (ws:// en local, wss:// en ligne)", "ws://127.0.0.1:%d" % Reseau.PORT)
	var compte := HBoxContainer.new()
	boite.add_child(_etiquette("Compte (seulement si le serveur l'exige) : e-mail, mot de passe, service de comptes"))
	boite.add_child(compte)
	_email = LineEdit.new()
	_email.placeholder_text = "e-mail"
	_email.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	compte.add_child(_email)
	_mdp = LineEdit.new()
	_mdp.placeholder_text = "mot de passe"
	_mdp.secret = true
	_mdp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	compte.add_child(_mdp)
	_nakama = LineEdit.new()
	_nakama.text = "http://127.0.0.1:7350"
	boite.add_child(_nakama)
	var rej := Button.new()
	rej.text = "Rejoindre"
	rej.pressed.connect(_rejoindre)
	boite.add_child(rej)
	if OS.has_feature("pc"):
		var heb := Button.new()
		heb.text = "Héberger une partie sur ce PC (port %d)" % Reseau.PORT
		heb.pressed.connect(_heberger)
		boite.add_child(heb)

	_statut = Label.new()
	_statut.autowrap_mode = TextServer.AUTOWRAP_WORD
	_statut.modulate = Color("e8c070")
	boite.add_child(_statut)
	var aide := Label.new()
	aide.text = "ZQSD : marcher · Maj : courir · E : interagir · Tab : sac, fabrication, construction · K : personnage et talents · C : s'asseoir · clic droit glissé ou A/R : caméra · molette : zoom · Entrée : parler (/ch chuchoter, /c crier, /me action) · F3 : performances"
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD
	aide.modulate = Color(1, 1, 1, 0.5)
	aide.add_theme_font_size_override("font_size", 12)
	boite.add_child(aide)


func _champ(parent: Control, titre: String, valeur: String) -> LineEdit:
	parent.add_child(_etiquette(titre))
	var e := LineEdit.new()
	e.text = valeur
	parent.add_child(e)
	return e


func _etiquette(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", 13)
	l.modulate = Color(1, 1, 1, 0.75)
	return l


func _options() -> Dictionary:
	var age := int(_age.value) if _age else 25
	if _arguments().has("age"):
		age = int(_arguments().age)
	return {"age": age}


func _skin_choisie() -> String:
	return SKINS[_skin.selected]


func _jouer_local() -> void:
	Reseau.demarrer_local(_pseudo.text, _skin_choisie(), int(_robots.value), "user://monde_local.json", _options())
	if Reseau.etat and Reseau.etat.id != 0:
		_aller_au_jeu()
	else:
		_statut.text = "Nom invalide (2 à 20 lettres)."
		Reseau.quitter()


func _heberger() -> void:
	var err := Reseau.demarrer_serveur_dedie(Reseau.PORT, "user://monde_heberge.json")
	if err != OK:
		_statut.text = "Impossible d'ouvrir le port %d." % Reseau.PORT
		return
	# l'hôte joue aussi : il est à la fois serveur (id 1) et joueur
	Reseau._preparer_client(_pseudo.text, _skin_choisie(), false)
	Reseau.simulation.admin.roles[_pseudo.text.strip_edges().to_lower()] = "test"   # celui qui héberge est MJ de test
	Reseau.simulation.ajouter_joueur(1, _pseudo.text, _skin_choisie(), false, "", _options())
	for i in int(_robots.value):
		Reseau.simulation.ajouter_robot()
	_aller_au_jeu()


func _rejoindre() -> void:
	var jeton := ""
	if _email.text.strip_edges() != "":
		_statut.text = "Ouverture du compte…"
		var c := Comptes.new()
		c.adresse = _nakama.text.strip_edges()
		add_child(c)
		c.connexion(_email.text.strip_edges(), _mdp.text, _pseudo.text)
		var r: Array = await c.termine
		c.queue_free()
		if r[1] != "":
			_statut.text = r[1]
			return
		jeton = r[0]
	var adresse := _adresse.text.strip_edges()
	if not (adresse.begins_with("ws://") or adresse.begins_with("wss://")):
		# tolérance : « 192.168.1.23 » -> ws://192.168.1.23:9080 ; « https://x.trycloudflare.com » -> wss://x.trycloudflare.com
		if adresse.begins_with("https://"):
			adresse = "wss://" + adresse.substr(8)
		elif adresse.begins_with("http://"):
			adresse = "ws://" + adresse.substr(7)
		else:
			adresse = "ws://" + adresse + ("" if ":" in adresse else ":%d" % Reseau.PORT)
		_adresse.text = adresse
	if OS.has_feature("web") and adresse.begins_with("ws://") and not adresse.contains("127.0.0.1") and not adresse.contains("localhost"):
		_statut.text = "Dans le navigateur, seule une adresse chiffrée wss:// fonctionne (voir « héberger sur mon PC », tunnel Cloudflare)."
		return
	_statut.text = "Connexion…"
	Reseau.echec.connect(func(r): _statut.text = r, CONNECT_ONE_SHOT)
	Reseau.pret.connect(func(_e): _aller_au_jeu(), CONNECT_ONE_SHOT)
	Reseau.rejoindre(adresse, _pseudo.text, _skin_choisie(), false, jeton, _options())


func _aller_au_jeu() -> void:
	get_tree().change_scene_to_file("res://scenes/jeu.tscn")
