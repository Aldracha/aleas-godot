class_name Hud
extends CanvasLayer
## Interface en jeu : jauges, bourse, heure, panneaux (sac, personnage et talents, commerce, réserve),
## chat RP, messages, dialogues à choix, performances, commandes tactiles. Construite par code.

signal interagir
signal quitter
signal construire(recette: String)
signal poser_meuble(uid: int)

var carte: Carte                # carte (touche M)

const COULEURS := {"vie": Color("c0453a"), "faim": Color("c58b3a"), "soif": Color("3a8cc5"), "energie": Color("8bbf4a"), "endurance": Color("e0e0d0")}
const NOMS_JAUGES := {"vie": "Vie", "faim": "Faim", "soif": "Soif", "energie": "Énergie"}
const NOMS_BRANCHES := {"artisanat": "Artisanat", "environnement": "Environnement", "scientifique": "Scientifique", "physique": "Physique", "art": "Art"}

var etat: EtatClient
var _barres := {}
var _endurance: ProgressBar
var _heure: Label
var _bourse: Label
var _climat: Label
var _froid: Label
var _invent: Label
var _invite: Label
var _chat_log: RichTextLabel
var _chat_saisie: LineEdit
var _toast: Label
var _toast_t := 0.0
var _dialogue: PanelContainer
var _dialogue_texte: RichTextLabel
var _dialogue_choix: VBoxContainer
var _dialogue_lignes: Array = []
var _dialogue_options: Array = []
var _panneau: PanelContainer
var _panneau_liste: VBoxContainer
var _apercu: ApercuPerso          # personnage en 3D, à gauche de la fiche (K)
var _apercu_skin := ""
var arbre: ArbreCreation         # artisanat en arbre (F)
var cadastre: PanneauxCadastre   # registre, parcelles, bâtiments, comptoirs (lot 8)
signal arpenter
var _mode := ""                 # "sac", "batir", "perso", "menu", "commerce", "reserve"
var _commerce: Dictionary = {}
var _reserve_id := -1
var _branche := "environnement"
var _onglet_perso := "fiche"     # "fiche" ou "talents"
var _perf: Label
var _emotes: PanelContainer
var joystick: Joystick
## Émotes : libellé, commande de chat, clé côté serveur (Simulation.EMOTES)
const EMOTES := [["Saluer", "/saluer", "saluer"], ["S'incliner", "/incliner", "incliner"], ["Genou à terre", "/agenouiller", "agenouiller"],
	["S'allonger", "/allonger", "allonger"], ["Bras croisés", "/bras", "bras_croises"], ["Montrer du doigt", "/montrer", "montrer"],
	["Danser", "/danser", "danser"], ["À genoux", "/genoux", "a_genoux"], ["Mains jointes", "/mains", "mains_jointes"]]


func _init(p_etat: EtatClient) -> void:
	etat = p_etat
	layer = 5


func _ready() -> void:
	var racine := Control.new()
	racine.set_anchors_preset(Control.PRESET_FULL_RECT)
	racine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(racine)
	_jauges(racine)
	_bas(racine)
	_chat(racine)
	_panneaux(racine)
	_panneau_emotes(racine)
	if DisplayServer.is_touchscreen_available():
		_tactile(racine)
	etat.perso_change.connect(rafraichir_perso)
	rafraichir_perso()


# ---------------------------------------------------------------- construction de l'interface
func _style(fond := Color(0.08, 0.09, 0.08, 0.72)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.set_corner_radius_all(6)
	s.set_content_margin_all(8)
	return s


func _jauges(racine: Control) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style())
	p.position = Vector2(12, 12)
	racine.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	p.add_child(v)
	for k in NOMS_JAUGES:
		var h := HBoxContainer.new()
		var l := Label.new()
		l.text = NOMS_JAUGES[k]
		l.custom_minimum_size.x = 62
		l.add_theme_font_size_override("font_size", 13)
		h.add_child(l)
		var b := ProgressBar.new()
		b.custom_minimum_size = Vector2(150, 14)
		b.show_percentage = false
		b.max_value = 100
		var f := StyleBoxFlat.new()
		f.bg_color = COULEURS[k]
		f.set_corner_radius_all(3)
		b.add_theme_stylebox_override("fill", f)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0, 0, 0, 0.5)
		bg.set_corner_radius_all(3)
		b.add_theme_stylebox_override("background", bg)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(b)
		v.add_child(h)
		_barres[k] = b
	_endurance = ProgressBar.new()
	_endurance.custom_minimum_size = Vector2(212, 5)
	_endurance.show_percentage = false
	var fe := StyleBoxFlat.new()
	fe.bg_color = COULEURS.endurance
	_endurance.add_theme_stylebox_override("fill", fe)
	v.add_child(_endurance)
	_heure = Label.new()
	_heure.add_theme_font_size_override("font_size", 13)
	_heure.modulate = Color(1, 1, 1, 0.8)
	v.add_child(_heure)
	_climat = Label.new()
	_climat.add_theme_font_size_override("font_size", 13)
	_climat.modulate = Color(0.85, 0.92, 1.0, 0.85)
	v.add_child(_climat)
	_bourse = Label.new()
	_bourse.add_theme_font_size_override("font_size", 13)
	_bourse.modulate = Color("e8d090")
	v.add_child(_bourse)
	_froid = Label.new()
	_froid.add_theme_font_size_override("font_size", 14)
	_froid.visible = false
	v.add_child(_froid)


func _bas(racine: Control) -> void:
	_invite = _etiquette_centree(racine, Vector2(-330, -110), Vector2(660, 30), 18)
	_invent = _etiquette_centree(racine, Vector2(-380, -64), Vector2(760, 40), 14)
	_invent.autowrap_mode = TextServer.AUTOWRAP_WORD
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER)
	_toast.position = Vector2(-320, 60)
	_toast.size = Vector2(640, 30)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD
	_toast.add_theme_color_override("font_color", Color("f0b060"))
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.add_theme_font_size_override("font_size", 17)
	racine.add_child(_toast)
	_perf = Label.new()
	_perf.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_perf.position = Vector2(-250, 12)
	_perf.size = Vector2(238, 120)
	_perf.add_theme_font_size_override("font_size", 12)
	_perf.add_theme_stylebox_override("normal", _style())
	_perf.visible = OS.has_feature("web")
	racine.add_child(_perf)


func _etiquette_centree(racine: Control, pos: Vector2, taille: Vector2, police: int) -> Label:
	var l := Label.new()
	l.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	l.position = pos
	l.size = taille
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", police)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	racine.add_child(l)
	return l


func _chat(racine: Control) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(Color(0.05, 0.06, 0.05, 0.45)))
	p.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	p.position = Vector2(12, -300)
	p.size = Vector2(420, 200)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	racine.add_child(p)
	var v := VBoxContainer.new()
	p.add_child(v)
	_chat_log = RichTextLabel.new()
	_chat_log.bbcode_enabled = true
	_chat_log.scroll_following = true
	_chat_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chat_log.add_theme_font_size_override("normal_font_size", 13)
	_chat_log.add_theme_font_size_override("italics_font_size", 13)
	_chat_log.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(_chat_log)
	_chat_saisie = LineEdit.new()
	_chat_saisie.placeholder_text = "Parler… (/ch chuchoter, /c crier, /me action, /hrp hors jeu, /saluer…)"
	_chat_saisie.visible = false
	_chat_saisie.text_submitted.connect(_envoyer_chat)
	_chat_saisie.gui_input.connect(_tab_chat)
	v.add_child(_chat_saisie)


