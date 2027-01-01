class_name OutilsTerrain
extends RefCounted
## Les outils du mode créatif qui façonnent la carte : pinceaux du relief, rivières et lacs, mines. Creatif leur passe la souris.

const FERMER := 1.8                      # si près du premier point, on referme

var c: Creatif
var ui: InterfaceCreatif
var coup := {}                           # coup de pinceau en cours : {touches, zone, avant, bases, cible, depart, t}
var ys: Array = []                       # galerie en cours : la hauteur de chaque point posé
var _y := 0.0                            # et celle du point qu'on vise
var _rond: MeshInstance3D
var _t_sol := 0.0


func _init(p: Creatif) -> void:
	c = p
	ui = p.ui


# ================================================================ tout ce qui repose sur le sol le suit
## À prendre avant de changer le sol.
func avant_sol() -> Dictionary:
	var bases := {}
	for id in c.creation.elements:
		var e: Dictionary = c.creation.elements[id]
		if Creation.conteneur(e) and not e.has("sur"):
			bases[id] = Creation.sol_de(e, c.monde)
	return {"h": c.monde.hauteurs.duplicate(), "bases": bases}


static func _hauteur(h: PackedFloat32Array, T: int, x: float, z: float) -> float:
	var fx := clampf(x, 0.0, T - 1.001)
	var fz := clampf(z, 0.0, T - 1.001)
	var i := int(fz) * T + int(fx)
	return lerpf(lerpf(h[i], h[i + 1], fx - int(fx)), lerpf(h[i + T], h[i + T + 1], fx - int(fx)), fz - int(fz))


## Après : les objets et les gens montent ou descendent avec le sol, les maisons avec tout ce qu'elles contiennent.
func suivre_sol(avant: Dictionary, zone: Rect2i) -> void:
	var z := Rect2(zone).grow(10.0)
	var T := c.monde.taille
	var bouge := {}
	for id in avant.bases:
		if c.creation.elements.has(id) and VueCreation._touche(c.creation.elements[id], z):
			var d: float = Creation.sol_de(c.creation.elements[id], c.monde) - float(avant.bases[id])
			if absf(d) > 0.004:
				bouge[id] = d
	for id in c.creation.elements.keys():
		var e: Dictionary = c.creation.elements[id]
		if e.get("mine", false) or not e.has("y") or e.g == "galerie" or e.has("ys"):
			continue
		if e.has("dans"):
			if bouge.has(int(e.dans)):
				c.creation.modifier(id, {"y": float(e.y) + bouge[int(e.dans)]})
			continue
		if e.has("sur"):
			if bouge.has(int(e.sur)):
				var s: Dictionary = c.creation.elements[int(e.sur)]
				c.creation.modifier(id, {"y": FormesMaison.dessus(s, c.monde)})
				c.creation.recaler(id, e, c.monde)
			continue
		if not e.has("x") or not e.g in ["objet", "pnj"] or not z.has_point(Vector2(float(e.x), float(e.z))):
			continue
		var h0 := _hauteur(avant.h, T, float(e.x), float(e.z))
		var d := c.monde.hauteur(float(e.x), float(e.z)) - h0
		if absf(d) > 0.004 and absf(float(e.y) - h0) < 1.3:
			c.creation.modifier(id, {"y": float(e.y) + d})


## Un changement de l'eau, d'un bloc : le sol se creuse, et ce qui est dessus suit.
func changer_eau(f: Callable) -> void:
	var avant := avant_sol()
	f.call()
	c.vue.en_geste = true
	c.vue._a_suivre = Rect2i()
	c.vue.recomposer()
	var z := c.vue._a_suivre
	if z.has_area():
		suivre_sol(avant, z)
	c.vue.en_geste = false


# ================================================================ pinceaux
func rayon() -> float:
	return ui.pinceau_larg * 0.5


## À chaque image : le rond suit la souris, et le coup en cours s'applique.
func pinceau(delta: float) -> void:
	var actif := c.outil in ["relief", "peindre"] and not ui.survolee() and not c._regard
	if not actif:
		if _rond:
			_rond.visible = false
		if not coup.is_empty() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			finir_coup()
		return
	var r := c.rayon()
	var p := c.vue.sol(r[0], r[1], 900.0)
	_dessiner_rond(p)
	if coup.is_empty():
		return
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not coup.has("essai"):
		finir_coup()
		return
	if p == Vector3.INF:
		return
	coup.fin = p
	if c.outil == "relief" and c.cle == "rampe":
		return                                         # elle se fait au relâcher
	appliquer(Vector2(p.x, p.z), minf(delta, 0.05))


