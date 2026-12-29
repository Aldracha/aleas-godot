class_name ParcellesVisuel
extends Node3D
## Parcelles sur le terrain (lot 8) : en ville, les panneaux des parcelles à vendre et les enseignes des échoppes ; hors
## des murs, rien ne se voit (retour de Cédric : bornes et panneaux cassaient l'immersion). Avec la touche P, ou pendant
## qu'on borne un terrain : bornes, panneaux et limites au sol (vert : à toi ; bleu : tu y as des droits ; jaune : à
## vendre ; rouge : à quelqu'un ; gris : à la ville). On ne crée que ce qui est autour du joueur.
## Le terrain qu'on borne se dessine en blanc, en rouge si une règle s'y oppose.

const COUL := {"moi": Color("58d060"), "droits": Color("58a8e8"), "vente": Color("f0d040"), "autre": Color("e05848"), "ville": Color("b8b8b8"), "attente": Color("f0a050")}

var etat: EtatClient
var limites := false                 # touche P
var _centre := Vector2(INF, INF)
var _sale := true
var _t := 0.0
var _trace: Node3D                   # le terrain en cours de bornage
var refus_trace := ""


func _init(p_etat: EtatClient) -> void:
	etat = p_etat
	etat.evenement.connect(func(ev):
		if ev.t in ["parcelle", "parcelle_retiree", "bornage"] or (ev.t == "structure" and ev.s.has("usages")):
			_sale = true)


func basculer() -> bool:
	limites = not limites
	_sale = true
	return limites


static func genre(p: Dictionary, cle: String) -> String:
	if p.statut == "provisoire":
		return "attente"
	if p.proprio == cle and cle != "":
		return "moi"
	if p.get("droits", {}).has(cle):
		return "droits"
	if p.statut == "a_vendre":
		return "vente"
	return "autre" if p.proprio != "" else "ville"


static func resume(p: Dictionary, cle: String) -> String:
	var t := "Parcelle %s (%d m²)" % [p.id, int(Cadastre.surface(p))]
	match genre(p, cle):
		"moi":
			return t + (" — tu la loues" if p.statut == "louee" else " — à toi")
		"droits":
			return t + " — à %s, tu y as des droits" % p.nom
		"attente":
			return t + (" — à toi si le prévôt accepte" if p.proprio == cle else " — demandé par %s, en attente du prévôt" % p.nom)
		"vente":
			if p.has("promis"):
				t += " (réservée à %s)" % ("toi" if p.promis.cle == cle else str(p.promis.nom))
			return t + " — à vendre %s, ou %s par saison" % [Donnees.monnaie(int(p.prix)), Donnees.monnaie(Cadastre.loyer(p))]
		"autre":
			return t + " — à %s" % p.nom
	return t + " — à la ville" + ("" if p.get("note_pub", "") == "" else " (%s)" % p.note_pub)


func _process(delta: float) -> void:
	_t += delta
	if not etat.bornage.is_empty() or _trace != null:
		if _t < 0.1:
			return
		_dessiner_trace()
	if _t < 0.4 and not _sale:
		return
	_t = 0.0
	var ici := Vector2(etat.pos.x, etat.pos.z)
	if _sale or ici.distance_to(_centre) > 12.0:
		_centre = ici
		_sale = false
		_refaire()


