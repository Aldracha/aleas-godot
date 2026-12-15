class_name Hud
extends CanvasLayer
## Interface en jeu : jauges, heure, sac et fabrication, chat RP, messages, dialogue, performances,
## et commandes tactiles sur téléphone. Construite par code (pas de scène à maintenir à la main).

signal interagir
signal quitter

const COULEURS := {"vie": Color("c0453a"), "faim": Color("c58b3a"), "soif": Color("3a8cc5"), "energie": Color("8bbf4a"), "endurance": Color("e0e0d0")}
const NOMS_JAUGES := {"vie": "Vie", "faim": "Faim", "soif": "Soif", "energie": "Énergie"}

var etat: EtatClient
var _barres := {}
var _endurance: ProgressBar
var _heure: Label
var _invent: Label
var _invite: Label
var _chat_log: RichTextLabel
var _chat_saisie: LineEdit
var _toast: Label
var _toast_t := 0.0
var _dialogue: PanelContainer
var _dialogue_texte: RichTextLabel
var _dialogue_lignes: Array = []
var _sac: PanelContainer
var _sac_liste: VBoxContainer
var _perf: Label
var joystick: Joystick
var _btn_tactiles: Control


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
	if DisplayServer.is_touchscreen_available():
		_tactile(racine)
	etat.perso_change.connect(rafraichir_perso)
	rafraichir_perso()


# ---------------------------------------------------------------- construction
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


func _bas(racine: Control) -> void:
	_invite = Label.new()
	_invite.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_invite.position = Vector2(-300, -110)
	_invite.size = Vector2(600, 30)
	_invite.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_invite.add_theme_font_size_override("font_size", 18)
	_invite.add_theme_color_override("font_outline_color", Color.BLACK)
	_invite.add_theme_constant_override("outline_size", 6)
	racine.add_child(_invite)
	_invent = Label.new()
	_invent.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_invent.position = Vector2(-360, -64)
	_invent.size = Vector2(720, 40)
	_invent.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_invent.autowrap_mode = TextServer.AUTOWRAP_WORD
	_invent.add_theme_font_size_override("font_size", 14)
	_invent.add_theme_color_override("font_outline_color", Color.BLACK)
	_invent.add_theme_constant_override("outline_size", 5)
	racine.add_child(_invent)
	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER)
	_toast.position = Vector2(-300, 60)
	_toast.size = Vector2(600, 30)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	_perf.visible = OS.has_feature("web") or OS.is_debug_build()
	racine.add_child(_perf)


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
	_chat_saisie.placeholder_text = "Parler… (/me action, /c crier, /hrp hors jeu)"
	_chat_saisie.visible = false
	_chat_saisie.text_submitted.connect(_envoyer_chat)
	v.add_child(_chat_saisie)


func _panneaux(racine: Control) -> void:
	_dialogue = PanelContainer.new()
	_dialogue.add_theme_stylebox_override("panel", _style(Color(0.06, 0.06, 0.1, 0.9)))
	_dialogue.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dialogue.position = Vector2(-330, -260)
	_dialogue.size = Vector2(660, 130)
	_dialogue.visible = false
	racine.add_child(_dialogue)
	_dialogue_texte = RichTextLabel.new()
	_dialogue_texte.bbcode_enabled = true
	_dialogue_texte.fit_content = true
	_dialogue_texte.add_theme_font_size_override("normal_font_size", 16)
	_dialogue.add_child(_dialogue_texte)
	_dialogue.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: dialogue_suivant())

	_sac = PanelContainer.new()
	_sac.add_theme_stylebox_override("panel", _style(Color(0.08, 0.08, 0.07, 0.92)))
	_sac.set_anchors_preset(Control.PRESET_CENTER)
	_sac.position = Vector2(-240, -220)
	_sac.size = Vector2(480, 440)
	_sac.visible = false
	racine.add_child(_sac)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sac.add_child(sc)
	_sac_liste = VBoxContainer.new()
	_sac_liste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_sac_liste)


