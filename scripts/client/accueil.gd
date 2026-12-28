extends Control
## Écran d'accueil + aiguillage selon la ligne de commande :
##   godot --headless -- --serveur [--port 9080]                       serveur dédié
##   godot --headless -- --robot --adresse ws://hote:9080 --nom Aubin   client robot (tests de charge)


var _pseudo: LineEdit
var _adresse: LineEdit
var _email: LineEdit
var _mdp: LineEdit
var _nakama: LineEdit
var _robots: SpinBox
var _skin: OptionButton
var _age: SpinBox
var _statut: Label
var _info_skin: Label
var _catalogue: Array = []          # skins proposées : [{id, nom, source, erreur?}]
var _apercu: ApercuPerso
var _compose := true                # apparence composée (sinon : skin complète)
var _editeur: EditeurApparence
var _boite_composer: Control
var _boite_skin: Control
var _boutons_mode: Array[Button] = []
var _spins_attributs := {}          # attribut -> SpinBox
var _reste_attributs: Label
var _desc_attribut: Label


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
		if Apparence.est(str(args.skin)):
			_editeur.fixer(Apparence.decoder(str(args.skin)))
		else:
			_selectionner_skin(str(args.skin))
			_mode_apparence(false)
	if args.has("nom"):
		_pseudo.text = str(args.nom)
	if args.has("rejoindre"):   # connexion directe : --rejoindre ws://127.0.0.1:9080 --nom Jehan [--skin voyageuse]
		_adresse.text = str(args.rejoindre)
		_rejoindre.call_deferred()
		return
	if args.has("capture-accueil"):   # capture d'écran de l'accueil (tests) : --capture-accueil fichier.png
		await get_tree().create_timer(2.5).timeout
		get_viewport().get_texture().get_image().save_png(str(args["capture-accueil"]))
		get_tree().quit()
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
	if a.has("vue-libre"):  # la première personne est imposée par défaut ; --vue-libre rend la 3e personne à tous
		Reseau.simulation.vue_imposee = ""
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
				print("[robot %s] apprend le nom : %s" % [nom, ev.nom])
			elif ev.t == "arrivee" and Skins.est_perso(str(ev.skin)):
				Skins.texture(str(ev.skin)))
		for a in e.autres.values():
			if Skins.est_perso(str(a.skin)):
				Skins.texture(str(a.skin)))
	Skins.a_la_reception(func(id: String, t: Texture2D): print("[robot %s] skin reçue %s (%d px)" % [nom, id, t.get_width()]))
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
	var options := {}
	if args.has("skin-png"):     # test : envoyer une skin perso au serveur
		options["skin_png"] = FileAccess.get_file_as_bytes(str(args["skin-png"]))
		print("[robot %s] envoie sa skin (%d octets)" % [nom, options.skin_png.size()])
	Reseau.rejoindre(adresse, nom, "robot_%d" % (hash(nom) % 4), true, jeton, options)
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
	var defil := ScrollContainer.new()
	defil.set_anchors_preset(Control.PRESET_FULL_RECT)
	defil.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(defil)
	var centre := CenterContainer.new()
	centre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	centre.size_flags_vertical = Control.SIZE_EXPAND_FILL
	defil.add_child(centre)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 10)
	centre.add_child(page)

	var titre := Label.new()
	titre.text = "ALÉAS"
	titre.add_theme_font_size_override("font_size", 40)
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(titre)
	var sous := Label.new()
	sous.text = "« Ce jeu ne raconte pas une histoire, il raconte la vôtre. »"
	sous.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sous.modulate = Color(1, 1, 1, 0.7)
	page.add_child(sous)

	var colonnes := HBoxContainer.new()
	colonnes.add_theme_constant_override("separation", 28)
	page.add_child(colonnes)
	var perso := VBoxContainer.new()
	perso.custom_minimum_size = Vector2(560, 0)
	perso.add_theme_constant_override("separation", 8)
	colonnes.add_child(perso)
	var jouer := VBoxContainer.new()
	jouer.custom_minimum_size = Vector2(400, 0)
	jouer.add_theme_constant_override("separation", 8)
	colonnes.add_child(jouer)

	# ---- colonne de gauche : le personnage
	_entete(perso, "Ton personnage")
	_pseudo = _champ(perso, "Nom", "Jehan")
	# apparence : composée (corps, cheveux, barbe… et les vêtements qu'on porte), ou une skin complète
	var ligne_mode := HBoxContainer.new()
	perso.add_child(ligne_mode)
	for m in [[true, "Composer mon personnage"], [false, "Skin complète"]]:
		var b := Button.new()
		b.text = m[1]
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func(): _mode_apparence(m[0]))
		ligne_mode.add_child(b)
		_boutons_mode.append(b)
	var ligne_skin := HBoxContainer.new()
	ligne_skin.add_theme_constant_override("separation", 10)
	perso.add_child(ligne_skin)
	_boite_composer = VBoxContainer.new()
	_boite_composer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne_skin.add_child(_boite_composer)
	_editeur = EditeurApparence.new(_derniere_apparence())
	_editeur.change.connect(_maj_apercu)
	_boite_composer.add_child(_editeur)
	var hasard := Button.new()
	hasard.text = "Au hasard"
	hasard.pressed.connect(func(): _editeur.fixer(Apparence.au_hasard()))
	_boite_composer.add_child(hasard)
	var note_app := _etiquette("Tu commences en sous-vêtements : les vêtements portés se voient. Si ce personnage existe déjà dans la partie, il garde son apparence.")
	note_app.add_theme_font_size_override("font_size", 11)
	_boite_composer.add_child(note_app)

	var choix_skin := VBoxContainer.new()
	choix_skin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne_skin.add_child(choix_skin)
	_boite_skin = choix_skin
	_skin = OptionButton.new()
	_skin.item_selected.connect(func(_i): _maj_apercu())
	choix_skin.add_child(_skin)
	_info_skin = _etiquette("")
	_info_skin.add_theme_font_size_override("font_size", 11)
	choix_skin.add_child(_info_skin)
	var boutons_skin := HBoxContainer.new()
	choix_skin.add_child(boutons_skin)
	if not OS.has_feature("web"):
		var ouvrir := Button.new()
		ouvrir.text = "Dossier des skins"
		ouvrir.tooltip_text = "Dépose tes PNG (64 x 64, ou HD 128/256) dans ce dossier, puis « Recharger »."
		ouvrir.pressed.connect(func(): OS.shell_open(Skins.creer_dossier_utilisateur()))
		boutons_skin.add_child(ouvrir)
	var recharger := Button.new()
	recharger.text = "Recharger"
	recharger.pressed.connect(_remplir_skins)
	boutons_skin.add_child(recharger)
	var note_skin := _etiquette("Une skin complète ne change pas avec les vêtements portés, l'âge ou l'alimentation.")
	note_skin.add_theme_font_size_override("font_size", 11)
	choix_skin.add_child(note_skin)
	_apercu = ApercuPerso.new(Vector2i(190, 330))
	_apercu.de_face()          # il regarde qui le compose (glisser pour le tourner)
	ligne_skin.add_child(_apercu)
	_remplir_skins()
	_mode_apparence(true)
	get_window().files_dropped.connect(_skin_deposee)

	_age = SpinBox.new()
	_age.min_value = 15
	_age.max_value = 60
	_age.value = 25
	_age.suffix = "ans"
	var ligne_age := HBoxContainer.new()
	var lab_age := _etiquette("Âge à la création (il vieillit avec les saisons)")
	lab_age.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne_age.add_child(lab_age)
	ligne_age.add_child(_age)
	perso.add_child(ligne_age)
	_construire_attributs(perso)

	# ---- colonne de droite : jouer
	_entete(jouer, "Jouer")
	jouer.add_child(_etiquette("Seul : le monde tourne sur ta machine, avec des robots pour voisins"))
	var ligne := HBoxContainer.new()
	jouer.add_child(ligne)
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

	_adresse = _champ(jouer, "Rejoindre un serveur (ws:// en local, wss:// en ligne)", "ws://127.0.0.1:%d" % Reseau.PORT)
	var compte := HBoxContainer.new()
	jouer.add_child(_etiquette("Compte (seulement si le serveur l'exige) : e-mail, mot de passe, service de comptes"))
	jouer.add_child(compte)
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
	jouer.add_child(_nakama)
	var rej := Button.new()
	rej.text = "Rejoindre"
	rej.pressed.connect(_rejoindre)
	jouer.add_child(rej)
	if OS.has_feature("pc"):
		var heb := Button.new()
		heb.text = "Héberger une partie sur ce PC (port %d)" % Reseau.PORT
		heb.pressed.connect(_heberger)
		jouer.add_child(heb)

	_statut = Label.new()
	_statut.autowrap_mode = TextServer.AUTOWRAP_WORD
	_statut.modulate = Color("e8c070")
	jouer.add_child(_statut)
	var aide := Label.new()
	aide.text = "ZQSD : marcher · Maj : courir · Espace : sauter · E : interagir · clic gauche : frapper ou bander l'arc · Tab : inventaire · F : artisanat · B : bâtir · P : mes parcelles · K : personnage, équipement et talents · M : carte · C : s'asseoir · G : émotes · la souris tourne la tête (Alt : la libérer) · Entrée : parler (/ch chuchoter, /c crier, /me action) · F3 : performances"
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD
	aide.modulate = Color(1, 1, 1, 0.5)
	aide.add_theme_font_size_override("font_size", 12)
	jouer.add_child(aide)


