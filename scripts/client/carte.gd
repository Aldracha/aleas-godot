class_name Carte
extends Control
## Carte (touche M, nuit de Noël) : il faut en avoir une dans son sac. Carte de la capitale (remparts, bâtiments,
## lieux) et carte de la vallée (relief, rivière, gués, capitale, tes bâtiments). Dessinée depuis les données du monde ;
## le joueur y voit où il est (flèche). Données : donnees/p9_cartes.json

var etat: EtatClient
var vue := "region"             # "ville" ou "region"
var _tex_region: ImageTexture
var _zone := Rect2()            # partie du monde affichée (mètres)
var _boutons: HBoxContainer
const TAILLE := 600.0


func _init(p_etat: EtatClient) -> void:
	etat = p_etat


func _ready() -> void:
	custom_minimum_size = Vector2(TAILLE, TAILLE + 40)
	size = custom_minimum_size
	_boutons = HBoxContainer.new()
	_boutons.position = Vector2(0, TAILLE + 6)
	add_child(_boutons)


static func cartes_possedees(inventaire: Dictionary) -> Array:
	var res := []
	for o in Inventaire.objets(inventaire):
		var c: String = str(Donnees.objets.get(o, {}).get("carte", ""))
		if c != "" and not c in res:
			res.append(c)
	return res


func ouvrir(quelle: String) -> void:
	vue = quelle
	var possedees := cartes_possedees(etat.inventaire)
	for b in _boutons.get_children():
		b.queue_free()
	for c in ["ville", "region"]:
		if c in possedees:
			var b := Button.new()
			b.text = "Capitale" if c == "ville" else "Vallée" if not Donnees.capitale.is_empty() else str(etat.carte.get("titre", "Région"))
			b.toggle_mode = true
			b.button_pressed = c == vue
			b.pressed.connect(func(): ouvrir(c))
			_boutons.add_child(b)
	var l := Label.new()
	l.text = "   (M ou Échap pour fermer)"
	_boutons.add_child(l)
	if vue == "ville":
		var c := Capitale.centre()
		var t: float = maxf(float(Donnees.cartes.get("ville", {}).get("taille", 120)), float(Donnees.capitale.rayon) * 2.0 + 24.0)
		_zone = Rect2(c - Vector2(t, t) * 0.5, Vector2(t, t))
	else:
		var m := etat.monde
		_zone = Rect2(Vector2.ZERO, Vector2(m.taille, m.taille) * m.espacement)
	queue_redraw()


var _pas := 1
var _places: Array = []              # noms déjà écrits (rectangles) : les suivants les évitent


## Image du relief : couleurs du sol, eau, ombrage des pentes (calculée une fois).
func _texture_region() -> ImageTexture:
	if _tex_region:
		return _tex_region
	var m := etat.monde
	var n := m.taille
	_pas = maxi(1, n / 512)              # sur une grande carte, un point sur deux suffit
	var img := Image.create(n / _pas, n / _pas, false, Image.FORMAT_RGBA8)
	var hmax: float = float(m.meta.get("hauteur_max", 100.0))
	for z in range(0, n - _pas + 1, _pas):
		for x in range(0, n - _pas + 1, _pas):
			var h := m.hauteurs[z * n + x]
			var eau := m.niveau(x, z)
			# teintes de carte : prés, bois, coteaux, roche
			var k := clampf((h - m.niveau_eau) / (hmax * 0.6), 0.0, 1.0)
			var c := Color("8fae64").lerp(Color("6d8f4c"), clampf(k * 3.0, 0.0, 1.0))
			if k > 0.33:
				c = c.lerp(Color("a39272"), clampf((k - 0.33) * 2.5, 0.0, 1.0))
			if k > 0.75:
				c = c.lerp(Color("cfc8bb"), clampf((k - 0.75) * 4.0, 0.0, 1.0))
			if h < eau:
				c = Color("4f86b0").lerp(Color("2d5f8a"), clampf((eau - h) / 3.0, 0.0, 1.0))
			else:
				var hx := m.hauteurs[z * n + mini(x + 1, n - 1)] - h
				var hz := m.hauteurs[mini(z + 1, n - 1) * n + x] - h
				var ombre := clampf(0.5 - (hx + hz) * 0.6, 0.0, 1.0)
				c = c.darkened(0.35 * (1.0 - ombre)).lightened(0.15 * ombre)
				if int(h) % 10 == 0 and absf(h - roundf(h)) < 0.25 and h > m.niveau_eau + 2.0:
					c = c.darkened(0.18)          # courbes de niveau, tous les 10 m
			# un léger ton parchemin
			c = c.lerp(Color("e8d9b5"), 0.15)
			img.set_pixel(x / _pas, z / _pas, c)
	_tex_region = ImageTexture.create_from_image(img)
	return _tex_region


func vers_ecran(p: Vector2) -> Vector2:
	return (p - _zone.position) / _zone.size * TAILLE