func _tactile(racine: Control) -> void:
	joystick = Joystick.new()
	joystick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joystick.position = Vector2(30, -230)
	joystick.size = Vector2(200, 200)
	racine.add_child(joystick)
	_btn_tactiles = VBoxContainer.new()
	_btn_tactiles.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_btn_tactiles.position = Vector2(-150, -330)
	_btn_tactiles.size = Vector2(130, 310)
	racine.add_child(_btn_tactiles)
	for b in [["Agir", func(): interagir.emit()], ["Courir", func(): Reseau.entree_course = not Reseau.entree_course],
			["Sac", basculer_sac], ["Parler", ouvrir_chat], ["S'asseoir", func(): Reseau.action("s_asseoir", 0)]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(130, 54)
		btn.add_theme_font_size_override("font_size", 20)
		btn.pressed.connect(b[1])
		_btn_tactiles.add_child(btn)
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
	var h := fmod(8.0 + t / etat.duree_jour * 24.0, 24.0)
	_heure.text = "Jour %d — %02d:%02d" % [int((t / etat.duree_jour * 24.0 + 8.0) / 24.0) + 1, int(h), int(fmod(h, 1.0) * 60)]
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
	for o in etat.inventaire:
		parts.append("%s ×%d" % [Donnees.nom_objet(o), etat.inventaire[o]])
	_invent.text = "   ·   ".join(parts) if not parts.is_empty() else "(sac vide — Tab pour le sac et la fabrication)"
	if _sac.visible:
		_remplir_sac()


func toast(texte: String) -> void:
	_toast.text = texte
	_toast_t = 2.5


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
				_:
					journal("[b]%s :[/b] %s" % [nom, texte])
		"message":
			if ev.genre == "voix":
				journal("[i][color=#e8d090]%s[/color][/i]" % _echapper(ev.texte))
			else:
				journal("[color=#c8c8c0]%s[/color]" % _echapper(ev.texte))
		"refus":
			toast(ev.texte)
		"identite":
			journal("[color=#a0d0a0]Tu connais désormais le nom de %s.[/color]" % _echapper(ev.nom))
		"arrivee":
			journal("[color=#808080]Quelqu'un arrive dans la vallée.[/color]")
		"dialogue":
			_dialogue_lignes = ev.lignes.duplicate()
			_dialogue_texte.set_meta("qui", ev.qui)
			dialogue_suivant()


static func _echapper(t: String) -> String:
	return t.replace("[", "(").replace("]", ")")


func dialogue_ouvert() -> bool:
	return _dialogue.visible


func dialogue_suivant() -> void:
	if _dialogue_lignes.is_empty():
		_dialogue.visible = false
		return
	_dialogue.visible = true
	_dialogue_texte.text = "[color=#b0b8ff][b]%s[/b][/color]\n%s\n[right][color=#808080][font_size=12]E ou clic : suite[/font_size][/color][/right]" % [
		_dialogue_texte.get_meta("qui"), _dialogue_lignes.pop_front()]


# ---------------------------------------------------------------- chat
func chat_ouvert() -> bool:
	return _chat_saisie.visible and _chat_saisie.has_focus()


func ouvrir_chat() -> void:
	_chat_saisie.visible = true
	_chat_saisie.grab_focus()


func _envoyer_chat(t: String) -> void:
	t = t.strip_edges()
	_chat_saisie.text = ""
	_chat_saisie.visible = false
	_chat_saisie.release_focus()
	if t == "":
		return
	var mode := "dire"
	for pref in [["/me ", "emote"], ["/c ", "crier"], ["/hrp ", "hrp"]]:
		if t.begins_with(pref[0]):
			mode = pref[1]
			t = t.substr(pref[0].length())
	Reseau.chat(mode, t)


# ---------------------------------------------------------------- sac et fabrication
func sac_ouvert() -> bool:
	return _sac.visible


func basculer_sac() -> void:
	_sac.visible = not _sac.visible
	if _sac.visible:
		_remplir_sac()


func _remplir_sac() -> void:
	for c in _sac_liste.get_children():
		c.queue_free()
	_titre_sac("Sac")
	var cles := Donnees.objets.keys()
	if etat.inventaire.is_empty():
		_ligne_sac("Rien pour l'instant.", "", Callable())
	for o in etat.inventaire:
		var def: Dictionary = Donnees.objets.get(o, {})
		var idx := cles.find(o)
		_ligne_sac("%s ×%d" % [Donnees.nom_objet(o), etat.inventaire[o]], "Manger" if def.has("faim") else "",
			func(): Reseau.action("manger", idx))
	_titre_sac("Fabriquer")
	var rk := Donnees.recettes.keys()
	for r in rk:
		var rec: Dictionary = Donnees.recettes[r]
		var ok := true
		var ing := []
		for o in rec.ingredients:
			var a := int(etat.inventaire.get(o, 0))
			ok = ok and a >= int(rec.ingredients[o])
			ing.append("%s %d/%d" % [Donnees.nom_objet(o).to_lower(), a, int(rec.ingredients[o])])
		var info := "%s — %s%s" % [rec.nom, ", ".join(ing), " (près d'un feu)" if rec.has("station") else ""]
		var i := rk.find(r)
		_ligne_sac(info, "Fabriquer" if ok else "", func(): Reseau.action("fabriquer", i))
	_titre_sac("")
	_ligne_sac("Se reposer (l'énergie revient plus vite assis, près d'un feu ou sous un abri)", "Se lever" if etat.assis else "S'asseoir",
		func(): Reseau.action("s_asseoir", 0))
	_ligne_sac("Quitter la vallée (retour à l'accueil)", "Quitter", func(): quitter.emit())


func _titre_sac(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 18)
	l.modulate = Color("e8d090")
	_sac_liste.add_child(l)


func _ligne_sac(texte: String, bouton: String, action: Callable) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = texte
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 14)
	h.add_child(l)
	if bouton != "":
		var b := Button.new()
		b.text = bouton
		b.pressed.connect(func():
			action.call()
			get_tree().create_timer(0.3).timeout.connect(func(): if _sac.visible: _remplir_sac()))
		h.add_child(b)
	_sac_liste.add_child(h)


func basculer_perf() -> void:
	_perf.visible = not _perf.visible