func _entete(parent: Control, t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 20)
	l.modulate = Color("e8d8a8")
	parent.add_child(l)


# ---------------------------------------------------------------- attributs (GDD v0.3 §2.3.1)
func _construire_attributs(parent: Control) -> void:
	var C: Dictionary = Donnees.attributs.creation
	_entete(parent, "Attributs")
	_reste_attributs = _etiquette("")
	parent.add_child(_reste_attributs)
	var grille := GridContainer.new()
	grille.columns = 4
	grille.add_theme_constant_override("h_separation", 10)
	grille.add_theme_constant_override("v_separation", 4)
	parent.add_child(grille)
	for id in Attributs.ORDRE:
		var def: Dictionary = Donnees.attributs.liste[id]
		var nom := Label.new()
		nom.text = def.nom
		nom.custom_minimum_size.x = 110
		nom.tooltip_text = def.description
		nom.mouse_filter = Control.MOUSE_FILTER_PASS
		grille.add_child(nom)
		var sb := SpinBox.new()
		sb.min_value = int(C.minimum)
		sb.max_value = int(C.maximum)
		sb.value = int(C.defaut[id])
		sb.tooltip_text = def.description
		sb.value_changed.connect(_attribut_change.bind(id))
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.focus_entered.connect(func(): _desc_attribut.text = "%s : %s" % [def.nom, def.description])
		sb.mouse_entered.connect(func(): _desc_attribut.text = "%s : %s" % [def.nom, def.description])
		grille.add_child(sb)
		_spins_attributs[id] = sb
	_desc_attribut = _etiquette("Survole un attribut pour savoir à quoi il sert.")
	_desc_attribut.add_theme_font_size_override("font_size", 12)
	_desc_attribut.custom_minimum_size.y = 34
	parent.add_child(_desc_attribut)
	var note := _etiquette("Ensuite, aucun point gratuit : les attributs montent par la pratique et baissent sans entretien (jamais sous ces valeurs de départ).")
	note.add_theme_font_size_override("font_size", 11)
	parent.add_child(note)
	_attribut_change(0.0, "")


