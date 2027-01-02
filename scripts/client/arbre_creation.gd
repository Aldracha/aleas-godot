class_name ArbreCreation
extends PanelContainer
## Artisanat en arbre (lot 3, touche F, ou E devant un poste de travail) : les matières premières à gauche, ce qu'on en
## tire vers la droite. Un clic sur un objet allume sa branche (ce qu'il faut, ce qu'il permet) et montre sa fiche.
## L'arbre se construit tout seul depuis les recettes : une recette ajoutée dans les données y apparaît.

const FAMILLES := [["outils", "Outils et armes"], ["matieres", "Matériaux"], ["vetements", "Vêtements et sacs"],
	["meubles", "Meubles et maison"], ["cuisine", "Cuisine"], ["tout", "Tout"]]
const L_COL := 205.0
const H_LIGNE := 44.0
const L_NOEUD := 158.0

var etat: EtatClient
var poste := ""                    # poste ouvert avec E ("" : partout)
var famille := "outils"
var choix := ""                    # objet choisi
var _prof := {}                    # objet -> colonne
var _recette_de := {}              # objet -> [ids de recettes]
var _noeuds := {}                  # objet -> Button
var _variante := {}                # objet -> laquelle de ses recettes on montre (la truite ou la carpe, au feu…)
var _onglets: HBoxContainer
var _toile: Control
var _fiche: VBoxContainer
var _titre: Label
var _file := {}                    # fabrication à la suite : {id, reste, t}


func _init(p_etat: EtatClient) -> void:
	etat = p_etat


func _ready() -> void:
	custom_minimum_size = Vector2(1060, 600)
	size = custom_minimum_size
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.09, 0.085, 0.075, 0.97)
	st.set_corner_radius_all(6)
	st.set_content_margin_all(12)
	st.border_color = Color("6b5636")
	st.set_border_width_all(1)
	add_theme_stylebox_override("panel", st)
	var v := VBoxContainer.new()
	add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	_titre = Label.new()
	_titre.add_theme_font_size_override("font_size", 20)
	_titre.modulate = Color("e8d090")
	_titre.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_titre)
	_onglets = HBoxContainer.new()
	h.add_child(_onglets)
	var corps := HBoxContainer.new()
	corps.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.add_theme_constant_override("separation", 12)
	v.add_child(corps)
	var sc := ScrollContainer.new()
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	corps.add_child(sc)
	_toile = Control.new()
	_toile.draw.connect(_dessiner)
	sc.add_child(_toile)
	var cadre := PanelContainer.new()
	var st2 := StyleBoxFlat.new()
	st2.bg_color = Color(1, 1, 1, 0.045)
	st2.set_corner_radius_all(5)
	st2.set_content_margin_all(12)
	cadre.add_theme_stylebox_override("panel", st2)
	cadre.custom_minimum_size.x = 290
	corps.add_child(cadre)
	_fiche = VBoxContainer.new()
	_fiche.add_theme_constant_override("separation", 6)
	cadre.add_child(_fiche)
	var aide := Label.new()
	aide.text = "Vert : possible ici et maintenant · Clair : il manque quelque chose · Sombre : talent à débloquer · Échap : fermer"
	aide.add_theme_font_size_override("font_size", 12)
	aide.modulate = Color(1, 1, 1, 0.55)
	v.add_child(aide)
	_indexer()


# ================================================================ données
static func recettes_artisanat() -> Dictionary:
	var res := {}
	for r in Donnees.recettes:
		if typeof(Donnees.recettes[r]) == TYPE_DICTIONARY and not Donnees.recettes[r].has("place") and not Donnees.recettes[r].get("produit", {}).is_empty():
			res[r] = Donnees.recettes[r]
	return res


func _indexer() -> void:
	var R := _recettes()
	for r in R:
		for o in R[r].produit:
			if not _recette_de.has(o):
				_recette_de[o] = []
			_recette_de[o].append(r)
	for o in _recette_de:
		_profondeur(o, [])


## Tout ce qui peut servir à le faire, toutes recettes confondues.
func _ingredients(o: String) -> Array:
	var l := []
	for r in _recette_de.get(o, []):
		for i in rec_de(r).ingredients:
			if not i in l:
				l.append(i)
	return l