func commencer_coup() -> void:
	var r := c.rayon()
	var p := c.vue.sol(r[0], r[1], 900.0)
	if p == Vector3.INF or c.vue.sous:
		return
	demarrer(p)
	if not (c.outil == "relief" and c.cle == "rampe"):
		appliquer(Vector2(p.x, p.z), 0.03)


func demarrer(p: Vector3) -> void:
	c.creation.commencer("Peindre le sol" if c.outil == "peindre" else str(Creation.D().pinceaux[c.cle].nom))
	coup = avant_sol()
	coup.merge({"touches": {}, "zone": Rect2i(), "cible": ui.pinceau_cible if ui.pinceau_cible_fixe else p.y, "depart": p, "fin": p})
	c.vue.en_geste = true
	_t_sol = 0.0


## Un instant de pinceau en ce point.
func appliquer(q: Vector2, delta: float) -> void:
	var R := c.vue.relief
	var z: Rect2i
	if c.outil == "peindre":
		z = R.peindre(q, rayon(), ui.pinceau_force, int(c.cle), ui.pinceau_dur, coup.touches)
	else:
		var quoi := c.cle
		if Input.is_key_pressed(KEY_CTRL):
			quoi = {"monter": "creuser", "creuser": "monter"}.get(quoi, quoi)
		z = R.coup(quoi, q, rayon(), float(Creation.D().pinceaux[c.cle].get("force", 1.0)) * ui.pinceau_force * delta, coup.cible, ui.pinceau_dur, coup.touches)
	_zone(z)
	if c.outil == "peindre":
		c.vue.voirie.renaturer(z)
	else:
		R.montrer(z)
		_t_sol -= delta
		if _t_sol <= 0.0:                                # l'herbe, la roche et les arbres, quelques fois par seconde
			_t_sol = 0.2
			c.vue.sol_change(z.grow(2))
		ui.aide_vive("%.1f m" % c.monde.hauteur(q.x, q.y))


func _zone(z: Rect2i) -> void:
	if z.has_area():
		coup.zone = z if not (coup.zone as Rect2i).has_area() else (coup.zone as Rect2i).merge(z)


func finir_coup() -> void:
	if coup.is_empty():
		return
	var k := coup
	coup = {}
	var R := c.vue.relief
	if c.outil == "relief" and c.cle == "rampe":
		var a: Vector3 = k.depart
		var b: Vector3 = k.fin
		if Vector2(a.x - b.x, a.z - b.z).length() > 1.0:
			var z := R.rampe(Vector2(a.x, a.z), Vector2(b.x, b.z), a.y, b.y, rayon(), ui.pinceau_dur, k.touches)
			k.zone = z
			var L := Vector2(a.x - b.x, a.z - b.z).length()
			ui.message("Pente de %d %% sur %d m." % [roundi(absf(b.y - a.y) / L * 100.0), roundi(L)])
	garder(k.touches)
	if (k.zone as Rect2i).has_area():
		if c.outil != "peindre":
			R.montrer(k.zone)
			c.vue.sol_change(k.zone)
			suivre_sol(k, k.zone)
		else:
			c.vue.visuel.herbe.refaire_zone(Rect2(k.zone))
			c.vue.voirie.renaturer(k.zone)
	c.vue.en_geste = false
	c.creation.finir()
	ui.aide_vive("")


## Range les carrés touchés dans le projet.
func garder(touches: Dictionary) -> void:
	var R := c.vue.relief
	for q in touches:
		var e := R.ecrire(q)
		var id := int(R.carres[q][0]) if R.carres.has(q) else 0
		if e.is_empty():
			if id != 0:
				R.carres.erase(q)
				c.creation._mettre(id, null)
				c.creation.change.emit([id])
			continue
		if id == 0:
			id = c.creation._prochain
			c.creation._prochain += 1
		R.carres[q] = [id, e]                             # écrit d'ici : inutile de le relire
		c.creation._mettre(id, e)
		c.creation.change.emit([id])