func _panneaux(racine: Control) -> void:
	_dialogue = PanelContainer.new()
	_dialogue.add_theme_stylebox_override("panel", _style(Color(0.06, 0.06, 0.1, 0.92)))
	_dialogue.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dialogue.position = Vector2(-340, -300)
	_dialogue.size = Vector2(680, 150)
	_dialogue.visible = false
	racine.add_child(_dialogue)
	var dv := VBoxContainer.new()
	_dialogue.add_child(dv)
	_dialogue_texte = RichTextLabel.new()
	_dialogue_texte.bbcode_enabled = true
	_dialogue_texte.fit_content = true
	_dialogue_texte.add_theme_font_size_override("normal_font_size", 16)
	dv.add_child(_dialogue_texte)
	_dialogue_choix = VBoxContainer.new()
	dv.add_child(_dialogue_choix)
	_dialogue.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and _dialogue_options.is_empty(): dialogue_suivant())

	carte = Carte.new(etat)
	carte.set_anchors_preset(Control.PRESET_CENTER)
	carte.position = Vector2(-300, -320)
	carte.visible = false
	racine.add_child(carte)

	_panneau = PanelContainer.new()
	_panneau.add_theme_stylebox_override("panel", _style(Color(0.08, 0.08, 0.07, 0.94)))
	_panneau.set_anchors_preset(Control.PRESET_CENTER)
	_panneau.position = Vector2(-300, -250)
	_panneau.size = Vector2(600, 500)
	_panneau.visible = false
	racine.add_child(_panneau)
	var cote := HBoxContainer.new()
	cote.add_theme_constant_override("separation", 14)
	_panneau.add_child(cote)
	_apercu = ApercuPerso.new()
	_apercu.visible = false
	cote.add_child(_apercu)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cote.add_child(sc)
	_panneau_liste = VBoxContainer.new()
	_panneau_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_panneau_liste)
	arbre = ArbreCreation.new(etat)
	arbre.set_anchors_preset(Control.PRESET_CENTER)
	arbre.position = Vector2(-530, -330)
	arbre.visible = false
	racine.add_child(arbre)
	cadastre = PanneauxCadastre.new(self)


## Roue d'émotes (touche G) : un clic = une émote ; la même émote une 2e fois l'arrête (genou, allongé, bras, danse).
func _panneau_emotes(racine: Control) -> void:
	_emotes = PanelContainer.new()
	_emotes.add_theme_stylebox_override("panel", _style(Color(0.08, 0.08, 0.07, 0.9)))
	_emotes.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_emotes.position = Vector2(-230, -170)
	_emotes.visible = false
	racine.add_child(_emotes)
	var v := VBoxContainer.new()
	_emotes.add_child(v)
	var t := Label.new()
	t.text = "Émotes (G)"
	t.modulate = Color("e8d090")
	v.add_child(t)
	for e in EMOTES:
		var b := Button.new()
		b.text = "%s   %s" % [e[0], e[1]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func():
			faire_emote(e[2])
			_emotes.visible = false)
		v.add_child(b)
	var assis := Button.new()
	assis.text = "S'asseoir / se lever   C"
	assis.alignment = HORIZONTAL_ALIGNMENT_LEFT
	assis.pressed.connect(func():
		Reseau.action("s_asseoir", 0)
		_emotes.visible = false)
	v.add_child(assis)


func basculer_emotes() -> void:
	_emotes.visible = not _emotes.visible


func faire_emote(cle: String) -> void:
	Reseau.action("emote", Simulation.EMOTES.keys().find(cle))