## La recette montrée dans la fiche : celle qu'on a choisie, sinon la première faisable, sinon la première.
func _id_recette(o: String) -> String:
	var l: Array = _recette_de[o]
	if _variante.has(o):
		return l[int(_variante[o]) % l.size()]
	for r in l:
		if _faisable(rec_de(r)):
			return r
	return l[0]


## Colonne d'un objet : 0 pour une matière première, sinon un cran après son ingrédient le plus élaboré.
func _profondeur(o: String, chemin: Array) -> int:
	if _prof.has(o):
		return _prof[o]
	if not _recette_de.has(o) or o in chemin:
		_prof[o] = 0
		return 0
	var m := 0
	for i in _ingredients(o):
		m = maxi(m, _profondeur(i, chemin + [o]))
	_prof[o] = m + 1
	return m + 1


# ---- ce que l'arbre à bâtir (ArbreBatir) redéfinit
func _recettes() -> Dictionary:
	return recettes_artisanat()


func rec_de(r: String) -> Dictionary:
	return Donnees.recettes[r]


func _nom(o: String) -> String:
	return Donnees.nom_objet(o)


func _famille(o: String) -> String:
	return famille_de(o)


func _liste_familles() -> Array:
	return FAMILLES


func _nom_ecran() -> String:
	return "Artisanat"


## Haut de la fiche : description et chiffres de l'objet choisi.
func _presenter(o: String) -> void:
	var def: Dictionary = Donnees.objets.get(o, {})
	if def.has("description"):
		_ajouter(str(def.description), 13, Color(1, 1, 1, 0.7))
	var infos := []
	for k in [["degats", "dégâts %d"], ["chaleur", "chaleur +%d °C"], ["protection", "protection %d"], ["faim", "faim +%d"], ["capacite_bonus", "porte %d kg de plus"]]:
		if def.has(k[0]):
			infos.append(k[1] % int(def[k[0]]))
	infos.append("%s kg" % str(snappedf(float(def.get("poids", 0.0)), 0.01)).replace(".", ","))
	_ajouter(" · ".join(infos), 13, Color(1, 1, 1, 0.7))


## Bas de la fiche : ce qu'on peut faire.
func _agir(id: String, rec: Dictionary) -> void:
	var n_prod := int(rec.produit[choix])
	if n_prod > 1:
		_ajouter("Donne %d à la fois." % n_prod, 13, Color(1, 1, 1, 0.7))
	if rec.get("qualite", false):
		var talent := str(rec.get("xp", rec.get("talent", "")))
		var niveau := float(etat.niveaux.get(talent, 0.0))
		_ajouter("Qualité, avec ton niveau %d en %s" % [int(niveau), Donnees.nom_talent(talent)], 13, Color("e8d090"))
		_fiche.add_child(ArbreTalents.barre_qualite(niveau))
	var h := HBoxContainer.new()
	_fiche.add_child(h)
	for q in [1, 5]:
		var f := Button.new()
		f.text = "Fabriquer" if q == 1 else "×5"
		f.disabled = not _faisable(rec)
		f.pressed.connect(func(): lancer(id, q))
		h.add_child(f)
	if not _file.is_empty():
		_ajouter("Fabrication : encore %d…" % int(_file.reste), 13, Color("e8d090"))


static func famille_de(o: String) -> String:
	var def: Dictionary = Donnees.objets.get(o, {})
	match str(def.get("type", "")):
		"Outil":
			return "vetements" if def.get("emplacement", "") in ["dos", "ceinture"] else "outils"
		"Arme", "Munition", "Piège":
			return "outils"
		"Vêtement", "Armure", "Sac":
			return "vetements"
		"Meuble":
			return "meubles"
		"Alimentation":
			return "cuisine"
	return "matieres"


## Les objets à montrer : les produits de la famille (ou du poste ouvert) et tout ce qu'il faut pour les obtenir.
func objets_visibles() -> Array:
	var res := []
	var pile := []
	for o in _recette_de:
		if poste != "":
			if _recette_de[o].any(func(r): return str(rec_de(r).get("poste", rec_de(r).get("station", ""))) == poste):
				pile.append(o)
		elif famille == "tout" or _famille(o) == famille:
			pile.append(o)
	while not pile.is_empty():
		var o: String = pile.pop_back()
		if o in res:
			continue
		res.append(o)
		if _recette_de.has(o):
			for i in _ingredients(o):
				pile.append(i)
	return res


