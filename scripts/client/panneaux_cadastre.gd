class_name PanneauxCadastre
extends RefCounted
## Écrans du lot 8, dans le panneau du HUD : registre des parcelles, une parcelle, un bâtiment (usages, clés, étages),
## le comptoir d'une échoppe. Les textes privés (dettes, notes du prévôt) viennent du serveur à l'ouverture.

const MODES := ["registre", "miennes", "prevot", "parcelle", "batiment", "comptoir"]

var hud: Hud
var etat: EtatClient
var ev := {}                 # dernier message « cadastre » du serveur
var filtre := "a_vendre"
var zone := ""
var bat := -1
var cpt := {}                # dernier message « comptoir »
var _confirme := ""


func _init(p_hud: Hud) -> void:
	hud = p_hud
	etat = p_hud.etat


func evenement(e: Dictionary) -> void:
	match e.t:
		"cadastre":
			ev = e
			_confirme = ""
			if e.vue in ["registre", "prevot"]:
				filtre = "a_vendre" if e.vue == "registre" else ("toutes" if e.get("demandes", []).is_empty() else "demandes")
			hud._ouvrir(e.vue)
		"batiment":
			bat = int(e.id)
			hud._ouvrir("batiment")
		"comptoir":
			cpt = e
			hud._ouvrir("comptoir")
		"parcelle", "parcelle_retiree", "structure":
			if hud._panneau.visible and hud._mode in ["registre", "miennes", "prevot", "parcelle", "batiment"] and not hud.saisie_en_cours():
				if e.t != "structure" or int(e.s.get("id", -2)) == bat:
					hud._remplir()


func remplir(mode: String) -> void:
	match mode:
		"registre", "miennes", "prevot":
			_registre(mode)
		"parcelle":
			_parcelle(etat.cadastre.parcelles.get(str(ev.get("id", "")), {}))
		"batiment":
			_batiment(etat.structures.get(bat, {}))
		"comptoir":
			_comptoir()


func _champ(texte: String, larg: float, valeur := "") -> LineEdit:
	var l := LineEdit.new()
	l.placeholder_text = texte
	l.text = valeur
	l.custom_minimum_size.x = larg
	l.max_length = 160
	return l


func _prix() -> SpinBox:
	var b := SpinBox.new()
	b.custom_minimum_size.x = 150
	return b