func _dessiner_rond(p: Vector3) -> void:
	if _rond == null:
		_rond = MeshInstance3D.new()
		_rond.material_override = VueCreation.trait_visible(Color("ffe08a"))
		_rond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		c.add_child(_rond)
	_rond.visible = p != Vector3.INF
	if p == Vector3.INF:
		return
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	var ronds := [[Vector2(p.x, p.z), rayon()], [Vector2(p.x, p.z), rayon() * ui.pinceau_dur]]
	if not coup.is_empty() and c.cle == "rampe":
		var a: Vector3 = coup.depart
		ronds.append([Vector2(a.x, a.z), rayon()])
		im.surface_add_vertex(a + Vector3.UP * 0.2)
		im.surface_add_vertex(p + Vector3.UP * 0.2)
		var L := Vector2(a.x - p.x, a.z - p.z).length()
		ui.aide_vive("%d m, pente de %d %%" % [roundi(L), roundi(absf(p.y - a.y) / maxf(L, 0.1) * 100.0)])
	for x in ronds:
		if x[1] < 0.3:
			continue
		var avant := Vector3.INF
		for k in 49:
			var q: Vector2 = x[0] + Vector2.from_angle(TAU * k / 48.0) * x[1]
			var v := Vector3(q.x, maxf(c.monde.hauteur(q.x, q.y), c.monde.niveau(q.x, q.y)) + 0.12, q.y)
			if avant != Vector3.INF:
				im.surface_add_vertex(avant)
				im.surface_add_vertex(v)
			avant = v
	im.surface_end()
	_rond.mesh = im


# ================================================================ rivières et lacs
func eau_neuve(pts: Array, boucle: bool) -> Dictionary:
	var G: Dictionary = Creation.D().eaux[c.cle]
	var lac: bool = G.get("plein", false)
	return {"g": "eau", "genre": c.cle, "points": pts.map(func(q): return [q.x, q.y]), "ferme": boucle or lac or G.get("boucle", false), "plein": lac, "courbe": ui.eau_courbe and c.cle != "douves",
		"larg": ui.eau_larg if ui.eau_larg > 0.0 else float(G.larg), "prof": ui.eau_prof if ui.eau_prof > 0.0 else float(G.prof), "berge": int(G.berge)}


func finir_eau(boucle := false) -> void:
	var pts := c._trace.duplicate()
	c._trace.clear()
	c._trace_vu = []
	c._main_levee = 0
	var G: Dictionary = Creation.D().eaux[c.cle]
	var besoin := 3 if G.get("plein", false) or G.get("boucle", false) else 2
	if pts.size() >= besoin:
		c.creation.commencer("Creuser : %s" % str(G.nom).to_lower())
		poser_eau(eau_neuve(pts, boucle))
		c.creation.finir()
	elif pts.size() > 1:
		ui.message("Il faut au moins trois points pour faire le tour.")
	c._montrer_trace()


func poser_eau(e: Dictionary) -> int:
	var fait := [0]
	changer_eau(func(): fait[0] = c.creation.ajouter(e))
	var id: int = fait[0]
	c._degager(id)
	var R: Dictionary = c.vue.relief.profils.get(id, {})
	var ponts := 0
	for r in c.creation.elements:
		var x: Dictionary = c.creation.elements[r]
		if x.g == "route" and x.genre != "herbe" and VueCreation._touche(x, Cadastre.boite(R.l).grow(Eaux.larg(e))) and not Routes.passages_d_eau(x, c.monde).is_empty():
			ponts += 1
	if ponts > 0:
		ui.message("Une route passe ici : choisis-la, puis « Poser un pont ».")
	elif not R.lac and R.chute > 0.3:
		ui.message("%s : l'eau descend de %.1f m." % [str(Eaux.genre(e).nom), R.chute])
	return id