func _total_attributs() -> int:
	var t := 0
	for id in _spins_attributs:
		t += int(_spins_attributs[id].value)
	return t


func _attribut_change(valeur: float, id: String) -> void:
	var capital := int(Donnees.attributs.creation.capital_total)
	if id != "" and _total_attributs() > capital:
		_spins_attributs[id].set_value_no_signal(valeur - (_total_attributs() - capital))
	var reste := capital - _total_attributs()
	_reste_attributs.text = "%d point%s à répartir sur %d (chaque attribut de %d à %d)" % [reste, "s" if reste > 1 else "", capital,
		int(Donnees.attributs.creation.minimum), int(Donnees.attributs.creation.maximum)]
	_reste_attributs.modulate = Color("e8c070") if reste > 0 else Color(1, 1, 1, 0.75)


func _repartition() -> Dictionary:
	var r := {}
	for id in _spins_attributs:
		r[id] = int(_spins_attributs[id].value)
	var arg := str(_arguments().get("attributs", ""))     # tests : --attributs force:6,agilite:2,…
	for paire in arg.split(",", false):
		var kv := paire.split(":")
		if kv.size() == 2 and r.has(kv[0]):
			r[kv[0]] = int(kv[1])
	return r


# ---------------------------------------------------------------- skins
func _remplir_skins() -> void:
	var avant := _skin_choisie() if _skin and _skin.item_count > 0 else ""
	_catalogue = Skins.catalogue()
	_skin.clear()
	for i in _catalogue.size():
		var e: Dictionary = _catalogue[i]
		_skin.add_item(e.nom if e.get("erreur", "") == "" else "%s — refusée" % e.nom)
		_skin.set_item_disabled(i, e.id == "")
	var choisi := _catalogue.map(func(e): return e.id).find(avant) if avant != "" else -1
	if choisi < 0 or _skin.is_item_disabled(choisi):
		choisi = 0
	_skin.selected = choisi
	var n_perso := _catalogue.filter(func(e): return e.source != "jeu").size()
	_info_skin.text = "%d skin%s perso trouvée%s%s" % [n_perso, "s" if n_perso > 1 else "", "s" if n_perso > 1 else "",
		"" if OS.has_feature("web") else " · glisse un PNG sur la fenêtre pour l'ajouter"]
	_maj_apercu()