func _rangee(elements: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	for e in elements:
		h.add_child(e)
	hud._panneau_liste.add_child(h)
	return h


func _bouton(texte: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.pressed.connect(f)
	return b


## Une action qu'on ne défait pas : le premier clic demande confirmation.
func _sur(cle: String, texte: String, f: Callable) -> Array:
	if _confirme == cle:
		return ["Confirmer ?", func():
			_confirme = ""
			f.call()]
	return [texte, func():
		_confirme = cle
		hud._remplir()]


func _ou(p: Dictionary) -> String:
	var d := Cadastre.centre(p) - Vector2(etat.pos.x, etat.pos.z)
	if d.length() < 8.0:
		return "ici"
	var noms := ["est", "sud-est", "sud", "sud-ouest", "ouest", "nord-ouest", "nord", "nord-est"]
	return "à %d m, %s" % [int(d.length()), noms[posmod(roundi(d.angle() / (PI / 4.0)), 8)]]


# ================================================================ registre
func _registre(mode: String) -> void:
	var perso := mode == "prevot"
	hud._titre({"registre": "Registre des terres", "miennes": "Mes parcelles", "prevot": "Registre du prévôt — caisse de la ville : %s" % Donnees.monnaie(int(ev.get("caisse", 0)))}[mode])
	if mode != "miennes":
		var h := []
		for f in [["a_vendre", "À vendre"], ["miennes", "Les miennes"], ["toutes", "Toutes"], ["journal", "Journal"]] + ([["demandes", "Demandes (%d)" % ev.get("demandes", []).size()]] if perso else []):
			var b := _bouton(f[1], func():
				filtre = f[0]
				hud._remplir())
			b.toggle_mode = true
			b.button_pressed = filtre == f[0]
			h.append(b)
		_rangee(h)
		if not filtre in ["journal", "demandes"]:
			h = []
			for z in [["", "Partout"], ["ville", "Ville"], ["faubourg", "Faubourgs"], ["campagne", "Campagne"]]:
				var b := _bouton(z[1], func():
					zone = z[0]
					hud._remplir())
				b.toggle_mode = true
				b.button_pressed = zone == z[0]
				h.append(b)
			_rangee(h)
	if perso and filtre == "demandes":
		_demandes()
		return
	if mode != "miennes" and filtre == "journal":
		var j: Array = ev.get("journal", []).duplicate()
		j.reverse()
		if j.is_empty():
			hud._ligne("Rien n'est encore écrit.", [])
		for l in j:
			hud._ligne("%s — %s" % [l.jour, l.texte], [])
		return
	var liste: Array = etat.cadastre.parcelles.values().filter(func(p):
		if zone != "" and p.zone != zone and mode != "miennes":
			return false
		var f: String = "miennes" if mode == "miennes" else filtre
		return f == "toutes" or (f == "a_vendre" and p.statut == "a_vendre") or (f == "miennes" and (p.proprio == etat.cle or p.droits.has(etat.cle))))
	var ici := Vector2(etat.pos.x, etat.pos.z)
	liste.sort_custom(func(a, b): return Cadastre.centre(a).distance_to(ici) < Cadastre.centre(b).distance_to(ici))
	if liste.is_empty():
		hud._ligne("Aucune parcelle.", [])
	for p in liste.slice(0, 120):
		var t := "%s · %s · %d m² · %s" % [p.id, {"ville": "ville", "faubourg": "faubourg", "campagne": "campagne"}[p.zone], int(Cadastre.surface(p)), _ou(p)]
		if p.has("bat"):
			t += " · " + str(Donnees.capitale.batiments[int(p.bat)].nom)
		if p.statut == "a_vendre":
			t += "\n%s, ou %s par saison" % [Donnees.monnaie(int(p.prix)), Donnees.monnaie(Cadastre.loyer(p))]
		elif p.statut == "provisoire":
			t += "\nprovisoire, demandé par %s" % p.nom
		elif p.proprio != "":
			t += "\n%s à %s" % ["louée" if p.statut == "louee" else "appartient", p.nom]
		else:
			t += "\nà la ville%s" % ("" if p.get("note_pub", "") == "" else " (%s)" % p.note_pub)
		if ev.get("comptes", {}).has(p.id):
			t += " · doit %s (%d saison(s))" % [Donnees.monnaie(int(ev.comptes[p.id].du)), int(ev.comptes[p.id].retard)]
		if perso and str(ev.get("notes", {}).get(p.id, "")) != "":
			t += "\n« %s »" % ev.notes[p.id]
		var l := hud._ligne(t, [["Voir", func(): Reseau.action_ext("cad_ouvrir", ["parcelle", p.id])]] if ev.get("comptoir", false) or perso or p.proprio == etat.cle else [])
		l.modulate = ParcellesVisuel.COUL[ParcellesVisuel.genre(p, etat.cle)].lerp(Color.WHITE, 0.7)


## Le prévôt ou un MJ répond aux terrains bornés par les joueurs.
func _demandes() -> void:
	var l: Array = ev.get("demandes", [])
	if l.is_empty():
		hud._ligne("Aucun terrain n'attend de réponse.", [])
	for d in l:
		var p: Dictionary = etat.cadastre.parcelles.get(d.id, {})
		if p.is_empty():
			continue
		hud._titre("%s — %s" % [d.id, d.nom])
		var jours := floori((Time.get_unix_time_from_system() - float(d.quand)) / 86400.0)
		hud._ligne("%d m² · %s · %s · prix %s\nBorné par %s, %s." % [int(Cadastre.surface(p)), {"ville": "ville", "faubourg": "faubourg", "campagne": "campagne"}[p.zone], _ou(p), Donnees.monnaie(int(p.prix)),
			d.par if d.par != d.nom else "le demandeur", "aujourd'hui" if jours <= 0 else "il y a %d jour%s" % [jours, "s" if jours > 1 else ""]],
			[["Voir sur le plan", func():
				hud.fermer_panneau()
				hud.arpenter_sur.emit(str(d.id))]])
		var mot := _champ("Un mot pour lui (facultatif)", 250)
		var n := int(d.n)
		var tous: Array = l
		_rangee([mot, _bouton("Accepter", func():
			Reseau.action_ext("bor_repondre", [n, true, mot.text])
			tous.erase(d)
			mot.release_focus()
			hud._remplir()), _bouton("Refuser", func():
			Reseau.action_ext("bor_repondre", [n, false, mot.text])
			tous.erase(d)
			mot.release_focus()
			hud._remplir())])


# ================================================================ une parcelle
func _parcelle(p: Dictionary) -> void:
	if p.is_empty():
		hud._ligne("Cette parcelle n'existe plus.", [])
		return
	var Z: Dictionary = Cadastre.reg(p.zone)
	hud._titre("Parcelle %s — %s" % [p.id, Z.nom.to_lower()])
	hud._ligne(ParcellesVisuel.resume(p, etat.cle), [])
	if p.has("bat"):
		var b: Dictionary = Donnees.capitale.batiments[int(p.bat)]
		var P: Dictionary = Donnees.construction.plans[b.plan]
		hud._ligne("%s : %s" % [b.nom, str(P.get("description", ""))], [])
	var charge := int(ev.get("charges", {}).get(p.id, 0))
	if p.statut == "a_vendre":
		hud._ligne("Acheter : %s, puis environ %s d'impôt par saison (plus une taxe selon l'usage des bâtiments)." % [Donnees.monnaie(int(p.prix)), Donnees.monnaie(maxi(1, roundi(int(p.prix) * float(Cadastre.reg("impot")))))],
			[_sur("acheter", "Acheter", func(): Reseau.action_ext("cad_acheter", [p.id]))])
		hud._ligne("Louer : %s par saison, la première d'avance. On peut y bâtir ; %d saisons impayées, et la ville reprend tout." % [Donnees.monnaie(Cadastre.loyer(p)), int(Cadastre.reg("saisons_impayees_max"))],
			[_sur("louer", "Louer", func(): Reseau.action_ext("cad_louer", [p.id]))])
		hud._ligne("Tu as %s. (1 saison = %d jours réels)" % [Donnees.monnaie(etat.bourse), int(Donnees.saisons.duree_saison_jours_reels)], [])
	elif p.statut == "provisoire":
		hud._ligne("Terrain provisoire : on peut s'y installer (feu, abri, coffre, champs), pas encore bâtir. Le prévôt doit répondre.", [])
	elif p.proprio == etat.cle:
		hud._ligne("À payer à chaque saison : %s (pris dans ta bourse)." % Donnees.monnaie(charge), [])
		if ev.get("comptes", {}).has(p.id):
			hud._ligne("Tu dois %s : paie le prévôt avant la prochaine saison." % Donnees.monnaie(int(ev.comptes[p.id].du)), [["Payer", func(): Reseau.action_ext("cad_payer", [])]]).modulate = Color("ffb090")
		if p.statut == "louee":
			hud._ligne("Devenir propriétaire : %s." % Donnees.monnaie(int(p.prix)), [_sur("acheter", "Acheter", func(): Reseau.action_ext("cad_acheter", [p.id]))])
		_droits(p)
		if ev.get("comptoir", false):
			hud._titre("Devant le prévôt")
			if p.statut == "vendue":
				var nom := _champ("Nom de l'acheteur", 180)
				var prix := _prix()
				prix.max_value = 1000000
				prix.value = int(p.prix)
				prix.suffix = "bronze"
				_rangee([nom, prix, _bouton("Céder", func(): Reseau.action_ext("cad_vendre", [p.id, nom.text, int(prix.value)]))])
				hud._ligne("Il doit être là pour signer. Prix 0 : un don. La ville prend %d %%." % int(float(Cadastre.reg("taxe_vente")) * 100), [])
			hud._ligne("Rendre à la ville %s." % ("(fin du bail)" if p.statut == "louee" else "contre %s au plus" % Donnees.monnaie(roundi(int(p.prix) * float(Cadastre.reg("rachat_ville"))))),
				[_sur("rendre", "Rendre", func():
					Reseau.action_ext("cad_rendre", [p.id])
					hud.fermer_panneau())])
	if ev.get("prevot", false):
		_tenue(p)


func _droits(p: Dictionary) -> void:
	hud._titre("Qui peut quoi, ici")
	if p.droits.is_empty():
		hud._ligne("Personne d'autre que toi.", [])
	for cle in p.droits:
		var d: Dictionary = p.droits[cle]
		var l := Cadastre.DROITS.keys().filter(func(k): return d.get(k, false)).map(func(k): return Cadastre.DROITS[k])
		hud._ligne("%s : %s" % [d.nom, ", ".join(l)], [["Retirer", func(): Reseau.action_ext("cad_droits", [p.id, d.nom, {}])]])
	var nom := _champ("Nom du personnage", 150)
	var el: Array = [nom]
	var cases := {}
	for k in Cadastre.DROITS:
		var c := CheckBox.new()
		c.text = Cadastre.DROITS[k]
		c.add_theme_font_size_override("font_size", 13)
		cases[k] = c
		el.append(c)
	var h := _rangee(el.slice(0, 3))
	h.add_theme_constant_override("separation", 6)
	_rangee(el.slice(3) + [_bouton("Donner", func():
		var d := {}
		for k in cases:
			d[k] = cases[k].button_pressed
		Reseau.action_ext("cad_droits", [p.id, nom.text, d])
		nom.release_focus())])


## Prévôt et MJ : statut, prix et note personnelle.
func _tenue(p: Dictionary) -> void:
	hud._titre("Tenue du registre")
	var statut := OptionButton.new()
	var cles := ["a_vendre", "reservee", "publique"]
	for k in cles:
		statut.add_item(str(Cadastre.STATUTS[k]))
	statut.selected = maxi(0, cles.find(p.statut))
	statut.disabled = p.proprio != ""
	var prix := _prix()
	prix.max_value = 1000000
	prix.value = int(p.prix)
	prix.suffix = "bronze"
	prix.editable = p.proprio == ""
	_rangee([statut, prix])
	var note := _champ("Note personnelle (toi seul la vois)", 380, str(ev.get("notes", {}).get(p.id, "")))
	_rangee([note, _bouton("Enregistrer", func():
		var notes: Dictionary = ev.get("notes", {})
		notes[p.id] = note.text
		ev.notes = notes
		Reseau.action_ext("cad_modifier", [p.id, cles[statut.selected], int(prix.value), note.text])
		note.release_focus()
		hud.toast("Registre mis à jour."))])


# ================================================================ un bâtiment
func _batiment(s: Dictionary) -> void:
	if s.is_empty():
		return
	var a_moi: bool = s.proprio == etat.cle
	hud._titre(str(s.nom))
	var U: Dictionary = Donnees.parcelles.usages
	for n in int(s.get("etages", 1)):
		var m2 := Cadastre.surface_etage(s, n)
		if m2 <= 0.0:
			continue
		var occ: Dictionary = s.get("occupants", {}).get(str(n), {})
		var chez_moi := Cadastre.maitre_etage(s, n) == etat.cle
		if not a_moi and not chez_moi:
			continue
		hud._titre("%s — %d m²%s" % ["Rez-de-chaussée" if n == 0 else "Étage %d" % n, int(m2), "" if occ.is_empty() else ", loué à %s (%s par saison)" % [occ.nom, Donnees.monnaie(int(occ.loyer))]])
		if a_moi:
			var h := []
			for u in U:
				var b := _bouton(U[u].nom, func(): Reseau.action_ext("cad_usage", [bat, n, u]))
				b.toggle_mode = true
				b.button_pressed = Cadastre.usage(s, n) == u
				b.disabled = m2 < float(U[u].min_m2)
				b.tooltip_text = "%s\nAu moins %d m². Taxe : %s par saison." % [U[u].effet, int(U[u].min_m2), Donnees.monnaie(maxi(1, roundi(m2 * float(U[u].taxe_m2))))]
				h.append(b)
			_rangee(h)
		var cu: Dictionary = U[Cadastre.usage(s, n)]
		hud._ligne("%s %s Taxe : %s par saison." % [cu.nom + ".", cu.effet, Donnees.monnaie(maxi(1, roundi(m2 * float(cu.taxe_m2))))], []).modulate = Color(1, 1, 1, 0.8)
		if n == 0 and (a_moi or chez_moi):
			_reglage_enseigne(bat, s)
		if n == 0:
			var num := Portes.numeros(s)
			hud._ligne("Portes de la rue : %s. Fermer à clé, poser ou changer une serrure : E, à la porte." % ("aucune serrure" if num.is_empty() else "serrure n° " + ", ".join(num.map(func(x): return str(x)))), []).modulate = Color(1, 1, 1, 0.8)
		elif chez_moi:
			var ferme: bool = s.get("ferme", {}).get(str(n), false)
			hud._ligne("Étage fermé." if ferme else "Étage ouvert à tous.", [["Ouvrir à tous" if ferme else "Fermer", func(): Reseau.action_ext("cad_fermer", [bat, n, not ferme])]])
		if a_moi and occ.is_empty():
			if s.get("a_louer", {}).has(str(n)):
				hud._ligne("À louer : %s par saison." % Donnees.monnaie(int(s.a_louer[str(n)])), [["Retirer l'annonce", func(): Reseau.action_ext("cad_proposer_etage", [bat, n, 0])]])
			else:
				var prix := _prix()
				prix.min_value = 1
				prix.max_value = 100000
				prix.value = maxi(5, roundi(m2))
				prix.suffix = "bronze / saison"
				_rangee([prix, _bouton("Mettre à louer", func(): Reseau.action_ext("cad_proposer_etage", [bat, n, int(prix.value)]))])
		elif not occ.is_empty():
			hud._ligne("Le bail prend fin à la fin de la saison." if occ.get("fin", false) else ("Ton bail court." if chez_moi and not a_moi else "Bail en cours."),
				[] if occ.get("fin", false) else [_sur("bail%d" % n, "Partir" if occ.cle == etat.cle else "Donner congé", func(): Reseau.action_ext("cad_liberer_etage", [bat, n]))])
	if a_moi and int(s.get("etages", 1)) > 1:
		hud._titre("Qui peut monter aux étages fermés (%d)" % s.get("entrants", []).size())
		var nom := _champ("Nom du personnage", 200)
		_rangee([nom, _bouton("Autoriser", func():
			Reseau.action_ext("cad_entrant", [bat, nom.text, true])
			nom.release_focus()), _bouton("Retirer", func():
			Reseau.action_ext("cad_entrant", [bat, nom.text, false])
			nom.release_focus())])


## Composer son enseigne : nom, style, motif, couleur, avec l'aperçu à côté.
func _reglage_enseigne(bat: int, s: Dictionary) -> void:
	var D: Dictionary = Donnees.portes_.enseignes
	var E: Dictionary = {"texte": "", "style": "planche", "motif": "", "couleur": "garance"}
	E.merge(ParcellesVisuel.enseigne_de(s), true)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	hud._panneau_liste.add_child(h)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var vue := SubViewportContainer.new()
	vue.custom_minimum_size = Vector2(190, 130)
	vue.stretch = true
	h.add_child(vue)
	var sv := SubViewport.new()
	sv.own_world_3d = true
	sv.transparent_bg = true
	sv.size = Vector2i(190, 130)
	vue.add_child(sv)
	var cam := Camera3D.new()
	cam.position = Vector3(0, -0.02, 2.35)
	cam.fov = 38
	sv.add_child(cam)
	var lum := DirectionalLight3D.new()
	lum.rotation = Vector3(-0.6, 0.5, 0)
	sv.add_child(lum)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.5
	cam.environment = env
	var pivot := Node3D.new()
	sv.add_child(pivot)
	var montrer := func() -> void:
		for c in pivot.get_children():
			c.queue_free()
		pivot.add_child(Enseignes.creer(E))
	var nom := _champ("Nom sur l'enseigne", 230, str(E.texte))
	nom.max_length = int(Donnees.portes_.reglages.enseigne_max)
	nom.text_changed.connect(func(t):
		E.texte = t
		montrer.call())
	v.add_child(nom)
	for r in [["style", D.styles], ["motif", D.motifs], ["couleur", {"garance": "Garance", "guede": "Guède", "sapin": "Sapin", "brou": "Brou de noix", "gaude": "Gaude", "charbon": "Charbon"}]]:
		var o := OptionButton.new()
		for cle in r[1]:
			o.add_item("%s : %s" % [str(r[0]).capitalize(), r[1][cle]])
			o.set_item_metadata(-1, cle)
			if str(E[r[0]]) == cle:
				o.select(o.item_count - 1)
		o.item_selected.connect(func(k):
			E[r[0]] = o.get_item_metadata(k)
			montrer.call())
		v.add_child(o)
	var cout: Array = Donnees.portes_.reglages.enseigne_cout
	v.add_child(_bouton("Accrocher l'enseigne%s" % ("" if s.has("enseigne") else " (%d %s)" % [int(cout[1]), Donnees.nom_objet(cout[0]).to_lower()]), func():
		nom.release_focus()
		Reseau.action_ext("enseigne", [bat, str(E.texte), str(E.style), str(E.motif), str(E.couleur)])))
	montrer.call()


# ================================================================ comptoir
func _comptoir() -> void:
	var a_moi: bool = cpt.get("a_moi", false)
	hud._titre("Ton comptoir — caisse : %s" % Donnees.monnaie(int(cpt.caisse)) if a_moi else "Comptoir de %s — tu as %s" % [cpt.par, Donnees.monnaie(etat.bourse)])
	if a_moi and int(cpt.caisse) > 0:
		hud._ligne("Des ventes ont eu lieu.", [["Relever la caisse", func(): Reseau.action_ext("cpt_relever", [int(cpt.id)])]])
	if cpt.vente.is_empty():
		hud._ligne("Rien n'est en vente.", [])
	for i in cpt.vente.size():
		var v: Dictionary = cpt.vente[i]
		var b := []
		if a_moi:
			b.append(["Retirer", func(): Reseau.action_ext("cpt_retirer", [int(cpt.id), i])])
		else:
			for q in ([1, 5] if int(v.n) >= 5 else [1]):
				if etat.bourse >= q * int(v.prix):
					b.append(["Acheter %d" % q, func(): Reseau.action_ext("cpt_acheter", [int(cpt.id), i, q, int(v.prix)])])
		hud._ligne("%s ×%d — %s pièce" % [v.desc, int(v.n), Donnees.monnaie(int(v.prix))], b)
	if not a_moi:
		return
	hud._titre("Mettre en vente (prix à la pièce)")
	for o in Inventaire.objets(etat.inventaire):
		if Inventaire.est_unique(o):
			continue
		_mise_en_vente(o, -1, "%s ×%d" % [Donnees.nom_objet(o), int(etat.inventaire[o])], int(etat.inventaire[o]))
	for e in Inventaire.exemplaires(etat.inventaire):
		if not e.has("lettre"):
			_mise_en_vente(e.o, int(e.u), Inventaire.decrire(e), 1)


func _mise_en_vente(o: String, uid: int, texte: String, n_max: int) -> void:
	var l := Label.new()
	l.text = texte
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 14)
	var prix := _prix()
	prix.min_value = 1
	prix.max_value = 100000
	prix.value = maxi(1, int(Donnees.commerce.articles.get(o, {}).get("prix", 5)))
	var b := [l, prix, _bouton("Vendre 1", func(): Reseau.action_ext("cpt_vendre", [int(cpt.id), o if uid < 0 else "", uid, 1, int(prix.value)]))]
	if n_max > 1:
		b.append(_bouton("Tout", func(): Reseau.action_ext("cpt_vendre", [int(cpt.id), o, -1, n_max, int(prix.value)])))
	_rangee(b)