func montrer_eau(pts: Array) -> void:
	var boucle: bool = pts.size() > 3 and (pts.back() as Vector2).is_equal_approx(pts[0])
	if boucle:
		pts.pop_back()
	var G: Dictionary = Creation.D().eaux[c.cle]
	var rond: bool = G.get("plein", false) or G.get("boucle", false)
	if pts.size() < 2 or (rond and pts.size() < 3):
		for q in pts:
			c._trace_mi.add_child(c._bille(Vector3(q.x, c.monde.hauteur(q.x, q.y) + 0.1, q.y), 0.2, Color("7fd0ff")))
		return
	var e := eau_neuve(pts, boucle)
	var R := Eaux.profil(e, c.vue.relief.sol_brut, c.monde.niveau_eau, c.vue.relief.profils.values())
	c._trace_mi.add_child(Vignettes._mi(Eaux.ruban(R, c.monde), VueCreation.trait_visible(Color(0.30, 0.66, 0.95, 0.55), false)))
	var L := 0.0
	for k in R.l.size() - 1:
		L += (R.l[k] as Vector2).distance_to(R.l[k + 1])
	if R.lac:
		ui.aide_vive("%d m²" % roundi(Cadastre.aire(R.l)))
	else:
		ui.aide_vive("%d m%s" % [roundi(L), "" if R.chute < 0.1 else " · l'eau descend de %.1f m" % R.chute])


# ================================================================ mines
## Passer sous terre pour dessiner, ou remonter.
func passer(sous: bool) -> void:
	if sous == c.vue.sous:
		return
	if sous and ys.is_empty():
		var o := Vector2(c.cam.position.x, c.cam.position.z)
		var court := INF
		for e in c.vue.mines.entrees.values() + c.vue.mines.galeries.values():
			var q := Mines.pied(e) if e.g == "entree" else FormesMurs.points(e)[0]
			if q.distance_to(o) < court:
				court = q.distance_to(o)
				c.vue.mines.y_travail = float(e.y) if e.g == "entree" else float(e.ys[0])
		if court == INF:
			c.vue.mines.y_travail = c.monde.hauteur(o.x, o.y) - 8.0
	c.vue.passer(sous)
	if not sous:
		c.cam.position.y = maxf(c.cam.position.y, c.monde.hauteur(c.cam.position.x, c.cam.position.z) + 1.0)
	if ui.rayon == "mines":
		ui._options.call_deferred()
	ui.a_rafraichir()


## Poser une entrée : elle se tourne vers la pente, sauf si l'on a tourné la molette.
func entree_ici(p: Vector3, angle: float) -> Dictionary:
	var y1 := Mines.seuil({"x": p.x, "z": p.z, "a": angle}, c.vue.relief.sol_brut)
	return {"g": "entree", "x": p.x, "z": p.z, "a": fposmod(angle, 360.0), "larg": 3.0, "long": 9.0, "y": snappedf(y1 - 3.0, 0.05), "nom": nom_de_mine(), "roche": ui.mine_roche}


func nom_de_mine() -> String:
	var pris := c.creation.elements.values().filter(func(e): return e.g == "entree").map(func(e): return str(e.get("nom", "")))
	for n in ["Mine du Vallon", "Mine Vieille", "Fosse aux Corbeaux", "Mine du Roc", "Puits du Nord", "Mine des Brumes", "Galerie du Renard", "Mine Basse"]:
		if not n in pris:
			return n
	return "Mine %d" % (pris.size() + 1)


func point_galerie() -> Vector2:
	var r := c.rayon()
	c.vue.mines.regler_plafond(c.vue.mines.y_travail + 2.4)     # ce qui passe au-dessus s'efface
	c.vue.mines.y_travail = (float(ys.back()) if not ys.is_empty() else c.vue.mines.y_travail) + (c.haut_plus if not ys.is_empty() else 0.0)
	var s := c.vue.sol(r[0], r[1], 400.0)
	var h := c.vue.viser(r[0], r[1], [], VueCreation.PLEIN)
	if not h.is_empty() and int(h.id) == 0 and h.n.y > 0.7:
		s = h.p                                         # sur le sol d'une galerie déjà creusée
	if s == Vector3.INF:
		return Vector2.INF
	var q := Vector2(s.x, s.z)
	_y = c.vue.mines.y_travail
	if c._trace.size() > 2 and q.distance_to(c._trace[0]) < FERMER:
		_y = float(ys[0])
		return c._trace[0]
	if not Input.is_key_pressed(KEY_ALT):
		var a := c.vue.mines.accroche(q, 1.8, c.vue.mines.y_travail)
		if a.is_empty() and c._trace.is_empty():
			a = c.vue.mines.accroche(q)                      # le premier point : quelle que soit la profondeur
		if not a.is_empty():
			_y = a[1]
			return a[0]
	if c.pas > 0.0:
		q = q.snapped(Vector2(c.pas, c.pas))
	if not c._trace.is_empty() and (Input.is_key_pressed(KEY_SHIFT) or ui.mine_droits):
		var o: Vector2 = c._trace.back()
		var base: float = (o - c._trace[c._trace.size() - 2]).angle() if c._trace.size() > 1 else 0.0
		var g := base + snappedf((q - o).angle() - base, deg_to_rad(45.0 if ui.mine_droits and c._trace.size() > 1 else 15.0))
		q = o + Vector2.from_angle(g) * (q - o).dot(Vector2.from_angle(g))
	return q


