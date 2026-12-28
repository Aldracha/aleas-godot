class_name ParcellesVisuel
extends Node3D
## Parcelles sur le terrain (lot 8) : en ville, les panneaux des parcelles à vendre et les enseignes des échoppes ; hors
## des murs, rien ne se voit (retour de Cédric : bornes et panneaux cassaient l'immersion). Avec la touche P : bornes,
## panneaux et limites au sol (vert : à toi ; bleu : tu y as des droits ; jaune : à vendre ; rouge : à
## quelqu'un ; gris : à la ville). On ne crée que ce qui est autour du joueur.

const COUL := {"moi": Color("58d060"), "droits": Color("58a8e8"), "vente": Color("f0d040"), "autre": Color("e05848"), "ville": Color("b8b8b8")}

var etat: EtatClient
var limites := false                 # touche P
var _centre := Vector2(INF, INF)
var _sale := true
var _t := 0.0


func _init(p_etat: EtatClient) -> void:
	etat = p_etat
	etat.evenement.connect(func(ev):
		if ev.t in ["parcelle", "parcelle_retiree"] or (ev.t == "structure" and ev.s.has("usages")):
			_sale = true)


func basculer() -> bool:
	limites = not limites
	_sale = true
	return limites


static func genre(p: Dictionary, cle: String) -> String:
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
		"vente":
			return t + " — à vendre %s, ou %s par saison" % [Donnees.monnaie(int(p.prix)), Donnees.monnaie(Cadastre.loyer(p))]
		"autre":
			return t + " — à %s" % p.nom
	return t + " — à la ville" + ("" if p.get("note_pub", "") == "" else " (%s)" % p.note_pub)


func _process(delta: float) -> void:
	_t += delta
	if _t < 0.4:
		return
	_t = 0.0
	var ici := Vector2(etat.pos.x, etat.pos.z)
	if _sale or ici.distance_to(_centre) > 12.0:
		_centre = ici
		_sale = false
		_refaire()


func _refaire() -> void:
	for c in get_children():
		c.queue_free()
	var m := etat.monde
	var portee: float = float(Cadastre.reg("portee_affichage"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var traits := 0
	var poses := []
	for p in etat.cadastre.proches(_centre, portee):
		if p.zone != "ville" and limites:
			for q in Cadastre.coins(p):
				poses.append(Transform3D(Basis(), m.position_3d(q.x, q.y)))
		if p.statut == "a_vendre" and (p.zone == "ville" or limites):
			_panneau(p)
		if limites:
			var c: Color = COUL[genre(p, etat.cle)]
			for r in p.rects:
				var k := [Vector2(r[0], r[1]), Vector2(r[2], r[1]), Vector2(r[2], r[3]), Vector2(r[0], r[3])]
				for i in 4:
					_ruban(st, k[i], k[(i + 1) % 4], c, p, r)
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
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.vertex_color_use_as_albedo = true
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = mt
		add_child(mi)
	_enseignes(portee)


## Un ruban de 40 cm de haut qui suit le terrain, un peu en retrait pour que deux voisins se voient tous les deux.
func _ruban(st: SurfaceTool, a: Vector2, b: Vector2, c: Color, _p: Dictionary, r: Array) -> void:
	var milieu := Vector2(float(r[0]) + float(r[2]), float(r[1]) + float(r[3])) * 0.5
	var n := maxi(1, ceili(a.distance_to(b) / 1.5))
	var bas := Color(c, 0.75)
	var haut := Color(c, 0.12)
	for i in n:
		var pts := []
		for t in [float(i) / n, float(i + 1) / n]:
			var q := a.lerp(b, t)
			q += (milieu - q).normalized() * 0.12
			pts.append(etat.monde.position_3d(q.x, q.y) + Vector3(0, 0.03, 0))
		var h := Vector3(0, 0.4, 0)
		for v in [[pts[0], bas], [pts[1], bas], [pts[1] + h, haut], [pts[0], bas], [pts[1] + h, haut], [pts[0] + h, haut]]:
			st.set_color(v[1])
			st.add_vertex(v[0])


func _panneau(p: Dictionary) -> void:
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