func _draw() -> void:
	_places.clear()
	draw_rect(Rect2(Vector2(-8, -8), Vector2(TAILLE + 16, TAILLE + 16)), Color("4a3a28"))
	var m := etat.monde
	var tex := _texture_region()
	var src := Rect2(_zone.position / m.espacement / _pas, _zone.size / m.espacement / _pas)
	draw_texture_rect_region(tex, Rect2(Vector2.ZERO, Vector2(TAILLE, TAILLE)), src)
	var police := get_theme_default_font()
	var echelle := TAILLE / _zone.size.x
	# capitale : remparts et tours
	if not Donnees.capitale.is_empty():
		var poly := Capitale.sommets()
		var pts := PackedVector2Array()
		for q in poly:
			pts.append(vers_ecran(q))
		pts.append(pts[0])
		draw_polyline(pts, Color("3b3530"), maxf(2.0, float(Donnees.capitale.epaisseur) * echelle), true)
		for t in Capitale.tours():
			draw_circle(vers_ecran(t.c), maxf(2.5, float(t.r) * echelle), Color("4a433c"))
	var cadre := PackedVector2Array([Vector2.ZERO, Vector2(TAILLE, 0), Vector2(TAILLE, TAILLE), Vector2(0, TAILLE)])
	if Donnees.dessinee:
		for el in Donnees.dessinee.creation.elements.values():
			if el.g == "route" and not Routes.dessous(el) and el.genre != "herbe" and not Routes.plein(el):
				for bout in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array(Array(Routes.ligne(el)).map(vers_ecran)), cadre):
					draw_polyline(bout, Color("cbb692"), maxf(1.5, Routes.larg(el) * echelle), true)
			elif el.g == "mur" and FormesMurs.ferme(el) and FormesMaison.est(el) and not el.has("sur"):
				draw_colored_polygon(PackedVector2Array(Array(FormesMurs.points(el)).map(vers_ecran)), Color("a4502f"))
			elif el.g == "mur" and FormesMurs.ep(el) > 0.5:
				draw_polyline(PackedVector2Array(Array(FormesMurs.points(el)).map(vers_ecran)), Color("3b3530"), 2.0, true)
	for v in Donnees.parcelles.get("voies", []):
		var trait_ := PackedVector2Array(v.points.map(func(q): return vers_ecran(Vector2(float(q[0]), float(q[1])))))
		for bout in Geometry2D.intersect_polyline_with_polygon(trait_, cadre):
			draw_polyline(bout, Color("cbb692"), maxf(1.5, float(v.largeur) * echelle), true)
	if Donnees.capitale.has("place"):
		draw_colored_polygon(PackedVector2Array(Array(Cadastre.poly(Donnees.capitale.place)).map(vers_ecran)), Color("cbb692"))
	# bâtiments (capitale et joueurs)
	for s in etat.structures.values():
		if not Batiments.est_batiment(s):
			if s.get("proprio", "") == etat.cle and vue == "region":
				draw_circle(vers_ecran(Vector2(s.x, s.z)), 2.5, Color("d0a020"))
			continue
		var c := float(Donnees.construction.reglages.case)
		var coins := PackedVector2Array()
		for uv in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			coins.append(vers_ecran(Batiments.vers_monde(s, uv.x * float(s.w) * c, uv.y * float(s.d) * c)))
		var mien: bool = s.get("proprio", "") == etat.cle
		var col := Color("d0a020") if mien else (Color("a4502f") if Capitale.est_ville(s) else Color("8a6440"))
		draw_colored_polygon(coins, col)
		coins.append(coins[0])
		draw_polyline(coins, Color("2a2018"), 1.0)
		if vue == "ville" and s.get("plan", "") in ["ville_taverne", "ville_chapelle", "ville_corps_de_garde", "rue_taverne", "rue_chapelle", "rue_garde", "rue_prevote", "rue_halle", "rue_halle_ateliers"]:
			_etiquette(police, vers_ecran(Vector2(s.x, s.z)) + Vector2(0, -10), str(s.nom))
	_cadastre()
	# lieux
	var lieux := []
	if vue == "ville" and not Donnees.parcelles.is_empty():
		lieux.append(["Prévôt", Vector2(float(Donnees.parcelles.prevot.x), float(Donnees.parcelles.prevot.z))])
		lieux.append(["Éleveuse", Vector2(float(Donnees.elevage.eleveuse.x), float(Donnees.elevage.eleveuse.z))])
		lieux.append(["Barbière", Vector2(float(Donnees.apparence.barbier.x), float(Donnees.apparence.barbier.z))])
	if vue == "ville":
		for q in Capitale.portes():
			lieux.append([q.nom, q.e])
		for mo in Donnees.capitale.get("monuments", []):
			lieux.append([str(mo.type).capitalize(), Vector2(float(mo.x), float(mo.z))])
		for r in Capitale.rampes():
			lieux.append(["Escalier", Vector2(r.centre)])
		lieux.append(["Le Veilleur", m.point("veilleur")])
		lieux.append(["Marchande", m.point("marchande")])
		lieux.append(["Intendant", m.point("intendant")])
		lieux.append(["Architecte", Vector2(float(Donnees.construction.architecte.x), float(Donnees.construction.architecte.z))])
		for l_s in Donnees.foi.lieux_sacres.values():
			lieux.append(["Autel", Vector2(float(l_s.x), float(l_s.z))])
	else:
		if not Donnees.capitale.is_empty():
			lieux.append(["Capitale", Capitale.centre() + Vector2(0, -float(Donnees.capitale.rayon) - 6.0)])
		if Donnees.dessinee:
			for p in Donnees.dessinee.passages:
				lieux.append(["Vers " + Cartes.titre(p.vers) if p.nom == "" else p.nom, Vector2(p.x, p.z)])
			for el in Donnees.dessinee.creation.elements.values():
				if el.g == "entree":
					lieux.append([Mines.nom(el), Mines.bouche(el)])
				elif el.g == "eau" and str(el.get("nom", "")) != "":
					lieux.append([str(el.nom), FormesMurs.points(el)[0]])
		for q in Donnees.capitale.get("ponts", []):
			lieux.append(["Pont", Vector2(float(q.x), float(q.z))])
		if not Donnees.depouilles.is_empty():
			lieux.append(["Cimetière", Vector2(float(Donnees.depouilles.cimetiere.x), float(Donnees.depouilles.cimetiere.z))])
		for g in Donnees.grottes:
			if Grottes.bouche(g).distance_to(Vector2(etat.pos.x, etat.pos.z)) < 60.0 or g.nom in etat.connues:
				lieux.append([str(g.nom), Grottes.bouche(g)])
		for g in m.meta.get("gues", []):
			lieux.append(["Gué", Vector2(float(g.x), float(g.z))])
		# (les repaires de brigands ne figurent pas sur les cartes vendues…)
	for l in lieux:
		var e := vers_ecran(l[1])
		if not Rect2(Vector2.ZERO, Vector2(TAILLE, TAILLE)).has_point(e):
			continue
		draw_circle(e, 3.0, Color("2a2018"))
		_etiquette(police, e + Vector2(0, -8), l[0])
	# le joueur
	var pj := vers_ecran(Vector2(etat.pos.x, etat.pos.z))
	if Rect2(Vector2.ZERO, Vector2(TAILLE, TAILLE)).has_point(pj):
		var yaw: float = get_meta("yaw", 0.0)
		var avant := Vector2(-sin(yaw), -cos(yaw))
		var cote := Vector2(-avant.y, avant.x)
		draw_colored_polygon(PackedVector2Array([pj + avant * 9.0, pj - avant * 5.0 + cote * 5.0, pj - avant * 5.0 - cote * 5.0]), Color("c8202a"))
		draw_arc(pj, 10.0, 0, TAU, 20, Color(1, 1, 1, 0.8), 1.5)
	# titre et échelle
	_etiquette(police, Vector2(TAILLE * 0.5, 20), "Carte de la capitale" if vue == "ville" else ("Carte de la vallée" if not Donnees.capitale.is_empty() else str(etat.carte.get("titre", ""))), 20)
	var dix := 10.0 if vue == "ville" else 100.0
	draw_line(Vector2(20, TAILLE - 20), Vector2(20 + dix * echelle, TAILLE - 20), Color("2a2018"), 3.0)
	draw_string(police, Vector2(20, TAILLE - 26), "%d m" % int(dix), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("2a2018"))