## Un point vient de s'ajouter au tracé : on retient sa hauteur.
func point_pose() -> void:
	while ys.size() < c._trace.size():
		ys.append(snappedf(_y, 0.01))
	c.haut_plus = 0.0


func galerie_neuve(pts: Array, hauteurs: Array, boucle: bool) -> Dictionary:
	var G: Dictionary = Creation.D().galeries[c.cle]
	var plein: bool = G.get("plein", false)
	var e := {"g": "galerie", "genre": c.cle, "points": pts.map(func(q): return [q.x, q.y]), "ys": hauteurs.duplicate(), "larg": ui.mine_larg if ui.mine_larg > 0.0 else float(G.larg), "haut": ui.mine_haut if ui.mine_haut > 0.0 else float(G.haut),
		"brut": float(G.brut), "courbe": ui.mine_courbe, "ferme": boucle or plein, "plein": plein}
	if plein:
		e.larg = 1.0
		e.ys = hauteurs.map(func(_v): return hauteurs[0])
	return e


func finir_galerie(boucle := false) -> void:
	var pts := c._trace.duplicate()
	var h := ys.duplicate()
	ys.clear()
	c._trace.clear()
	c._trace_vu = []
	c.haut_plus = 0.0
	var plein: bool = Creation.D().galeries[c.cle].get("plein", false)
	if pts.size() >= (3 if plein else 2):
		c.creation.commencer("Creuser : %s" % str(Creation.D().galeries[c.cle].nom).to_lower())
		var id := c.creation.ajouter(galerie_neuve(pts, h, boucle))
		c.creation.finir()
		var s := c.vue.mines.souci(id)
		ui.message(s if s != "" else "Creusé. Tes prochaines galeries s'y accrocheront.")
	elif plein and pts.size() == 2:
		ui.message("Il faut au moins trois points pour faire une salle.")
	c._montrer_trace()


# ================================================================ chemins sous terre
## Le sol d'une galerie sous la souris, ou INF (de la roche).
func sol_vise(o: Vector3, dir: Vector3) -> Vector3:
	var h := c.vue.viser(o, dir, [], VueCreation.PLEIN)
	return h.p if not h.is_empty() and int(h.id) == 0 and h.n.y > 0.6 and not h.get("plan", false) else Vector3.INF


func point_chemin() -> Vector2:
	var r := c.rayon()
	var s := sol_vise(r[0], r[1])
	if s == Vector3.INF:                                 # à côté d'une galerie : on revient à son milieu
		var h := c.vue.sol(r[0], r[1], 400.0)
		var a := c.vue.mines.accroche(Vector2(h.x, h.z), 5.0) if h != Vector3.INF else []
		if a.is_empty():
			return Vector2.INF
		s = Vector3(a[0].x, a[1], a[0].y)
	c.vue.mines.y_travail = s.y
	var q := Vector2(s.x, s.z)
	_y = s.y
	if c._trace.size() > 2 and q.distance_to(c._trace[0]) < FERMER and absf(float(ys[0]) - _y) < 1.5:
		_y = float(ys[0])
		return c._trace[0]
	if Input.is_key_pressed(KEY_ALT):
		return q
	for id in c.vue.mines.chemins:                       # au bout d'un autre chemin
		if id > 0:
			var L := Mines.ligne(c.vue.mines.chemins[id])
			for k in [0, L[0].size() - 1]:
				if L[0][k].distance_to(q) < 1.2 and absf(L[1][k] - _y) < 1.5:
					_y = L[1][k]
					return L[0][k]
	var m := c.vue.mines.accroche(q, 0.7, _y)            # au milieu de la galerie
	if not m.is_empty():
		_y = m[1]
		return m[0]
	return q