func _refaire() -> void:
	for c in get_children():
		if c != _trace:
			c.queue_free()
	var voir := limites or not etat.bornage.is_empty()
	var m := etat.monde
	var portee: float = float(Cadastre.reg("portee_affichage"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var traits := 0
	var poses := []
	for p in etat.cadastre.proches(_centre, portee):
		var k := Cadastre.contour(p)
		if not p.has("bat") and voir:
			for q in k:
				poses.append(Transform3D(Basis(), m.position_3d(q.x, q.y)))
		if p.statut == "a_vendre" and (p.zone == "ville" or limites):
			_panneau(p)
		if voir:
			var c: Color = COUL[genre(p, etat.cle)]
			for i in k.size():
				_ruban(st, k[i], k[(i + 1) % k.size()], c, k)
				traits += 1
	if not poses.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = Formes.mesh("borne_pierre")
		mm.instance_count = poses.size()
		for i in poses.size():
			mm.set_instance_transform(i, poses[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = Formes.materiau()
		add_child(mi)
	if traits > 0:
		add_child(_rubans(st))
	_enseignes(portee)


static func _rubans(st: SurfaceTool) -> MeshInstance3D:
	var mt := StandardMaterial3D.new()
	mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mt.vertex_color_use_as_albedo = true
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mt.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mt
	return mi


## Le terrain qu'on borne : piquets plantés, côtés déjà faits, et le côté qui suit le joueur.
func _dessiner_trace() -> void:
	if _trace != null:
		_trace.queue_free()
		_trace = null
	if etat.bornage.is_empty():
		_sale = true
		return
	_trace = Node3D.new()
	add_child(_trace)
	var pts: Array = etat.bornage.pts
	var ici := Vector2(etat.pos.x, etat.pos.z)
	var bout := etat.cadastre.accrocher(ici)
	var prevot: bool = etat.bornage.titre == "prevot"
	var ferme: bool = pts.size() >= 3 and ici.distance_to(Vector2(pts[0][0], pts[0][1])) < float(Donnees.bornage.reglages.fermer_a)
	var tous: Array = pts if ferme else pts + [[bout.x, bout.y]]
	refus_trace = etat.cadastre.refus_trace(etat.monde, tous, [], prevot, ferme)
	var c := Color("f4f0e0") if refus_trace == "" else Color("f06048")
	var k := Cadastre.poly(tous)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in k.size() - (0 if ferme else 1):
		_ruban(st, k[i], k[(i + 1) % k.size()], c, PackedVector2Array(), 0.7)
	if not ferme and k.size() >= 3:
		_ruban(st, k[k.size() - 1], k[0], Color(c, 0.35), PackedVector2Array(), 0.25)
	if k.size() > 1:
		_trace.add_child(_rubans(st))
	for i in k.size():
		var mi := MeshInstance3D.new()
		mi.mesh = Formes.mesh("piquet")
		mi.material_override = Formes.materiau()
		mi.position = etat.monde.position_3d(k[i].x, k[i].y)
		if i == pts.size():
			mi.transparency = 0.5
		_trace.add_child(mi)


## Ce qu'on dit en bas de l'écran pendant qu'on borne.
func texte_trace() -> String:
	var pts: Array = etat.bornage.pts
	var ici := Vector2(etat.pos.x, etat.pos.z)
	if refus_trace != "" and refus_trace != "Les côtés se croisent.":
		return refus_trace
	if pts.is_empty():
		return "[E ou clic] Planter la première borne"
	var tous := pts + [[ici.x, ici.y]]
	var t := {"bornes": pts if pts.size() >= 3 and ici.distance_to(Vector2(pts[0][0], pts[0][1])) < float(Donnees.bornage.reglages.fermer_a) else tous}
	if t.bornes == pts:
		return "[E ou clic] Fermer le terrain : %s" % _mesure(t)
	return "[E ou clic] Planter la borne %d%s" % [pts.size() + 1, "" if tous.size() < 3 else "   ·   %s   ·   on ferme à la première" % _mesure(t)]


static func _mesure(t: Dictionary) -> String:
	t.zone = Cadastre.zone_des_bornes(t.bornes)
	return "%d m², %s" % [int(Cadastre.surface(t)), Donnees.monnaie(Cadastre.prix_terrain(t))]


## Un ruban de 40 cm de haut qui suit le terrain, un peu en retrait pour que deux voisins se voient tous les deux.
func _ruban(st: SurfaceTool, a: Vector2, b: Vector2, c: Color, contour: PackedVector2Array, haut_m := 0.4) -> void:
	var retrait := Vector2.ZERO
	if not contour.is_empty():
		retrait = Vector2(-(b - a).y, (b - a).x).normalized() * 0.1
		if not Geometry2D.is_point_in_polygon((a + b) * 0.5 + retrait, contour):
			retrait = -retrait
	var n := maxi(1, ceili(a.distance_to(b) / 1.5))
	var bas := Color(c, 0.75 * c.a)
	var haut := Color(c, 0.12 * c.a)
	for i in n:
		var pts := []
		for t in [float(i) / n, float(i + 1) / n]:
			var q := a.lerp(b, t) + retrait
			pts.append(etat.monde.position_3d(q.x, q.y) + Vector3(0, 0.03, 0))
		var h := Vector3(0, haut_m, 0)
		for v in [[pts[0], bas], [pts[1], bas], [pts[1] + h, haut], [pts[0], bas], [pts[1] + h, haut], [pts[0] + h, haut]]:
			st.set_color(v[1])
			st.add_vertex(v[0])


func _panneau(p: Dictionary) -> void:
	if p.has("bat"):
		_panneau_mural(p)
		return
	var q := Cadastre.panneau(p)
	var n := Node3D.new()
	n.position = etat.monde.position_3d(q.x, q.y)
	# il regarde vers la ville (vers la place, pour les maisons)
	var v := (Capitale.centre() if not Donnees.capitale.is_empty() else Vector2.ZERO) - q
	n.rotation.y = atan2(v.x, 0.0) if absf(v.x) > absf(v.y) else atan2(0.0, v.y)
	var mi := MeshInstance3D.new()
	mi.mesh = Formes.mesh("panneau_vente")
	mi.material_override = Formes.materiau()
	n.add_child(mi)
	var lignes := [["À VENDRE", 34, 1.47], ["%s · %d m²" % [p.id, int(Cadastre.surface(p))], 25, 1.345], [Donnees.monnaie(int(p.prix)), 25, 1.225],
		["ou à louer, par saison", 19, 1.105], [Donnees.monnaie(Cadastre.loyer(p)), 25, 1.0]]
	for li in lignes:
		n.add_child(ecrire(li[0], li[1], Vector3(0, li[2], 0.05), 0.94, Color("2a1d10")))
	add_child(n)


## En ville, le panneau est accroché à la façade : jamais dans l'épaisseur du mur, ni sur une fenêtre, ni chez le voisin.
func _panneau_mural(p: Dictionary) -> void:
	var f := Cadastre.facade(int(p.bat))
	if f.is_empty():
		return
	var s: Dictionary = etat.structures.get(int(Donnees.capitale.id_premier_batiment) + int(p.bat), {})
	var sol: float = float(s.base_y) if s.has("base_y") else etat.monde.hauteur(f.ou.x, f.ou.y)
	var q: Vector2 = f.ou + f.n * (FormesBatiments.epaisseur(f.t) * 0.5 + 0.12)
	var n := Node3D.new()
	n.name = "panneau_" + str(p.id)
	n.position = Vector3(q.x, sol + float(f.haut), q.y)
	n.rotation.y = atan2(f.n.x, f.n.y)
	var mi := MeshInstance3D.new()
	mi.mesh = Formes.mesh("panneau_mural")
	mi.material_override = Formes.materiau()
	n.add_child(mi)
	for li in [["À VENDRE OU À LOUER", 27, 0.155], ["%s · %d m² · %s" % [p.id, int(Cadastre.surface(p)), Donnees.monnaie(int(p.prix))], 22, 0.02],
			["loyer : %s par saison" % Donnees.monnaie(Cadastre.loyer(p)), 18, -0.11]]:
		n.add_child(ecrire(li[0], li[1], Vector3(0, li[2], 0.034), 1.12, Color("2a1d10")))
	add_child(n)


## Une ligne de texte qui ne dépasse jamais de sa planche : trop longue, elle est écrite plus petit.
static func ecrire(texte: String, taille: int, ou: Vector3, largeur: float, couleur: Color) -> Label3D:
	var l := Label3D.new()
	l.text = texte
	l.font_size = taille * 2                 # deux fois plus fin, pour rester net de près
	l.pixel_size = 0.0019
	var larg := ThemeDB.fallback_font.get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size
	if larg > largeur:
		l.pixel_size *= largeur / larg
	l.outline_size = 0
	l.modulate = couleur
	l.position = ou
	l.visibility_range_end = 26.0
	return l


## Enseigne d'un bâtiment : celle qu'on a composée ; à défaut, une échoppe affiche au moins le nom de son tenancier.
static func enseigne_de(s: Dictionary) -> Dictionary:
	if s.has("enseigne"):
		return s.enseigne
	if Cadastre.usage(s, 0) == "echoppe":
		return {"texte": str(s.get("occupants", {}).get("0", {}).get("nom", s.get("par", ""))), "style": "planche", "motif": "", "couleur": "garance"}
	return {}


func _enseignes(portee: float) -> void:
	for b in etat.batiments.tous():
		var s: Dictionary = b.s
		if s.get("type", "") != "batiment" or _centre.distance_to(Vector2(float(s.x), float(s.z))) > portee:
			continue
		var E := enseigne_de(s)
		if E.is_empty():
			continue
		for mo in s.modules:
			if not Portes.est_porte(mo) or int(mo.n) != 0:
				continue
			var pm := Batiments.position_module(s, mo)
			var t: Array = b.portes.get(0, [[Vector2.ZERO, Vector2.RIGHT, ""]])[0]
			var nrm := Vector2(-(t[1] - t[0]).y, (t[1] - t[0]).x).normalized()
			if nrm.dot(pm - Vector2(float(s.x), float(s.z))) < 0.0:
				nrm = -nrm
			var n := Enseignes.creer(E)
			if str(E.style) == "fronton":
				n.position = Vector3(pm.x + nrm.x * 0.32, float(s.base_y) + 2.66, pm.y + nrm.y * 0.32)
				n.rotation.y = atan2(nrm.x, nrm.y)
			else:
				# en potence, perpendiculaire au mur, un peu à côté de la porte
				var cote := Vector2(-nrm.y, nrm.x) * 0.8
				n.position = Vector3(pm.x + nrm.x * 0.85 + cote.x, float(s.base_y) + 2.5, pm.y + nrm.y * 0.85 + cote.y)
				n.rotation.y = atan2(nrm.x, nrm.y) - PI / 2.0
			add_child(n)
			break