## Couche « cadastre » : les parcelles à soi, à vendre, aux autres (mêmes couleurs que la touche P).
func _cadastre() -> void:
	for p in etat.cadastre.parcelles.values():
		if (p.zone == "ville") != (vue == "ville"):
			continue
		var g := ParcellesVisuel.genre(p, etat.cle)
		if g == "ville":
			continue
		var c: Color = ParcellesVisuel.COUL[g]
		var k := PackedVector2Array(Array(Cadastre.contour(p)).map(vers_ecran))
		draw_colored_polygon(k, Color(c, 0.3 if g != "vente" else 0.12))
		k.append(k[0])
		draw_polyline(k, c.darkened(0.15), 1.5)


func _etiquette(police: Font, p: Vector2, texte: String, taille := 13) -> void:
	var l := police.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	# là où aucun autre nom n'est déjà écrit : au-dessus, en dessous, à droite, à gauche ; sinon plus haut, plus bas
	var ou := p
	for d in [Vector2.ZERO, Vector2(0, 22), Vector2(l * 0.5 + 9, 11), Vector2(-l * 0.5 - 9, 11), Vector2(0, -14), Vector2(0, 36), Vector2(l * 0.4, -16), Vector2(-l * 0.4, 26)]:
		var r := Rect2(p + d - Vector2(l * 0.5, taille * 0.85), Vector2(l, taille * 1.1))
		if not _places.any(func(q): return q.intersects(r)):
			ou = p + d
			_places.append(r)
			break
	ou.x = clampf(ou.x, l * 0.5 + 3.0, TAILLE - l * 0.5 - 3.0)
	draw_string_outline(police, ou - Vector2(l * 0.5, 0), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 4, Color("f2e8d0"))
	draw_string(police, ou - Vector2(l * 0.5, 0), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Color("2a2018"))