func _tactile(racine: Control) -> void:
	joystick = Joystick.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.position = Vector2(30, -230)
	joystick.size = Vector2(200, 200)
	racine.add_child(joystick)
	var boutons := VBoxContainer.new()
	boutons.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	boutons.position = Vector2(-150, -500)
	boutons.size = Vector2(130, 480)
	racine.add_child(boutons)
	for b in [["Agir", func(): interagir.emit()], ["Courir", func(): Reseau.entree_course = not Reseau.entree_course],
			["Sac", func(): basculer("sac")], ["Artisanat", func(): basculer("artisanat")], ["Bâtir", func(): basculer("batir")],
			["Perso", func(): basculer("perso")], ["Parler", ouvrir_chat], ["Émotes", basculer_emotes]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(130, 54)
		btn.add_theme_font_size_override("font_size", 20)
		btn.pressed.connect(b[1])
		boutons.add_child(btn)
	_chat_log.get_parent().get_parent().position = Vector2(12, -470)


# ---------------------------------------------------------------- mises à jour
func _process(delta: float) -> void:
	for k in _barres:
		_barres[k].value = lerpf(_barres[k].value, etat.jauges[k], 0.2)
		var critique: bool = etat.jauges[k] < 20 and k != "vie" or k == "vie" and etat.jauges[k] < 30
		_barres[k].modulate = Color(1, 1, 1, 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() / 250.0))) if critique else Color.WHITE
	_endurance.value = etat.jauges.endurance
	_endurance.visible = etat.jauges.endurance < 99.0
	var t := etat.temps_estime()
	var h := Regles.heure(t, etat.duree_jour)
	_heure.text = "Jour %d — %02d:%02d" % [Regles.jour(t, etat.duree_jour), int(h), int(fmod(h, 1.0) * 60)]
	var c := etat.climat
	if not c.is_empty():
		_climat.text = "%s, jour %d, an %d · %s · %d °C" % [Donnees.saisons.saisons[c.saison].nom, int(c.jour_saison), int(c.annee),
			Donnees.meteo.types[c.meteo].nom, roundi(float(c.air))]
	# la température ne s'affiche que quand elle compte (froid, grand froid, chaleur)
	var sens: String = etat.temperature[2] if etat.temperature.size() > 2 else ""
	_froid.visible = sens != ""
	if sens != "":
		var textes := {"froid": ["❄ Tu as froid", Color("9fd0ff")], "froid_extreme": ["❄ Grand froid : tu perds des forces", Color("6fb0ff")], "chaud": ["☀ Chaleur : tu as soif", Color("ffb060")]}
		_froid.text = "%s (%d °C ressentis)" % [textes[sens][0], roundi(float(etat.temperature[1]))]
		_froid.modulate = textes[sens][1] * Color(1, 1, 1, 0.65 + 0.35 * absf(sin(Time.get_ticks_msec() / 400.0)))
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
	if _perf.visible:
		_perf.text = "%d i/s · %.1f ms\nappels de dessin : %d\nobjets visibles : %d\nping : %s\njoueurs vus : %d\nrecalages : %d (max %.2f m)\nmémoire vidéo : %d Mo" % [
			Engine.get_frames_per_second(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			"local" if Reseau.est_serveur() else "%d ms" % Reseau.rtt_ms, etat.autres.size(), etat.corrections, etat.ecart_max,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576]


func invite(texte: String) -> void:
	_invite.text = texte


func rafraichir_perso() -> void:
	var parts := []
	for o in Inventaire.objets(etat.inventaire):
		parts.append("%s ×%d" % [Donnees.nom_objet(o), etat.inventaire[o]])
	_invent.text = "   ·   ".join(parts) if not parts.is_empty() else "(sac vide — Tab : inventaire · F : artisanat · B : bâtir · K : personnage · Échap : menu)"
	_bourse.text = "Bourse : %s\n%s" % [Donnees.monnaie(etat.bourse), texte_charge()]
	_bourse.modulate = Color.WHITE if etat.charge <= etat.capacite else (Color("ffc080") if etat.peut_courir else Color("ff9070"))
	if _panneau.visible and _mode in ["sac", "batir", "perso", "commerce", "reserve"]:
		_remplir()
	arbre.rafraichir()


func texte_charge() -> String:
	var t := ("Charge : %s / %s kg" % [str(snappedf(etat.charge, 0.1)), str(snappedf(etat.capacite, 0.1))]).replace(".", ",")
	return t + ("" if etat.charge <= etat.capacite else (" — trop lourd, tu ralentis" if etat.peut_courir else " — tu ne peux plus courir"))


static func _kg(v: float) -> String:
	return (str(snappedf(v, 0.01)) + " kg").replace(".", ",")


func toast(texte: String) -> void:
	_toast.text = texte
	_toast_t = 3.0


func journal(bbcode: String) -> void:
	_chat_log.append_text(bbcode + "\n")


func afficher_evenement(ev: Dictionary) -> void:
	match ev.t:
		"chat":
			var nom := _echapper(ev.nom)
			var texte := _echapper(ev.texte)
			match ev.mode:
				"emote":
					journal("[i][color=#d8c8f0]* %s %s[/color][/i]" % [nom, texte])
				"crier":
					journal("[color=#ffd080][b]%s crie :[/b] %s[/color]" % [nom, texte])
				"hrp":
					journal("[color=#8a8a8a]((HRP) %s : %s)[/color]" % [nom, texte])
				"chuchoter":
					journal("[i][color=#9fb4c8]%s chuchote : %s[/color][/i]" % [nom, texte])
				"chuchotement_vu":
					journal("[i][color=#7f8a94]* %s chuchote quelque chose, trop bas pour que tu entendes.[/color][/i]" % nom)
				_:
					journal("[b]%s :[/b] %s" % [nom, texte])
		"message":
			if ev.genre == "voix":
				journal("[i][color=#e8d090]%s[/color][/i]" % _echapper(ev.texte))
			elif ev.genre == "mj":
				journal("[color=#ff9cf0][MJ] %s[/color]" % _echapper(ev.texte))
				if _mode == "mj" and _panneau.visible:
					_panneau.set_meta("mj_reponse", ev.texte)
					_remplir()
			else:
				journal("[color=#c8c8c0]%s[/color]" % _echapper(ev.texte))
		"refus":
			toast(ev.texte)
		"peche":
			if ev.etat == "lance":
				toast("Ligne à l'eau… attends que ça morde, puis E.")
			elif ev.etat == "touche":
				toast("ÇA MORD ! Appuie sur E !")
		"identite":
			journal("[color=#a0d0a0]Tu connais désormais le nom de %s.[/color]" % _echapper(ev.nom))
		"arrivee":
			if not ev.get("pnj", false) and not str(ev.get("skin", "")).begins_with("bete_") and not str(ev.get("skin", "")).begins_with("bandit"):
				journal("[color=#808080]Quelqu'un arrive dans la vallée.[/color]")
		"dialogue":
			_dialogue_lignes = ev.lignes.duplicate()
			_dialogue_options = ev.get("choix", [])
			_dialogue_texte.set_meta("qui", ev.qui)
			dialogue_suivant()
		"commerce":
			_commerce = ev
			_ouvrir("commerce")
		"cadastre", "batiment", "comptoir", "parcelle", "parcelle_retiree", "structure":
			cadastre.evenement(ev)
		"eleveuse":
			_ouvrir("eleveuse")
		"barbier":
			_barbier = ev
			_ouvrir("barbier")
		"bete_ui":
			_panneau.set_meta("bete", ev)
			_ouvrir("bete")
		"reserve":
			_reserve_id = int(ev.id)
			_panneau.set_meta("reserve", ev)
			_ouvrir("reserve")
		"reserve_maj":
			if _mode == "reserve" and int(ev.id) == _reserve_id and _panneau.visible:
				_remplir()


static func _echapper(t: String) -> String:
	return t.replace("[", "(").replace("]", ")")


# ---------------------------------------------------------------- dialogues (avec choix)
## Une fenêtre du jeu est ouverte (la souris lui revient, la molette aussi).
func ui_ouverte() -> bool:
	return _panneau.visible or arbre.visible or _dialogue.visible or _emotes.visible or carte.visible or _chat_saisie.visible


func dialogue_ouvert() -> bool:
	return _dialogue.visible


func dialogue_suivant() -> void:
	for c in _dialogue_choix.get_children():
		c.queue_free()
	if _dialogue_lignes.is_empty():
		_dialogue.visible = false
		return
	_dialogue.visible = true
	var ligne: String = _dialogue_lignes.pop_front()
	var fin := _dialogue_lignes.is_empty()
	var suite := "" if fin and not _dialogue_options.is_empty() else "\n[right][color=#808080][font_size=12]E ou clic : %s[/font_size][/color][/right]" % ("fermer" if fin else "suite")
	_dialogue_texte.text = "[color=#b0b8ff][b]%s[/b][/color]\n%s%s" % [_echapper(_dialogue_texte.get_meta("qui")), _echapper(ligne), suite]
	if fin and not _dialogue_options.is_empty():
		for c in _dialogue_options:
			var b := Button.new()
			b.text = c.texte
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.pressed.connect(func():
				_dialogue.visible = false
				_dialogue_options = []
				Reseau.action_ext(c.type, c.args))
			_dialogue_choix.add_child(b)
		var fermer := Button.new()
		fermer.text = "Au revoir"
		fermer.alignment = HORIZONTAL_ALIGNMENT_LEFT
		fermer.pressed.connect(func():
			_dialogue.visible = false
			_dialogue_options = [])
		_dialogue_choix.add_child(fermer)


# ---------------------------------------------------------------- chat
func chat_ouvert() -> bool:
	return _chat_saisie.visible and _chat_saisie.has_focus()


func ouvrir_chat() -> void:
	_chat_saisie.visible = true
	_chat_saisie.grab_focus()


## Tab dans le chat : autocomplétion des commandes (/mj et ses arguments, émotes).
func _tab_chat(ev: InputEvent) -> void:
	_tab_champ(_chat_saisie, ev)


func _tab_champ(champ: LineEdit, ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed and ev.keycode == KEY_TAB):
		return
	champ.accept_event()
	var texte := champ.text
	var ajoute := not texte.begins_with("/")             # le champ du panneau MJ accepte « donner … » sans « /mj »
	if ajoute:
		texte = "/mj " + texte
	var noms := [etat.pseudo]
	for oid in etat.autres:
		var n: String = str(etat.autres[oid].nom)
		if n != "Inconnu(e)" and not n.begins_with("Garde de") and not n in noms:
			noms.append(n)
	var r := Completion.completer(texte, noms)
	champ.text = str(r.texte).trim_prefix("/mj ") if ajoute else str(r.texte)
	champ.caret_column = champ.text.length()
	if r.choix.size() > 1:
		toast("  ".join(r.choix.slice(0, 16)) + ("  …" if r.choix.size() > 16 else ""))


func _envoyer_chat(t: String) -> void:
	t = t.strip_edges()
	_chat_saisie.text = ""
	_chat_saisie.visible = false
	_chat_saisie.release_focus()
	if t == "":
		return
	for e in EMOTES:
		if t == e[1] or t.begins_with(e[1] + " "):
			faire_emote(e[2])
			return
	if t == "/assis":
		Reseau.action("s_asseoir", 0)
		return
	if t == "/mj" or t.begins_with("/mj "):
		Reseau.chat("mj", t)
		return
	var mode := "dire"
	for pref in [["/me ", "emote"], ["/ch ", "chuchoter"], ["/chuchoter ", "chuchoter"], ["/c ", "crier"], ["/hrp ", "hrp"]]:
		if t.begins_with(pref[0]):
			mode = pref[1]
			t = t.substr(pref[0].length())
	Reseau.chat(mode, t)


# ---------------------------------------------------------------- panneaux
## Carte (touche M) : il en faut une dans le sac. Dans la capitale, on ouvre celle de la ville si on l'a.
func basculer_carte(yaw: float) -> void:
	if carte.visible:
		carte.visible = false
		return
	var cs := Carte.cartes_possedees(etat.inventaire)
	if cs.is_empty():
		toast("Tu n'as pas de carte. La marchande en vend (capitale, vallée).")
		return
	var dedans := Vector2(etat.pos.x, etat.pos.z).distance_to(Capitale.centre()) < float(Donnees.capitale.get("rayon", 0.0)) + 10.0
	carte.set_meta("yaw", yaw)
	carte.ouvrir("ville" if "ville" in cs and (dedans or not "region" in cs) else "region")
	carte.visible = true


## Un champ de texte du panneau a le focus (lettre) : les touches écrivent, elles ne font pas marcher.
func saisie_en_cours() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return _panneau.visible and (f is LineEdit or f is TextEdit)


func carte_ouverte() -> bool:
	return carte.visible


## Réticule au centre (arc en main) : il se resserre à mesure qu'on bande l'arc. bande < 0 : caché.
var _reticule: Control
var _bande := -1.0

func reticule(bande: float) -> void:
	if _reticule == null:
		_reticule = Control.new()
		_reticule.set_anchors_preset(Control.PRESET_CENTER)
		_reticule.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_reticule.draw.connect(func():
			if _bande < 0.0:
				return
			var e := lerpf(17.0, 5.0, _bande)
			var c := Color(1, 1, 1, 0.85) if _bande < 1.0 else Color("f0d060")
			for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_reticule.draw_line(d * e, d * (e + 7.0), Color(0, 0, 0, 0.5), 4.0)
				_reticule.draw_line(d * e, d * (e + 7.0), c, 2.0)
			_reticule.draw_circle(Vector2.ZERO, 1.6, c))
		_panneau.get_parent().add_child(_reticule)
		_panneau.get_parent().move_child(_reticule, 0)
	if bande != _bande:
		_bande = bande
		_reticule.queue_redraw()


## Bandeau en haut de l'écran : la parcelle où l'on est (touche P).
var _bandeau: Label

func bandeau(texte: String) -> void:
	if _bandeau == null:
		_bandeau = Label.new()
		_bandeau.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_bandeau.position = Vector2(-400, 16)
		_bandeau.size = Vector2(800, 30)
		_bandeau.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_bandeau.add_theme_font_size_override("font_size", 17)
		_bandeau.add_theme_constant_override("outline_size", 6)
		_bandeau.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
		_panneau.get_parent().add_child(_bandeau)
		_panneau.get_parent().move_child(_bandeau, 0)
	_bandeau.text = texte


func panneau_ouvert() -> bool:
	return _panneau.visible or arbre.visible


func fermer_panneau() -> void:
	_panneau.visible = false
	arbre.fermer()
	_mode = ""


func basculer(mode: String) -> void:
	if mode == "artisanat":
		var ouvert := arbre.visible
		fermer_panneau()
		if not ouvert:
			_mode = "artisanat"
			arbre.ouvrir()
		return
	arbre.fermer()
	if mode == "mj" and etat.role == "joueur":
		toast("Le mode MJ est réservé aux maîtres du jeu.")
		return
	if _panneau.visible and _mode == mode:
		fermer_panneau()
	else:
		_ouvrir(mode)


func _ouvrir(mode: String) -> void:
	_mode = mode
	_panneau.visible = true
	_remplir()


## La fiche (K) est plus large : le personnage en 3D est à gauche.
func _cadrer() -> void:
	var fiche := (_mode == "perso" and _onglet_perso == "fiche") or _mode == "barbier"
	_apercu.visible = fiche
	var taille := Vector2(860, 540) if fiche else Vector2(620, 520)
	if _panneau.size != taille:
		_panneau.custom_minimum_size = taille
		_panneau.size = taille
		_panneau.position = _panneau.get_parent_area_size() * 0.5 - taille * 0.5
	if fiche:
		if _mode == "barbier":
			_apercu_skin = ""
			return
		if _apercu_skin == "":
			_apercu.de_face()          # retour du miroir : on revoit tout le personnage
		if _apercu.perso == null or _apercu_skin != _ma_skin():
			_apercu_skin = _ma_skin()
			_apercu.montrer(Personnage.creer(_ma_skin(), ""))
		_apercu.perso.tenir(str(etat.equipement.get("main", {}).get("o", "")))


func _remplir() -> void:
	for c in _panneau_liste.get_children():
		c.queue_free()
	_cadrer()
	match _mode:
		"sac":
			_remplir_sac()
		"batir":
			_remplir_batir()
		"menu":
			_remplir_menu()
		"registre", "miennes", "prevot", "parcelle", "batiment", "comptoir":
			cadastre.remplir(_mode)
		"eleveuse":
			_remplir_eleveuse()
		"barbier":
			_remplir_barbier()
		"bete":
			_remplir_bete()
		"perso":
			_remplir_perso()
		"commerce":
			_remplir_commerce()
		"reserve":
			_remplir_reserve()
		"mj":
			_remplir_mj()
		"ecrire":
			_remplir_ecrire()


## Écrire une lettre (un parchemin) : destinataire, texte, cachet.
func _remplir_ecrire() -> void:
	_titre("Écrire une lettre (%d parchemin(s))" % int(etat.inventaire.get("Item_Parchemin", 0)))
	var dest := LineEdit.new()
	dest.placeholder_text = "Nom du destinataire (son personnage)"
	dest.max_length = 24
	_panneau_liste.add_child(dest)
	var texte := TextEdit.new()
	texte.placeholder_text = "Ta lettre…"
	texte.custom_minimum_size = Vector2(560, 260)
	texte.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_panneau_liste.add_child(texte)
	var cachet := CheckBox.new()
	cachet.text = "Cacheter (on verra si quelqu'un l'a ouverte)"
	cachet.button_pressed = true
	_panneau_liste.add_child(cachet)
	var compteur := Label.new()
	var maxi_c := int(Donnees.courrier.get("reglages", {}).get("longueur_max", 900))
	compteur.text = "0 / %d" % maxi_c
	texte.text_changed.connect(func(): compteur.text = "%d / %d" % [texte.text.length(), maxi_c])
	_panneau_liste.add_child(compteur)
	var b := Button.new()
	b.text = "Écrire et plier la lettre"
	b.pressed.connect(func():
		Reseau.action_ext("ecrire_lettre", [dest.text, texte.text.left(maxi_c), cachet.button_pressed])
		fermer_panneau())
	_panneau_liste.add_child(b)
	dest.grab_focus.call_deferred()


func _remplir_sac() -> void:
	_titre("Inventaire — %s" % Donnees.monnaie(etat.bourse))
	var barre := ProgressBar.new()
	barre.max_value = maxf(etat.capacite, 0.1)
	barre.value = etat.charge
	barre.show_percentage = false
	barre.custom_minimum_size.y = 8
	barre.modulate = Color("90c870") if etat.charge <= etat.capacite else Color("f08050")
	_panneau_liste.add_child(barre)
	var porte := []
	for place in ["ceinture", "dos"]:
		var ep: Dictionary = etat.equipement.get(place, {})
		if not ep.is_empty():
			porte.append(Donnees.nom_objet(ep.o).to_lower())
	_ligne("%s · %s" % [texte_charge(), "tu portes : " + ", ".join(porte) if not porte.is_empty() else "les mains et les poches : une ceinture ou un sac permet de porter plus"], []).modulate = Color(1, 1, 1, 0.75)
	var cles := Donnees.objets.keys()
	if Inventaire.objets(etat.inventaire).is_empty():
		_ligne("Rien pour l'instant.", [])
	var proche := _joueur_proche()
	for o in Inventaire.objets(etat.inventaire):
		if Inventaire.est_unique(o):
			continue
		var def: Dictionary = Donnees.objets.get(o, {})
		var idx := cles.find(o)
		var boutons := []
		if def.has("faim") or def.has("soif"):
			boutons.append(["Consommer", func(): Reseau.action("manger", idx)])
		if o == "Item_Parchemin":
			boutons.append(["Écrire…", func(): _ouvrir("ecrire")])
		if o == "Item_Registre_Prevot":
			boutons.append(["Consulter", func(): Reseau.action_ext("cad_ouvrir", ["prevot", ""])])
		if def.has("carte"):
			boutons.append(["Ouvrir", func():
				fermer_panneau()
				carte.set_meta("yaw", 0.0)
				carte.ouvrir(str(def.carte))
				carte.visible = true])
		if proche >= 0:
			boutons.append(["Donner 1", func(): Reseau.action_ext("donner", [proche, idx, 1])])
		var n_o := int(etat.inventaire[o])
		boutons.append(["Poser 1", func(): Reseau.action_ext("lacher", [o, -1, 1])])
		if n_o > 1:
			boutons.append(["Tout", func(): Reseau.action_ext("lacher", [o, -1, n_o])])
		_ligne("%s ×%d   (%s)" % [Donnees.nom_objet(o), n_o, _kg(float(def.get("poids", 0.0)) * n_o)], boutons)
	# objets uniques : un par ligne, avec leur qualité et leur usure
	for e in Inventaire.exemplaires(etat.inventaire):
		_ligne_exemplaire(e, proche)
	_ligne("Fabriquer : F · bâtir : B · équiper et se voir : K", []).modulate.a = 0.55


## Bâtir (touche B) : postes et abris, puis les plans de bâtiments (chantiers).
func _remplir_batir() -> void:
	_titre("Installer")
	var rk := Donnees.recettes.keys()
	for r in rk:
		var rec: Dictionary = Donnees.recettes[r]
		if rec.has("place"):
			_ligne_recette(r, rec, ["Placer…", func():
				fermer_panneau()
				construire.emit(r)])
	_titre("Plans (chantier : on dépose les matériaux, puis on bâtit, avec ses ouvriers)")
	for e in Inventaire.exemplaires(etat.inventaire, "Item_Plan"):
		var ref := "u:%d" % int(e.u)
		var b := Batiments.bilan(e.plan)
		_ligne("%s — environ %d h de travail (plan dessiné, dans ton sac)" % [Inventaire.decrire(e), roundi(float(b.travail) * float(Donnees.construction.reglages.facteur_duree))],
			[["Poser…", func():
				fermer_panneau()
				construire.emit("plan:" + ref)]])
	for pid in Donnees.construction.plans:
		var P: Dictionary = Donnees.construction.plans[pid]
		if P.get("ville", false):
			continue          # bâtiments de la capitale : pas dans la liste des joueurs
		var mats := []
		for o in P.materiaux:
			mats.append("%d %s" % [int(P.materiaux[o]), Donnees.nom_objet(o).to_lower()])
		var heures := float(P.travail) * float(Donnees.construction.reglages.facteur_duree)
		var l := _ligne("%s — %s\n%d x %d m · %s · environ %d h de travail" % [P.nom, P.description, int(P.w) * 2, int(P.d) * 2, ", ".join(mats), roundi(heures)],
			[["Poser…", func():
				fermer_panneau()
				construire.emit("plan:" + pid)]])
		l.tooltip_text = "Un ouvrier travaille %d h par jour de jeu (1 jour de jeu = 20 minutes)." % roundi(float(Donnees.construction.reglages.fin_journee) - float(Donnees.construction.reglages.debut_journee))


## Lot 7 : les bêtes à vendre chez l'éleveuse.
func _remplir_eleveuse() -> void:
	_titre("Bêtes à vendre — tu as %s" % Donnees.monnaie(etat.bourse))
	for e in Donnees.elevage.especes:
		var D: Dictionary = Donnees.elevage.especes[e]
		var infos := []
		if D.has("produit"):
			infos.append(Donnees.nom_objet(D.produit.objet).to_lower())
		if D.has("monture"):
			infos.append("se monte")
		if D.has("trait"):
			infos.append("tire une carriole")
		if D.get("garde", false):
			infos.append("donne l'alerte")
		infos.append("%s place(s) d'enclos" % str(D.place).trim_suffix(".0").replace(".", ",") if float(D.place) > 0.0 else "vit sans enclos")
		var b := []
		if etat.bourse >= int(D.prix):
			if D.get("sterile", false):
				b.append(["Acheter", func(): Reseau.action_ext("elv_acheter", [e, "m"])])
			else:
				b.append(["Femelle", func(): Reseau.action_ext("elv_acheter", [e, "f"])])
				b.append(["Mâle", func(): Reseau.action_ext("elv_acheter", [e, "m"])])
		_ligne("%s — %s\n%s" % [D.nom, Donnees.monnaie(int(D.prix)), " · ".join(infos)], b)
	_ligne("Une bête achetée te suit : mène-la jusqu'à ton enclos (B pour en bâtir un, sur ta parcelle), puis E.", []).modulate.a = 0.6


## Lot 4 : le miroir de la barbière (coupe, couleur, barbe, sourcils), ou tout le personnage (/mj miroir).
var _barbier := {}


func _remplir_barbier() -> void:
	var tout: bool = _barbier.get("tout", false)
	_titre("Toute ton apparence" if tout else "Devant le miroir — tu as %s" % Donnees.monnaie(etat.bourse))
	var avant := Apparence.decoder(str(_barbier.code))
	var ed := EditeurApparence.new(avant, EditeurApparence.TOUT if tout else EditeurApparence.BARBIER)
	_panneau_liste.add_child(ed)
	var l := _ligne("", [["Valider", func():
		Reseau.action_ext("app_changer", [ed.code()])
		fermer_panneau()]])
	var maj := func():
		var cout := 0 if tout else Allure.prix(avant, ed.a)
		(l.get_child(0) as Label).text = "Gratuit, et une seule fois." if tout else ("Rien de changé." if cout == 0 else "Prix : %s%s" % [Donnees.monnaie(cout), "" if cout <= etat.bourse else " (tu n'as pas assez)"])
		(l.get_child(1) as Button).disabled = not tout and (cout == 0 or cout > etat.bourse)
		if _apercu.perso:
			_apercu.perso.changer_skin(ed.code())
	_apercu.montrer(Personnage.creer(ed.code(), ""))
	_apercu.de_face(not tout)
	ed.change.connect(maj)
	maj.call()


## Renommer ou abattre une bête.
func _remplir_bete() -> void:
	var ev: Dictionary = _panneau.get_meta("bete", {})
	if ev.quoi == "nommer":
		_titre("Un nouveau nom pour %s" % ev.nom)
		var l := LineEdit.new()
		l.text = ev.nom
		l.max_length = 16
		_panneau_liste.add_child(l)
		_ligne("", [["Donner ce nom", func():
			Reseau.action_ext("elv_nommer", [int(ev.id), l.text])
			fermer_panneau()]])
		l.grab_focus.call_deferred()
	else:
		_titre("Abattre %s ?" % ev.nom)
		_ligne("On récupère la viande, le cuir ou les plumes. Il faut un couteau. C'est définitif.", [["Abattre", func():
			Reseau.action_ext("elv_abattre", [int(ev.id)])
			fermer_panneau()], ["Non", fermer_panneau]])


## Menu (Échap) : les touches, se reposer, quitter.
const TOUCHES := [["Tab", "inventaire", "sac"], ["F", "artisanat", "artisanat"], ["B", "bâtir", "batir"], ["K", "personnage, équipement et talents", "perso"]]

func _remplir_menu() -> void:
	_titre("Menu")
	for t in TOUCHES:
		_ligne("%s (%s)" % [str(t[1]).capitalize().left(1) + str(t[1]).substr(1), t[0]], [["Ouvrir", func(): basculer(t[2])]])
	_titre("Commandes")
	for l in ["ZQSD : marcher · Maj : courir · Espace : sauter · C : s'asseoir ou se relever", "Clic : frapper ce qu'on a devant soi ; avec un arc, maintenir pour bander, relâcher pour tirer", "E : agir sur ce qu'on regarde · G : émotes · M : cartes · P : limites des parcelles",
			"Entrée : parler (/ch chuchoter, /c crier, /me action, /hj hors jeu)", "Alt (maintenu) : libérer la souris · F3 : performances"]:
		_ligne(l, [])
	_titre("")
	_ligne("Se reposer (l'énergie revient plus vite assis, près d'un feu ou sous un toit)", [["Se lever" if etat.assis else "S'asseoir", func(): Reseau.action("s_asseoir", 0)]])
	_ligne("Quitter la vallée (retour à l'accueil)", [["Quitter", func(): quitter.emit()]])


func _ligne_exemplaire(e: Dictionary, proche := -1) -> void:
	var def: Dictionary = Donnees.objets.get(e.o, {})
	var uid := int(e.u)
	var boutons := []
	if def.has("emplacement"):
		boutons.append(["Équiper", func(): Reseau.action_ext("equiper", [uid])])
	if e.o == "Item_Out_Chaine":
		boutons.append(["Arpenter…", func():
			fermer_panneau()
			arpenter.emit()])
	if e.has("lettre"):
		boutons.append(["Lire", func():
			fermer_panneau()
			Reseau.action_ext("lire_lettre", [uid])])
	if def.has("meuble"):
		boutons.append(["Poser…", func():
			fermer_panneau()
			poser_meuble.emit(uid)])
	if (float(e.get("m", 0)) > 0 and float(e.d) < float(e.m)) or e.get("abime", false):
		boutons.append(["Réparer", func(): Reseau.action_ext("reparer", [uid])])
	if proche >= 0:
		var idx := Donnees.objets.keys().find(e.o)
		boutons.append(["Donner", func(): Reseau.action_ext("donner", [proche, idx, 1])])
	if _mode == "sac":
		boutons.append(["Poser à terre", func(): Reseau.action_ext("lacher", ["", uid, 1])])
	var l := _ligne(Inventaire.decrire(e), boutons)
	l.modulate = _couleur_qualite(e.q)


static func _couleur_qualite(q: String) -> Color:
	return {"grossiere": Color("b8b0a0"), "correcte": Color.WHITE, "bonne": Color("b0e8a0"), "belle": Color("a0c8ff"), "exceptionnelle": Color("f0c860")}.get(q, Color.WHITE)


## Ouvre la fabrication d'un poste de travail (touche E devant un établi, un billot, un métier à tisser).
func ouvrir_poste(type: String) -> void:
	fermer_panneau()
	_mode = "artisanat"
	arbre.ouvrir(type)


func _ligne_recette(_id: String, rec: Dictionary, bouton: Array, pres := true) -> void:
	var ok := pres
	var ing := []
	for o in rec.ingredients:
		var a := int(etat.inventaire.get(o, 0))
		ok = ok and a >= int(rec.ingredients[o])
		ing.append("%s %d/%d" % [Donnees.nom_objet(o).to_lower(), a, int(rec.ingredients[o])])
	var info := "%s — %s" % [rec.nom, ", ".join(ing)]
	if rec.has("station"):
		info += " (près d'un feu)"
	if rec.has("outil"):
		var a_outil: bool = Inventaire.exemplaires(etat.inventaire).any(func(e): return Donnees.objets[e.o].get("outil", "") == rec.outil) \
			or Donnees.objets.get(etat.equipement.get("main", {}).get("o", ""), {}).get("outil", "") == rec.outil
		ok = ok and a_outil
		info += " · outil : %s%s" % [rec.outil, "" if a_outil else " (manquant)"]
	if rec.get("qualite", false):
		info += " · qualité selon ton niveau"
	if rec.has("talent"):
		var a_talent: bool = rec.talent in etat.talents
		ok = ok and a_talent
		info += " · talent : %s%s" % [Donnees.nom_talent(rec.talent), "" if a_talent else " (à débloquer)"]
	_ligne(info, [bouton] if ok else [])


func _remplir_perso() -> void:
	var haut := HBoxContainer.new()
	for o in [["fiche", "Fiche et équipement"], ["talents", "Talents (%d pt)" % etat.points]]:
		var bt := Button.new()
		bt.text = o[1]
		bt.toggle_mode = true
		bt.button_pressed = _onglet_perso == o[0]
		bt.pressed.connect(func():
			_onglet_perso = o[0]
			_remplir())
		haut.add_child(bt)
	_panneau_liste.add_child(haut)
	if _onglet_perso == "fiche":
		_remplir_fiche()
	else:
		_remplir_talents()


func _remplir_fiche() -> void:
	var R: Dictionary = Donnees.regles
	_titre(etat.pseudo)
	_ligne("Âge : %d ans%s" % [etat.age, {"jeune": " (jeune : apprend un peu plus vite)", "ancien": " (ancien : un peu moins d'endurance)"}.get(etat.age_tranche, "")], [])
	if etat.temperature.size() > 2:
		_ligne("Température : %d °C dans l'air, %d °C ressentis%s" % [roundi(float(etat.temperature[0])), roundi(float(etat.temperature[1])),
			{"froid": " — tu as froid", "froid_extreme": " — grand froid !", "chaud": " — tu as chaud"}.get(etat.temperature[2], "")], [])
	_section_attributs()
	_ligne("Bourse : %s" % Donnees.monnaie(etat.bourse), [])
	_ligne_reputation()
	_ligne("Karma : %s (%d)" % [Donnees.titre_seuil(R.karma.titres, etat.karma), int(etat.karma)], [])
	_titre("Équipement")
	var chaleur := 0.0
	var protection := 0.0
	for place in Donnees.equipement.emplacements:
		var e: Dictionary = etat.equipement.get(place, {})
		var nom_place: String = Donnees.equipement.emplacements[place]
		if e.is_empty():
			var l := _ligne("%s : —" % nom_place, [])
			l.modulate = Color(1, 1, 1, 0.5)
			continue
		var def: Dictionary = Donnees.objets.get(e.o, {})
		chaleur += float(def.get("chaleur", 0))
		protection += float(def.get("protection", 0))
		var boutons := [["Retirer", func(): Reseau.action_ext("desequiper", [place])]]
		if float(e.get("m", 0)) > 0 and float(e.d) < float(e.m):
			boutons.append(["Réparer", func(): Reseau.action_ext("reparer", [int(e.u)])])
		var l := _ligne("%s : %s" % [nom_place, Inventaire.decrire(e)], boutons)
		l.modulate = _couleur_qualite(e.q)
	_ligne("Chaleur des vêtements : +%d °C · protection : %d" % [int(chaleur), int(protection)], [])
	var equipables := Inventaire.exemplaires(etat.inventaire).filter(func(e): return Donnees.objets.get(e.o, {}).has("emplacement"))
	if not equipables.is_empty():
		_titre("Dans le sac, à équiper")
		for e in equipables:
			_ligne_exemplaire(e)
	if not etat.villageois.is_empty():
		_titre("Mon foyer")
		for v in etat.villageois:
			var metier: String = Donnees.village.metiers.get(v.metier, {}).get("nom", "sans métier")
			_ligne("%s — %s, humeur %d/100" % [v.nom, metier, int(v.humeur)], [])


## GDD §2.3.1 : les 7 attributs, avec le progrès vers le niveau suivant (ils montent par la pratique
## et s'érodent sans entretien, jamais sous les points de base choisis à la création).
func _section_attributs() -> void:
	if etat.attributs.is_empty():
		return
	var total := 0
	for id in etat.attributs:
		total += int(etat.attributs[id].n)
	_titre("Attributs — total %d / %d" % [total, int(Donnees.attributs.plafond_total)])
	for id in Attributs.ORDRE:
		var a: Dictionary = etat.attributs.get(id, {})
		if a.is_empty():
			continue
		var def: Dictionary = Donnees.attributs.liste[id]
		var h := HBoxContainer.new()
		h.tooltip_text = def.description
		var nom := Label.new()
		nom.text = "%s %d" % [def.nom, int(a.n)]
		nom.custom_minimum_size.x = 130
		nom.add_theme_font_size_override("font_size", 14)
		nom.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(nom)
		var barre := ProgressBar.new()
		barre.max_value = 1.0
		barre.value = float(a.p)
		barre.show_percentage = false
		barre.custom_minimum_size = Vector2(110, 10)
		barre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		barre.mouse_filter = Control.MOUSE_FILTER_PASS
		var fond := StyleBoxFlat.new()
		fond.bg_color = Color(1, 1, 1, 0.12)
		fond.set_corner_radius_all(3)
		var plein := StyleBoxFlat.new()
		plein.bg_color = Color("c8a860")
		plein.set_corner_radius_all(3)
		barre.add_theme_stylebox_override("background", fond)
		barre.add_theme_stylebox_override("fill", plein)
		h.add_child(barre)
		var info := Label.new()
		var effectif := int(a.get("e", a.n))
		info.text = " %d %%  · base %d%s" % [roundi(float(a.p) * 100.0), int(a.b), "" if effectif == int(a.n) else "  · effectif %d ✦" % effectif]
		info.add_theme_font_size_override("font_size", 12)
		info.modulate = Color(1, 1, 1, 0.7) if effectif == int(a.n) else Color("f0e0a0")
		info.mouse_filter = Control.MOUSE_FILTER_PASS
		h.add_child(info)
		_panneau_liste.add_child(h)


## Réputation : une ligne par faction (noms provisoires, en attendant le lore), puis la foi.
func _ligne_reputation() -> void:
	var R: Dictionary = Donnees.regles
	_ligne("Réputation au village : %s (%d)" % [Donnees.titre_seuil(R.reputation.titres, etat.reputation), int(etat.reputation)], [])
	for f in Donnees.factions.factions:
		if f == Factions.VILLAGE:
			continue
		var v := float(etat.reputations.get(f, Donnees.factions.factions[f].get("depart", 0)))
		var l := _ligne("   %s : %s (%d)" % [Donnees.factions.factions[f].nom, Donnees.titre_seuil(Donnees.factions.titres, v), int(v)], [])
		l.modulate = Color(1, 1, 1, 0.75)
	var voie: String = str(etat.foi.get("voie", ""))
	_ligne("Foi : %s" % ("aucune voie suivie (l'autel est au bord du village)" if voie == "" else "%s, ferveur %d" % [
		Donnees.foi.divinites.get(voie, {}).get("nom", voie), int(etat.foi.get("ferveur", 0))]), [])
	var dev: Dictionary = etat.foi.get("devotion", {})
	if not dev.is_empty():
		var morceaux := []
		for d in dev:
			morceaux.append("%s : %s" % [Donnees.foi.divinites.get(d, {}).get("court", d), dev[d]])
		var l := _ligne("   Dévotion — " + " · ".join(morceaux), [])
		l.modulate = Color(1, 1, 1, 0.75)
	for b in etat.benedictions:
		var def: Dictionary = Donnees.foi.benedictions.get(b, {})
		var l := _ligne("   ✦ %s : %s (encore %d min)" % [def.get("nom", b), def.get("effet", ""), ceili(float(etat.benedictions[b]) / 60.0)], [])
		l.modulate = Color("f0e0a0")


func _remplir_talents() -> void:
	var R: Dictionary = Donnees.regles
	_titre("Talents — %d point%s à dépenser" % [etat.points, "s" if etat.points > 1 else ""])
	_ligne("Primaire 3 points · secondaire 2 · tertiaire 1 · Éducation 2. Sans le talent, on progresse jusqu'à Apprenti (9). Un point de plus toutes les %d minutes de jeu." % int(R.talents.minutes_par_point), [])
	var onglets := HBoxContainer.new()
	for b in NOMS_BRANCHES:
		var bt := Button.new()
		bt.text = NOMS_BRANCHES[b]
		bt.toggle_mode = true
		bt.button_pressed = b == _branche
		bt.pressed.connect(func():
			_branche = b
			_remplir())
		onglets.add_child(bt)
	_panneau_liste.add_child(onglets)
	for id in Donnees.talents:
		var t: Dictionary = Donnees.talents[id]
		if t.branche != _branche:
			continue
		var niveau := float(etat.niveaux.get(id, 0.0))
		var acquis: bool = id in etat.talents
		var marge := "      " if t.type in ["secondaire", "tertiaire"] else ("   ✦ " if t.type == "synergie" else "")
		var texte := "%s%s (%s, %d pt)" % [marge, t.nom, t.type, int(t.cout)]
		if acquis or niveau > 0.0:
			texte += " — %s %d" % [Progression.titre(niveau), int(niveau)]
		var boutons := []
		if acquis:
			texte += "  ✔"
		else:
			var refus := Progression.refus_deblocage(etat.talents, etat.points, id, etat.attributs)
			if refus == "":
				boutons.append(["Débloquer", func(): Reseau.action_ext("debloquer", [id])])
			else:
				texte += "\n" + marge + "      [%s]" % refus
		var l := _ligne(texte, boutons)
		l.tooltip_text = t.definition
		if acquis:
			l.modulate = Color("c8f0b0")
		elif boutons.is_empty():
			l.modulate = Color(1, 1, 1, 0.55)


func _remplir_commerce() -> void:
	_titre("Étal de Berthe — ta bourse : %s" % Donnees.monnaie(etat.bourse))
	_ligne("Berthe peut encore dépenser %s aujourd'hui." % Donnees.monnaie(int(_commerce.get("bourse_marchande", 0))), [])
	var cles := Donnees.objets.keys()
	_titre("Acheter")
	for a in _commerce.get("articles", []):
		if a.vend:
			var idx := cles.find(a.objet)
			_ligne("%s — %s" % [Donnees.nom_objet(a.objet), Donnees.monnaie(int(a.prix_achat))],
				[["Acheter", func(): Reseau.action_ext("acheter", [idx, 1])]])
	_titre("Vendre")
	for a in _commerce.get("articles", []):
		if a.achete and int(etat.inventaire.get(a.objet, 0)) > 0:
			var idx := cles.find(a.objet)
			var n := int(etat.inventaire[a.objet])
			_ligne("%s ×%d — %s pièce" % [Donnees.nom_objet(a.objet), n, Donnees.monnaie(int(a.prix_vente))],
				[["Vendre 1", func(): Reseau.action_ext("vendre", [idx, 1])], ["Tout", func(): Reseau.action_ext("vendre", [idx, n])]])


func _remplir_reserve() -> void:
	var ev: Dictionary = _panneau.get_meta("reserve", {})
	var contenu: Dictionary = etat.reserves.get(_reserve_id, {})
	var a_moi: bool = ev.get("a_moi", false)
	if etat.structures.get(_reserve_id, {}).get("type", "") == "ballot":
		_titre("Ballot posé à terre")
	else:
		_titre("%s de %s%s" % [str(Donnees.charges.vehicules.get(etat.structures.get(_reserve_id, {}).get("type", ""), {}).get("nom", "")) if Donnees.charges.vehicules.has(etat.structures.get(_reserve_id, {}).get("type", "")) else "Coffre" if etat.structures.get(_reserve_id, {}).get("type", "") == "coffre" else "Réserve", ev.get("proprio", "?"), "" if a_moi else " — se servir ici, c'est voler"])
	if float(ev.get("max", 0.0)) > 0.0:
		_ligne("%s sur %d kg · toi : %s" % [_kg(Charge.poids(contenu)), int(ev.max), texte_charge().to_lower()], []).modulate = Color(1, 1, 1, 0.75)
	var cles := Donnees.objets.keys()
	if Inventaire.objets(contenu).is_empty():
		_ligne("Vide.", [])
	for o in Inventaire.objets(contenu):
		var idx := cles.find(o)
		var n := int(contenu[o])
		_ligne("%s ×%d" % [Donnees.nom_objet(o), n], [["Prendre 1", func(): Reseau.action_ext("retirer", [_reserve_id, idx, 1])],
			["Tout", func(): Reseau.action_ext("retirer", [_reserve_id, idx, n])]])
	_titre("Déposer depuis le sac")
	for o in Inventaire.objets(etat.inventaire):
		var idx := cles.find(o)
		var n := int(etat.inventaire[o])
		_ligne("%s ×%d" % [Donnees.nom_objet(o), n], [["Déposer 1", func(): Reseau.action_ext("deposer", [_reserve_id, idx, 1])],
			["Tout", func(): Reseau.action_ext("deposer", [_reserve_id, idx, n])]])


## Panneau MJ (F10) : raccourcis pour tester les saisons, la météo, l'heure, la température, et une ligne de commande.
func _remplir_mj() -> void:
	_titre("Mode MJ — rôle : %s" % etat.role)
	var rep: String = str(_panneau.get_meta("mj_reponse", "Choisis une action, ou tape une commande (/mj aide)."))
	var l := _ligne(rep, [])
	l.modulate = Color("ffc8f0")
	var champ := LineEdit.new()
	champ.placeholder_text = "/mj donner moi hache de pierre 1 belle"
	champ.text_submitted.connect(func(t):
		Reseau.chat("mj", t if t.begins_with("/mj") else "/mj " + t))
	champ.gui_input.connect(func(ev): _tab_champ(champ, ev))
	_panneau_liste.add_child(champ)
	var groupes := [
		["Saison", [["Printemps", "saison printemps"], ["Été", "saison ete"], ["Automne", "saison automne"], ["Hiver", "saison hiver"]]],
		["Météo", [["Beau", "meteo beau"], ["Pluie", "meteo pluie"], ["Orage", "meteo orage"], ["Brouillard", "meteo brouillard"], ["Neige", "meteo neige"], ["Blizzard", "meteo blizzard"], ["Auto", "meteo auto"]]],
		["Heure", [["6 h", "heure 6"], ["12 h", "heure 12"], ["18 h", "heure 18"], ["23 h", "heure 23"], ["Jour suivant", "jour"]]],
		["Température", [["−15 °C", "temperature -15"], ["0 °C", "temperature 0"], ["15 °C", "temperature 15"], ["34 °C", "temperature 34"], ["Auto", "temperature auto"]]],
	]
	groupes.append(["Attaque de brigands", [["5 brigands", "attaque 5"], ["12 brigands", "attaque 12"], ["Ils fuient", "attaque fin"]]])
	if etat.role == "test":
		groupes.append(["Mon personnage (test)", [["Âge 18", "age moi 18"], ["Âge 58", "age moi 58"], ["Énergie 100", "jauge moi energie 100"],
			["Bourse 500", "bourse moi 500"], ["Points +10", "points moi 10"]]])
		groupes.append(["Me donner (test)", [["Bois ×50", "donner moi bois 50"], ["Pierre ×30", "donner moi pierre 30"], ["Hache (belle)", "donner moi hache de pierre 1 belle"],
			["Seau", "donner moi seau"], ["Graines", "donner moi graines de seigle 6"], ["Toile ×10", "donner moi toile 10"], ["Lit", "donner moi lit de paille"]]])
	for g in groupes:
		_titre(g[0])
		var h := HFlowContainer.new()
		for b in g[1]:
			var bt := Button.new()
			bt.text = b[0]
			bt.pressed.connect(func(): Reseau.chat("mj", "/mj " + b[1]))
			h.add_child(bt)
		_panneau_liste.add_child(h)
	_titre("Toutes les commandes")
	_ligne("/mj aide affiche la liste complète dans le chat. Le nom peut être « moi », un joueur ou un villageois (début du nom accepté).", [])


func _joueur_proche() -> int:
	for oid in etat.autres:
		if etat.autres[oid].get("pnj", false):
			continue
		var pa := etat.position_autre(oid)
		if not pa.is_empty() and pa[0].distance_to(etat.pos) < 3.0:
			return oid
	return -1


func _titre(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 18)
	l.modulate = Color("e8d090")
	_panneau_liste.add_child(l)


func _ligne(texte: String, boutons: Array) -> Control:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = texte
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 14)
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	h.add_child(l)
	for b in boutons:
		var bt := Button.new()
		bt.text = b[0]
		bt.pressed.connect(b[1])
		h.add_child(bt)
	_panneau_liste.add_child(h)
	return h


func basculer_perf() -> void:
	_perf.visible = not _perf.visible


func _ma_skin() -> String:
	return etat.skin