# ================================================================ affichage
func ouvrir(p_poste := "") -> void:
	poste = p_poste
	visible = true
	construire()


func fermer() -> void:
	visible = false
	poste = ""
	_file = {}


func construire() -> void:
	for c in _onglets.get_children():
		c.queue_free()
	if poste != "":
		_titre.text = "Artisanat — %s" % str(Donnees.atelier.postes.get(poste, {}).get("nom", "Feu de camp"))
		var tous := Button.new()
		tous.text = "Voir tout l'artisanat"
		tous.pressed.connect(func(): ouvrir(""))
		_onglets.add_child(tous)
		if poste == str(Donnees.couture.reglages.poste):
			var cou := Button.new()
			cou.text = "Atelier de couture : composer un vêtement…"
			cou.pressed.connect(func(): Reseau.action_ext("cou_ouvrir", [-1]))
			_onglets.add_child(cou)
	else:
		_titre.text = _nom_ecran()
		for f in _liste_familles():
			var b := Button.new()
			b.text = f[1]
			b.toggle_mode = true
			b.button_pressed = f[0] == famille
			b.pressed.connect(func():
				famille = f[0]
				choix = ""
				construire())
			_onglets.add_child(b)
	for c in _toile.get_children():
		c.queue_free()
	_noeuds.clear()
	var visibles := objets_visibles()
	if not choix in visibles:
		choix = ""
		for o in visibles:
			if _recette_de.has(o) and (choix == "" or (_fabricable(o) and not _fabricable(choix))):
				choix = o
	var places := _placer(visibles)
	var bas := 0.0
	var droite := 0.0
	for o in places:
		var b := Button.new()
		b.position = places[o]
		b.size = Vector2(L_NOEUD, 34)
		b.clip_text = true
		b.add_theme_font_size_override("font_size", 13)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func():
			choix = o
			rafraichir())
		_toile.add_child(b)
		_noeuds[o] = b
		bas = maxf(bas, places[o].y + H_LIGNE)
		droite = maxf(droite, places[o].x + L_NOEUD + 10.0)
	_toile.custom_minimum_size = Vector2(droite, bas)
	rafraichir()


## Colonnes par profondeur ; dans une colonne, on ordonne selon la hauteur moyenne des voisins (moins de croisements).
func _placer(visibles: Array) -> Dictionary:
	var cols := {}
	for o in visibles:
		var p: int = _prof.get(o, 0)
		if not cols.has(p):
			cols[p] = []
		cols[p].append(o)
	var rang := {}
	for p in cols:
		cols[p].sort_custom(func(a, b): return _nom(a) < _nom(b))
		for k in cols[p].size():
			rang[cols[p][k]] = float(k) * 10.0 / maxf(1.0, cols[p].size())
	var voisins := {}
	for o in visibles:
		voisins[o] = []
	for o in visibles:
		if _recette_de.has(o):
			for i in _ingredients(o):
				if i in visibles:
					voisins[o].append(i)
					voisins[i].append(o)
	for tour in 6:
		for p in cols:
			var moyenne := {}
			for o in cols[p]:
				var s := 0.0
				for v in voisins[o]:
					s += rang[v]
				moyenne[o] = s / voisins[o].size() if not voisins[o].is_empty() else rang[o]
			cols[p].sort_custom(func(a, b): return moyenne[a] < moyenne[b])
			for k in cols[p].size():
				rang[cols[p][k]] = float(k) * 10.0 / maxf(1.0, cols[p].size())
	var maxi_l := 1
	for p in cols:
		maxi_l = maxi(maxi_l, cols[p].size())
	var res := {}
	for p in cols:
		var decal: float = (maxi_l - cols[p].size()) * H_LIGNE * 0.5
		for k in cols[p].size():
			res[cols[p][k]] = Vector2(6.0 + p * L_COL, 6.0 + decal + k * H_LIGNE)
	return res