func chemin_neuf(pts: Array, hauteurs: Array, boucle: bool) -> Dictionary:
	var e := {"g": "route", "genre": c.cle, "points": pts.map(func(q): return [q.x, q.y]), "ys": hauteurs.duplicate(), "ferme": boucle, "courbe": ui.chemin_courbe, "larg": ui.chemin_larg}
	if boucle:
		e.plein = ui.route_place
	return e


func finir_chemin(boucle := false) -> void:
	var pts := c._trace.duplicate()
	var h := ys.duplicate()
	ys.clear()
	c._trace.clear()
	c._trace_vu = []
	if pts.size() > 1:
		c.creation.commencer("Poser un chemin sous terre")
		c.creation.ajouter(chemin_neuf(pts, h, boucle))
		c.creation.finir()
		ui.message("Chemin posé. Il suit le sol, même si tu changes la galerie.")
	c._montrer_trace()


func montrer_chemin(pts: Array) -> void:
	var h := ys.duplicate()
	while h.size() < pts.size():
		h.append(_y)
	for k in pts.size():
		c._trace_mi.add_child(c._bille(Vector3(pts[k].x, float(h[k]) + 0.12, pts[k].y), 0.14, Color("ffd76a")))
	var boucle: bool = pts.size() > 3 and (pts.back() as Vector2).is_equal_approx(pts[0])
	if boucle:
		pts.pop_back()
		h.pop_back()
	if pts.size() > 1:
		var e := chemin_neuf(pts, h, boucle)
		c.vue.mines.chemin(-1, e)
		var L: PackedVector2Array = Mines.ligne(e)[0]
		var long := 0.0
		for k in L.size() - 1:
			long += L[k].distance_to(L[k + 1])
		ui.aide_vive("%d m" % roundi(long))


## Un chemin tout le long de cette galerie, ou une place dans cette salle.
func paver_galerie(id: int, genre: String) -> int:
	var e: Dictionary = c.creation.elements[id]
	if e.g == "entree":                                  # la descente, de la bouche au pied
		var b := Mines.bouche(e)
		var pied := Mines.pied(e)
		c.creation.commencer("Poser un chemin dans la descente")
		var d := c.creation.ajouter({"g": "route", "genre": genre, "points": [[b.x, b.y], [pied.x, pied.y]], "ys": [snappedf(c.vue.mines.seuil(e), 0.01), float(e.y)], "courbe": false, "larg": snappedf(maxf(0.8, float(e.get("larg", 3.0)) - 0.9), 0.1)})
		c.creation.finir()
		return d
	var n := {"g": "route", "genre": genre, "points": (e.points as Array).duplicate(true), "ys": (e.ys as Array).duplicate(), "courbe": e.get("courbe", false), "ferme": e.get("ferme", false)}
	if Mines.salle(e):
		n.plein = true
	else:
		n.larg = snappedf(maxf(0.8, Mines.champ(e, "larg") - 0.9), 0.1)
	c.creation.commencer("Poser un chemin dans la galerie")
	var neuf := c.creation.ajouter(n)
	c.creation.finir()
	return neuf


func montrer_galerie(pts: Array) -> void:
	var h := ys.duplicate()
	while h.size() < pts.size():
		h.append(_y)
	for k in pts.size():
		c._trace_mi.add_child(c._bille(Vector3(pts[k].x, float(h[k]) + 0.12, pts[k].y), 0.14, Color("ffd76a")))
	var boucle: bool = pts.size() > 3 and (pts.back() as Vector2).is_equal_approx(pts[0])
	if boucle:
		pts.pop_back()
		h.pop_back()
	var plein: bool = Creation.D().galeries[c.cle].get("plein", false)
	if pts.size() >= (3 if plein else 2):
		c._trace_mi.add_child(Vignettes._mi(Mines.apercu(galerie_neuve(pts, h, boucle)), VueCreation.trait_visible(Color(1.0, 0.80, 0.40, 0.45), false)))
	if pts.size() > 1:
		var a: Vector2 = pts[pts.size() - 2]
		var b: Vector2 = pts.back()
		var d: float = float(h.back()) - float(h[h.size() - 2])
		var roche := c.monde.hauteur(b.x, b.y) - float(h.back()) - 2.8
		ui.aide_vive("%.1f m%s · %s" % [a.distance_to(b), "" if absf(d) < 0.05 else (" · %s de %.1f m" % ["monte" if d > 0.0 else "descend", absf(d)]), "%d m de roche au-dessus" % roundi(roche) if roche > 0.5 else "à la surface"])