func _skin_choisie() -> String:
	if _catalogue.is_empty() or _skin.selected < 0:
		return "voyageur"
	return str(_catalogue[_skin.selected].id)


func _selectionner_skin(id: String) -> void:
	var i := _catalogue.map(func(e): return e.id).find(id)
	if i >= 0:
		_skin.selected = i
		_maj_apercu()


## Glisser-déposer un PNG sur l'accueil : il est copié dans le dossier des skins et choisi.
func _skin_deposee(fichiers: PackedStringArray) -> void:
	for f in fichiers:
		if not f.to_lower().ends_with(".png"):
			continue
		var png := FileAccess.get_file_as_bytes(f)
		var v := Skins.verifier(png)
		if v[0] == "":
			_statut.text = "Skin refusée : %s." % v[1]
			continue
		Skins.creer_dossier_utilisateur()
		var dest := Skins.DOSSIER_UTILISATEUR.path_join(f.get_file())
		var sortie := FileAccess.open(dest, FileAccess.WRITE)
		if sortie:
			sortie.store_buffer(png)
			sortie.close()
		_remplir_skins()
		_selectionner_skin(v[0])
		_mode_apparence(false)
		_statut.text = "Skin ajoutée : %s." % f.get_file()


func _mode_apparence(composer: bool) -> void:
	_compose = composer
	_boutons_mode[0].set_pressed_no_signal(composer)
	_boutons_mode[1].set_pressed_no_signal(not composer)
	_boite_composer.visible = composer
	_boite_skin.visible = not composer
	_maj_apercu()


## Ce que le personnage portera : le code de l'apparence composée, ou l'identifiant de la skin complète.
func _apparence_choisie() -> String:
	return _editeur.code() if _compose else _skin_choisie()


## La dernière apparence composée sur ce PC est proposée de nouveau.
const FICHIER_APPARENCE := "user://apparence.txt"


func _derniere_apparence() -> Dictionary:
	var a := Apparence.decoder(FileAccess.get_file_as_string(FICHIER_APPARENCE).strip_edges()) if FileAccess.file_exists(FICHIER_APPARENCE) else {}
	return Apparence.genes(a) if not a.is_empty() else Apparence.defaut()


func _retenir_apparence() -> void:
	if not _compose:
		return
	var f := FileAccess.open(FICHIER_APPARENCE, FileAccess.WRITE)
	if f:
		f.store_string(_editeur.code())


func _maj_apercu() -> void:
	if _apercu == null:
		return
	if _compose and _apercu.perso and _apercu.perso.skin.begins_with(Apparence.PREFIXE):
		_apercu.perso.changer_skin(_editeur.code())
		return
	_apercu.montrer(Personnage.creer(_apparence_choisie(), ""))
	if _compose:
		return
	var e: Dictionary = _catalogue[_skin.selected] if _skin.selected >= 0 and _skin.selected < _catalogue.size() else {}
	if e.get("erreur", "") != "":
		_info_skin.text = "%s : %s" % [e.nom, e.erreur]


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
	var o := {"age": age, "attributs": _repartition()}
	_retenir_apparence()
	var skin := _apparence_choisie()
	if Skins.est_perso(skin) and Skins.octets.has(skin):
		o["skin_png"] = Skins.octets[skin]       # le serveur la vérifie et la transmet aux autres joueurs
	return o


func _jouer_local() -> void:
	Reseau.demarrer_local(_pseudo.text, _apparence_choisie(), int(_robots.value), "user://monde_local.json", _options())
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
	Reseau._preparer_client(_pseudo.text, _apparence_choisie(), false)
	Reseau.simulation.admin.roles[_pseudo.text.strip_edges().to_lower()] = "test"   # celui qui héberge est MJ de test
	Reseau.simulation.ajouter_joueur(1, _pseudo.text, _apparence_choisie(), false, "", _options())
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
	Reseau.rejoindre(adresse, _pseudo.text, _apparence_choisie(), false, jeton, _options())


func _aller_au_jeu() -> void:
	get_tree().change_scene_to_file("res://scenes/jeu.tscn")