func rafraichir() -> void:
	if not visible:
		return
	var branche := _branche(choix)
	for o in _noeuds:
		var b: Button = _noeuds[o]
		var n := _quantite(o)
		b.text = "%s%s" % [_nom(o), "  ×%d" % n if n > 0 else ""]
		var fond := Color("3a352c")
		if _recette_de.has(o):
			fond = Color("3f6b3a") if _fabricable(o) else (Color("2a2825") if not _talent_ok(o) else Color("5a4d36"))
		elif n > 0:
			fond = Color("4a4a52")
		var sb := StyleBoxFlat.new()
		sb.bg_color = fond
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 8
		sb.content_margin_right = 6
		if o == choix:
			sb.border_color = Color("f0d890")
			sb.set_border_width_all(2)
		for etat_b in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(etat_b, sb)
		b.modulate.a = 1.0 if choix == "" or o in branche else 0.42
	_toile.queue_redraw()
	_remplir_fiche()


func _quantite(o: String) -> int:
	if Inventaire.est_unique(o):
		return Inventaire.exemplaires(etat.inventaire, o).size()
	return int(etat.inventaire.get(o, 0))


## La branche d'un objet : ce qu'il faut pour le faire (jusqu'aux matières premières) et ce qu'il permet de faire.
func _branche(o: String) -> Array:
	if o == "":
		return []
	var res := [o]
	var pile := [o]
	while not pile.is_empty():
		var x: String = pile.pop_back()
		if _recette_de.has(x):
			for i in _ingredients(x):
				if not i in res:
					res.append(i)
					pile.append(i)
	for y in _recette_de:
		if o in _ingredients(y) and not y in res:
			res.append(y)
	return res


func _dessiner() -> void:
	var branche := _branche(choix)
	for o in _noeuds:
		if not _recette_de.has(o):
			continue
		for i in _ingredients(o):
			if not _noeuds.has(i):
				continue
			var a: Vector2 = _noeuds[i].position + Vector2(L_NOEUD, 17)
			var b: Vector2 = _noeuds[o].position + Vector2(0, 17)
			var vif: bool = o in branche and i in branche and (o == choix or i == choix or i in _branche(o))
			var pts := PackedVector2Array()
			for k in 17:
				pts.append(a.bezier_interpolate(a + Vector2(34, 0), b - Vector2(34, 0), b, k / 16.0))
			_toile.draw_polyline(pts, Color("e8d090") if vif else Color(1, 1, 1, 0.13), 2.0 if vif else 1.2, true)


# ================================================================ fiche de l'objet choisi
func _ajouter(t: String, taille := 14, c := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", taille)
	l.modulate = c
	_fiche.add_child(l)
	return l


func _remplir_fiche() -> void:
	for c in _fiche.get_children():
		c.queue_free()
	if choix == "":
		_ajouter("Choisis un objet dans l'arbre.", 14, Color(1, 1, 1, 0.6))
		return
	_ajouter(_nom(choix), 19, Color("f0e0b0"))
	_presenter(choix)
	if not _recette_de.has(choix):
		_ajouter("Matière première : elle se récolte, s'achète ou se trouve.", 13, Color(1, 1, 1, 0.6))
		return
	var id := _id_recette(choix)
	var rec: Dictionary = rec_de(id)
	if _recette_de[choix].size() > 1:
		var n_v: int = _recette_de[choix].find(id)
		var bv := Button.new()
		bv.text = "%s   (%d / %d) ▸" % [rec.nom, n_v + 1, _recette_de[choix].size()]
		bv.tooltip_text = "Une autre façon de le faire"
		bv.pressed.connect(func():
			_variante[choix] = n_v + 1
			_remplir_fiche())
		_fiche.add_child(bv)
	_ajouter("Il faut", 15, Color("e8d090"))
	for i in rec.ingredients:
		var a := int(etat.inventaire.get(i, 0))
		var n := int(rec.ingredients[i])
		var b := Button.new()
		b.text = "%s   %d / %d" % [Donnees.nom_objet(i), a, n]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.flat = true
		b.add_theme_color_override("font_color", Color("a8e090") if a >= n else Color("f0a080"))
		b.tooltip_text = "Voir dans l'arbre"
		b.pressed.connect(func():
			if _noeuds.has(i):
				choix = i
				rafraichir())
		_fiche.add_child(b)
	for c in _conditions(rec):
		_ajouter(("✓ " if c[1] else "✗ ") + c[0], 13, Color("a8e090") if c[1] else Color("f0a080"))
	_agir(id, rec)


## [texte, rempli] : poste, feu, outil, talent.
func _conditions(rec: Dictionary) -> Array:
	var res := []
	if rec.has("station"):
		res.append(["Près d'un feu", _feu_a_portee()])
	if rec.has("poste"):
		res.append(["%s (ou atelier)" % str(Donnees.atelier.postes[rec.poste].nom), poste_a_portee(etat, str(rec.poste))])
	if rec.has("outil"):
		var a_outil: bool = Inventaire.exemplaires(etat.inventaire).any(func(e): return Donnees.objets[e.o].get("outil", "") == rec.outil) \
			or Donnees.objets.get(etat.equipement.get("main", {}).get("o", ""), {}).get("outil", "") == rec.outil
		res.append(["Outil : %s" % rec.outil, a_outil])
	if rec.has("talent"):
		res.append(["Talent : %s" % Donnees.nom_talent(rec.talent), rec.talent in etat.talents])
	if rec.has("niveau"):
		res.append(["Niveau %d en %s" % [int(rec.niveau), Donnees.nom_talent(rec.xp).to_lower()], float(etat.niveaux.get(rec.xp, 0.0)) >= float(rec.niveau)])
	return res


func _talent_ok(o: String) -> bool:
	return _recette_de[o].any(func(r): return not rec_de(r).has("talent") or rec_de(r).talent in etat.talents)


func _fabricable(o: String) -> bool:
	return _recette_de.has(o) and _recette_de[o].any(func(r): return _faisable(rec_de(r)))


func _faisable(rec: Dictionary) -> bool:
	for i in rec.ingredients:
		if int(etat.inventaire.get(i, 0)) < int(rec.ingredients[i]):
			return false
	return _conditions(rec).all(func(c): return c[1])


func _feu_a_portee() -> bool:
	var ici := Vector2(etat.pos.x, etat.pos.z)
	var portee := float(Donnees.regles.actions.portee_station)
	if ici.distance_to(etat.monde.point("feu_village")) < portee:
		return true
	for s in etat.structures.values():
		if s.type == "feu_de_camp" and not s.get("eteint", false) and ici.distance_to(Vector2(float(s.x), float(s.z))) <= portee:
			return true
	return Atres.proche(etat.batiments, etat.pos, portee + 0.6)          # la cheminée de la maison où l'on est


static func poste_a_portee(etat: EtatClient, type: String) -> bool:
	var ici := Vector2(etat.pos.x, etat.pos.z)
	var portee := float(Donnees.regles.actions.portee_station)
	for s in etat.structures.values():
		if (s.type == type or s.type == "atelier") and ici.distance_to(Vector2(float(s.x), float(s.z))) <= portee + float(Donnees.recettes.get(s.type, {}).get("emprise", 1.0)):
			return true
	for p in Artisanat.postes_du_village(Donnees.monde):
		if p.type == type and ici.distance_to(Vector2(p.x, p.z)) <= portee + 0.5:
			return true
	return false


# ================================================================ fabriquer (une ou plusieurs fois à la suite)
func lancer(id: String, n: int) -> void:
	Reseau.action("fabriquer", Donnees.recettes.keys().find(id))
	_file = {"id": id, "reste": n - 1, "t": Time.get_ticks_msec() + 1100} if n > 1 else {}
	_remplir_fiche()


func _process(_delta: float) -> void:
	if not visible or _file.is_empty() or Time.get_ticks_msec() < int(_file.t):
		return
	if int(_file.reste) <= 0 or not _faisable(Donnees.recettes[_file.id]):
		_file = {}
	else:
		Reseau.action("fabriquer", Donnees.recettes.keys().find(_file.id))
		_file.reste = int(_file.reste) - 1
		_file.t = Time.get_ticks_msec() + 1100
	_remplir_fiche()
