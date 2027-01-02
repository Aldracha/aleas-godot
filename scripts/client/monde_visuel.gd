class_name MondeVisuel
extends Node3D
## Tout ce qu'on voit du monde : relief (Terrain3D), eau, végétation, rochers, constructions,
## village-base, ciel et cycle jour/nuit. Ne contient aucune règle : il affiche l'EtatClient.

const TYPES := ["pin", "chene", "rocher", "buisson_baies"]
const TRONCON := 128.0          # la végétation est rangée par carrés : on ne dessine que les proches

var monde: Monde
var terrain: Node3D           # Terrain3D (extension)
var grottes: GrottesVisuel
var herbe: Herbe              # l'herbe autour de la caméra
var ambiance: Ambiance        # fumées, feuilles, poussières, lucioles, éclaboussures
var foret: Foret              # arbres, rochers et buissons de la carte
var creatif := false            # mode créatif : ni ville ni habitants, le projet les pose lui-même
var clair_dessous := false     # atelier des mines : on y voit clair
var sous_terre := false        # on est dans une grotte : le dehors ne s'affiche plus
var soleil: DirectionalLight3D
var lune: DirectionalLight3D
var environnement: Environment
var ciel: ShaderMaterial        # rendu/ciel.gdshader
var eau: MeshInstance3D
var reflet: Reflet
var carte_hauteurs: ImageTexture        # la hauteur du sol, un point par mètre, pour les dessins de l'eau et de la pluie
var _multimesh := {}          # type -> MultiMeshInstance3D
const DETAIL_BATIMENTS := 48.0       # au-delà, les murs et les toits se dessinent sans leurs reliefs
var demander_oeuvre: Callable      # EtatClient.demander_oeuvre
var _index := {}              # id de ressource -> [type, index d'instance, Transform3D]
var _structures := {}         # id -> Node3D
var _portes: Array = []             # battants : [{s, m, gond, p, y}]
var _flammes_ville: Array = []
var _nuit_ville := -1
var ombres := true
# palier 5 : saison et météo
var _assets: Resource
var _herbe: Resource            # texture d'herbe de Terrain3D (teintée selon la saison)
var _saison := ""
var _meteo := ""
var _lum_meteo := 1.0           # 1 = beau temps ; moins sous la pluie, la neige, le brouillard
var _brouillard_meteo := 0.0
static var _mat_braises := []          # [éteintes, vives]
var _couvert := 0.35            # les nuages, et ce vers quoi ils vont
var _couvert_voulu := 0.35
var _mouille := 0.0             # le sol se mouille vite et sèche lentement (rendu : « mouille »)
var _mouille_voulu := 0.0
var precipitations: Node3D      # suit la caméra (placé par le jeu)
var _pluie: CPUParticles3D
var _neige: CPUParticles3D
var _eclair_t := 0.0


func _init(p_monde: Monde) -> void:
	monde = p_monde


func _ready() -> void:
	_ciel_et_lumiere()
	_relief()
	_eau()
	grottes = GrottesVisuel.new(monde, Grottes.toutes() if monde.base != "" else [])
	add_child(grottes)
	_vegetation()
	herbe = Herbe.new(self)
	add_child(herbe)
	ambiance = Ambiance.new(self)
	add_child(ambiance)
	if creatif:
		if monde.base != "" and float(Donnees.depouilles.cimetiere.x) > 0.0:                  # une carte neuve n'a rien
			_cimetiere()
	else:
		_village()


# ================================================================ relief
func _relief() -> void:
	var t: Node3D = ClassDB.instantiate("Terrain3D")
	terrain = t
	t.name = "Relief"
	var assets: Resource = ClassDB.instantiate("Terrain3DAssets")
	var noms := ["herbe", "roche", "terre", "sable", "pave"]
	if creatif or Donnees.dessinee != null:
		noms = Routes.MATIERES                     # en plus : dalles, gravier, boue
	for i in noms.size():
		var ta: Resource = ClassDB.instantiate("Terrain3DTextureAsset")
		ta.set_name(noms[i])
		ta.set_albedo_texture(load("res://monde/textures/%s.png" % noms[i]))
		if ResourceLoader.exists("res://monde/textures/%s_relief.png" % noms[i]):          # absent de la version web, pour le poids
			ta.set_normal_texture(load("res://monde/textures/%s_relief.png" % noms[i]))
			ta.set_normal_depth({"herbe": 0.45, "roche": 0.6}.get(noms[i], 0.9))
			ta.set_ao_strength(0.6)
		ta.set_uv_scale(Routes.ECHELLES[i])
		ta.set_roughness(0.0)
		assets.set_texture_asset(i, ta)
		if i == 0:
			_herbe = ta
	t.set_assets(assets)
	_assets = assets
	var mat: Resource = ClassDB.instantiate("Terrain3DMaterial")
	mat.set_auto_shader_enabled(false)
	mat.set_shader_param("blend_sharpness", 0.85)
	if Rendu.avance() and mat.has_method("set_projection_enabled"):
		mat.set_projection_enabled(true)               # sur les pentes, les images se posent de côté au lieu de s'étirer
		mat.set_shader_param("projection_threshold", 0.75)
	t.set_material(mat)
	t.set_mesh_lods(5)
	t.set_mesh_size(48)
	add_child(t)
	var n := monde.taille
	var images := [
		Image.create_from_data(n, n, false, Image.FORMAT_RF, monde.octets("hauteurs")),
		Image.create_from_data(n, n, false, Image.FORMAT_RF, monde.octets("controle")),
		Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, monde.octets("couleur")),
	]
	t.get_data().import_images(images, Vector3.ZERO, 0.0, 1.0)
	var h: Image = images[0].duplicate()
	h.convert(Image.FORMAT_RH)
	carte_hauteurs = ImageTexture.create_from_image(h)
	SolRendu.poser(t)


## Hauteur vue par Terrain3D (sert au test de cohérence avec Monde.hauteur, utilisé par le serveur).
## Le sol est-il en herbe ici ?
func pre_en(x: float, z: float) -> bool:
	return int(terrain.get_data().get_control_base_id(Vector3(x, 0, z))) == 0


## Le relief vient de changer dans cette zone (mode créatif) : l'eau, l'herbe et les arbres suivent.
func relief_change(r: Rect2i) -> void:
	var h := Image.create_from_data(monde.taille, monde.taille, false, Image.FORMAT_RF, monde.hauteurs.to_byte_array())
	h.convert(Image.FORMAT_RH)
	carte_hauteurs.update(h)
	foret.recaler(Rect2(r))


func hauteur_affichee(x: float, z: float) -> float:
	return terrain.get_data().get_height(Vector3(x, 0, z))


# ================================================================ eau
func _eau() -> void:
	eau = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	var T := monde.taille
	var ile := [0, T - 1, T * (T - 1), T * T - 1].all(func(i): return monde.hauteurs[i] < monde.niveau_eau)
	pm.size = Vector2.ONE * (T + (7000 if ile else 200))      # une île : la mer continue jusqu'à l'horizon
	pm.subdivide_width = 1
	pm.subdivide_depth = 1
	eau.mesh = pm
	eau.position = Vector3(monde.taille / 2.0, monde.niveau_eau - 0.05, monde.taille / 2.0)
	var m := ShaderMaterial.new()
	m.shader = load("res://rendu/eau.gdshader")
	m.set_shader_parameter("hauteurs", carte_hauteurs)
	m.set_shader_parameter("taille", float(monde.taille))
	eau.material_override = m
	eau.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	eau.layers = Reflet.COUCHE_CACHEE
	add_child(eau)
	reflet = Reflet.new(self)
	add_child(reflet)


# ================================================================ végétation et rochers
func _vegetation() -> void:
	# {Vector2i carré: {type: [ressources]}} ; les filons sous terre sont rangés avec les grottes
	var carres := {}
	foret = Foret.new(monde)
	add_child(foret)
	for r in monde.ressources + monde.menues:
		if Foret.connait(str(r[1])):
			foret.ajouter(r)
			continue
		var sous: bool = r.size() > 6 and int(r[6]) < 0
		var c := Vector3i(int(float(r[2]) / TRONCON), int(float(r[3]) / TRONCON), -1 if sous else 0)
		if not carres.has(c):
			carres[c] = {}
		if not carres[c].has(r[1]):
			carres[c][r[1]] = []
		carres[c][r[1]].append(r)
	for c in carres:
		var parent: Node3D = grottes.dedans if c.z < 0 else self
		for t in carres[c]:
			var l: Array = carres[c][t]
			var filon: bool = str(t).begins_with("filon_")
			var loin := 210.0
			var trs := []
			for r in l:
				var x: float = r[2]
				var z: float = r[3]
				var y := monde.hauteur(x, z) - 0.15
				if c.z < 0:
					y = float(Grottes.ici(Vector2(x, z)).get("y0", y))
				if r.size() > 8:
					y = float(r[8])
				trs.append(Transform3D(Basis(Vector3.UP, r[4]).scaled(Vector3.ONE * float(r[5])), Vector3(x, y, z)))
			var plein := _troncon(parent, Formes.mesh(t), trs, loin)
			if not _multimesh.has(t):
				_multimesh[t] = []
			_multimesh[t].append(plein)
			# ce qui change quand c'est épuisé : souche, baies cueillies, roche sans minerai
			var second: MultiMeshInstance3D = null
			if filon:
				second = _troncon(parent, Formes.mesh("filon_vide"), trs, loin)
			for i in l.size():
				_index[int(l[i][0])] = [t, i, trs[i], plein, second]


func _troncon(parent: Node3D, mesh: Mesh, trs: Array, loin: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = trs.size()
	var boite := AABB(trs[0].origin, Vector3.ZERO)
	for i in trs.size():
		mm.set_instance_transform(i, trs[i])
		boite = boite.expand(trs[i].origin)
	mm.custom_aabb = boite.grow(9.0)            # sinon, cachés par une taille nulle quand tout est coupé
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.visibility_range_end = loin
	parent.add_child(mi)
	return mi


func ressource_epuisee(id: int, epuisee: bool) -> void:
	if foret.a(id):
		foret.epuiser(id, epuisee)
		return
	var e: Array = _index.get(id, [])
	if e.is_empty():
		return
	var tr: Transform3D = e[2]
	e[3].multimesh.set_instance_transform(e[1], Transform3D(Basis().scaled(Vector3.ZERO), tr.origin) if epuisee else tr)


## Un arbre vient d'être abattu : on le voit tomber, puis rester couché un moment (ArbreTombe). La souche est déjà là.
func abattre(id: int, vers: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if not foret.a(id) or cam == null:
		return
	var tr := foret.place(id)
	var d := cam.global_position.distance_to(tr.origin)
	if d < 220.0:
		add_child(ArbreTombe.new(self, tr, foret.modele_de(id), vers, d > 45.0))


func position_ressource(id: int) -> Vector3:
	if foret.a(id):
		return foret.place(id).origin
	var e: Array = _index.get(id, [])
	return e[2].origin if not e.is_empty() else Vector3.INF


func eclats(pos: Vector3, couleur: Color) -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.emitting = true
	p.amount = 14
	p.lifetime = 0.7
	p.explosiveness = 0.95
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.6
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE * 0.08
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	bm.material = m
	p.mesh = bm
	p.position = pos + Vector3(0, 1.0, 0)
	add_child(p)
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)


# ================================================================ constructions
## Modèle d'une construction : le champ change selon sa culture et son stade de pousse.
static func type_visuel(s: Dictionary) -> String:
	if s.type == "champ" and str(s.get("culture", "")) != "":
		return "champ_%d_%s" % [Agriculture.stade(s), s.culture]
	if Chasse.est_piege(s) and str(s.get("prise", "")) != "":
		return str(s.type) + "_pris"
	if s.type == "boite_aux_lettres" and s.get("fixe", false):
		return "boite_murale"
	return s.type


func ajouter_structure(s: Dictionary) -> void:
	var id := int(s.id)
	if Batiments.est_batiment(s):
		_ajouter_batiment(s)
		return
	if _structures.has(id) and s.type == "corps" and bool(s.get("os", false)) != bool(_structures[id].get_meta("os", false)):
		retirer_structure(id)               # dépecé : le modèle change
	if _structures.has(id):
		if s.has("tireur") or Donnees.charges.vehicules.has(s.type):
			_structures[id].set_meta("tireur", int(s.get("tireur", 0)))
			if not s.has("tireur"):
				_structures[id].position = Vector3(float(s.x), _y_vehicule(s), float(s.z))
				_structures[id].rotation = Vector3(0, float(s.angle), 0)
			return
		if s.type == "chevalet" and str(_structures[id].get_meta("oeuvre", "")) != str(s.get("oeuvre", "")):
			_structures[id].set_meta("oeuvre", str(s.get("oeuvre", "")))
			_habiller_oeuvre(_structures[id], s)
		var existant: MeshInstance3D = _structures[id].get_child(0)
		if existant.material_override != null and Kits.disponible() and existant.material_override == Kits.materiau():
			_poser_forme(existant, type_visuel(s))
		else:
			existant.mesh = Formes.mesh(type_visuel(s))
		if s.type == "feu_de_camp":
			attiser(_structures[id], not s.get("eteint", false))
		_allumer(s, _structures[id])
		return
	if s.type == "corps":
		_ajouter_corps(s)
		return
	var n := Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = Formes.mesh(type_visuel(s))
	if s.type == "cheminee" or s.get("fixe", false) and Kits.disponible() and Capitale.dedans(Vector2(float(s.x), float(s.z))):
		_poser_forme(mi, type_visuel(s))            # boîtes aux lettres, postes de la ville
	n.add_child(mi)
	if s.has("oeuvre"):
		n.set_meta("oeuvre", str(s.oeuvre))
		_habiller_oeuvre(n, s)
	n.position = Vector3(float(s.x), _y_vehicule(s) if Donnees.charges.vehicules.has(s.type) else float(s.get("y", monde.hauteur(float(s.x), float(s.z)))), float(s.z))
	n.rotation.y = float(s.angle)
	n.set_meta("bat", int(s.get("bat", -1)))
	n.set_meta("etage", int(s.get("etage", 0)))
	if s.has("tireur"):
		n.set_meta("tireur", int(s.tireur))
	if s.type == "feu_de_camp":
		_ajouter_feu(n)
		attiser(n, not s.get("eteint", false))
	add_child(n)
	_structures[id] = n
	if int(s.get("etage", 0)) >= 0 and int(s.get("bat", -1)) < 0:
		var b := mi.mesh.get_aabb() if mi.mesh else AABB()
		herbe.occuper(id, float(s.x), float(s.z), clampf(maxf(b.size.x, b.size.z) * 0.45, 0.3, 4.0))
	_allumer(s, n)
	if sous_terre or int(s.get("etage", 0)) < 0:
		_montrer(n)


## Le dessin sur un tableau accroché, un tapis, un bas-relief ou un chevalet. Il arrive parfois un peu après la structure.
func _habiller_oeuvre(n: Node3D, s: Dictionary) -> void:
	var avant := n.get_node_or_null("dessin")
	if avant:
		n.remove_child(avant)
		avant.queue_free()
	if str(s.get("oeuvre", "")) == "" or demander_oeuvre.is_null():
		return
	var o: Dictionary = demander_oeuvre.call(str(s.oeuvre))
	if o.is_empty():
		return
	var d: Node3D = OeuvresVisuel.sur_chevalet(str(s.oeuvre), o) if s.type == "chevalet" else (OeuvresVisuel.au_mur(str(s.oeuvre), o) if s.get("mur", false) else OeuvresVisuel.au_sol(str(s.oeuvre), o))
	d.name = "dessin"
	n.add_child(d)


func oeuvre_recue(oid: String, structures: Dictionary) -> void:
	for id in _structures:
		if str(_structures[id].get_meta("oeuvre", "")) == oid and structures.has(id):
			_habiller_oeuvre(_structures[id], structures[id])


## La flamme d'une lanterne, d'une torche sur pied, d'un brasero, d'un four, d'une cheminée, d'un feu de camp.
static func flamme_posee(type: String, L: Dictionary) -> Flamme:
	var fl := Flamme.creer(float(L.get("portee", 6.0)), float({"lanterne": 0.75, "lanterne_murale": 0.65, "chandelier": 0.5, "bougeoir": 0.42}.get(type, 1.3)))
	fl.position = Vector3(float(L.flamme[0]), float(L.flamme[1]), float(L.flamme[2]))
	fl.pied = maxf(0.2, fl.position.y)
	match type:
		"brasero": fl.foyer(0.24, 0.72)
		"feu_de_camp":
			fl.foyer(0.26, 0.95)
			fl.lumiere.position.y = 0.6
		"cheminee":
			fl.foyer(0.20, 0.62)
			fl.lumiere.position = Vector3(0, 0.35, 0.75)          # devant l'âtre : au fond, la hotte la cacherait
			fl.pied = 0.3
		"four_pain", "fourneau":
			fl.foyer(0.13, 0.30)
			fl.lumiere.position = Vector3(0, 0.15, 0.4)          # devant la bouche : collée à la pierre, elle la brûlait
	return fl


## Lumières posées et foyers : une flamme, visible quand ça brûle.
func _allumer(s: Dictionary, n: Node3D) -> void:
	var foyer := Lumieres.est_foyer(s)
	if not foyer and not Lumieres.est_lumiere(s):
		return
	var L: Dictionary = Donnees.lumieres.foyers[s.type] if foyer else Donnees.lumieres.lumieres[s.type]
	var fl := n.get_node_or_null("flamme") as Flamme
	if fl == null:
		fl = flamme_posee(str(s.type), L)
		fl.name = "flamme"
		fl.s_entend = foyer or s.type == "brasero"
		Flamme.sur(n)
		n.add_child(fl)
		if s.type == "cheminee":
			n.add_child(_braises_atre())
	fl.visible = not s.get("eteint", false) if foyer else bool(s.get("allume", false))
	if s.type == "cheminee":
		attiser(n, fl.visible)
		var bat := int(s.get("bat", -1))
		if bat >= 0:
			_atres[bat] = int(s.id)
			_feux[bat] = fl.visible
			_fumer(bat)
			_eclairer_piece(fl, bat == _maison)


## Un mort : le même modèle que de son vivant, couché, immobile. Dépecé, il ne reste que des os.
func _ajouter_corps(s: Dictionary) -> void:
	var n := Node3D.new()
	if s.get("os", false):
		var mi := MeshInstance3D.new()
		mi.mesh = Formes.mesh("os_au_sol")
		mi.material_override = Formes.materiau()
		n.add_child(mi)
	else:
		var p := Personnage.creer(str(s.skin), "")
		n.add_child(p)
		p.coucher_mort()
	n.position = Vector3(float(s.x), float(s.y), float(s.z))
	n.rotation.y = float(s.angle)
	n.set_meta("bat", -1)
	n.set_meta("etage", int(s.get("etage", 0)))
	n.set_meta("os", s.get("os", false))
	add_child(n)
	_structures[int(s.id)] = n


func _y_vehicule(s: Dictionary) -> float:
	var h := monde.hauteur(float(s.x), float(s.z))
	return maxf(h + 0.2, monde.niveau(float(s.x), float(s.z))) if Donnees.charges.vehicules.get(s.type, {}).get("eau", false) else h


## Flèches en vol : [nœud, départ, vitesse, temps écoulé, durée].
var _fleches: Array = []


func tirer_fleche(o: Vector3, v: Vector3, duree: float) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = Formes.mesh("fleche_vol")
	mi.material_override = Formes.materiau()
	add_child(mi)
	mi.position = o
	_fleches.append([mi, o, v, 0.0, duree])


func avancer_fleches(delta: float) -> void:
	for k in range(_fleches.size() - 1, -1, -1):
		var f: Array = _fleches[k]
		f[3] += delta
		var t: float = f[3]
		var v: Vector3 = f[2]
		if t > float(f[4]) + 0.05:
			f[0].queue_free()
			_fleches.remove_at(k)
			continue
		var g := float(Donnees.chasse.arc.gravite)
		f[0].position = f[1] + v * t + Vector3(0, -0.5 * g * t * t, 0)
		var dir := v + Vector3(0, -g * t, 0)
		if dir.length() > 0.1 and absf(dir.normalized().y) < 0.99:
			f[0].look_at(f[0].position - dir, Vector3.UP)


## Bouchon de la ligne de pêche ; il plonge quand ça mord.
var _bouchon: MeshInstance3D
var _bouchon_mord := false


func bouchon(x: float, z: float, etat_b: String) -> void:
	if etat_b == "fin":
		if _bouchon:
			_bouchon.visible = false
		return
	if _bouchon == null:
		_bouchon = MeshInstance3D.new()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		Formes._prim(st, Formes._boule(0.05, 7, 4), Transform3D(), Color("c03828"))
		Formes._prim(st, Formes._cyl(0.012, 0.012, 0.16, 5), Transform3D(Basis(), Vector3(0, 0.08, 0)), Color("f0ece2"))
		st.generate_normals()
		_bouchon.mesh = st.commit()
		_bouchon.material_override = Formes.materiau()
		add_child(_bouchon)
	_bouchon.visible = true
	_bouchon_mord = etat_b == "touche"
	if etat_b == "lance":
		_bouchon.position = Vector3(x, monde.niveau(x, z), z)


func animer_bouchon() -> void:
	if _bouchon and _bouchon.visible:
		var t := Time.get_ticks_msec() / 1000.0
		_bouchon.position.y = monde.niveau(_bouchon.position.x, _bouchon.position.z) + (sin(t * 22.0) * 0.05 - 0.05 if _bouchon_mord else sin(t * 2.0) * 0.012)


## Brouettes et charrettes tenues par quelqu'un : elles suivent son corps, avec un peu de retard dans les virages.
func suivre_vehicules(qui: Callable, structures: Dictionary, delta: float) -> void:
	for id in structures:
		var s: Dictionary = structures[id]
		if not s.has("tireur") or not _structures.has(int(id)):
			continue
		var p: Node3D = qui.call(int(s.tireur))
		if p == null:
			continue
		var V: Dictionary = Donnees.charges.vehicules[s.type]
		var n: Node3D = _structures[int(id)]
		n.rotation.y = lerp_angle(n.rotation.y, p.rotation.y, 1.0 - exp(-delta * 7.0))
		var sens := 1.0 if V.ou == "devant" else -1.0
		var q := p.position + Vector3(sin(n.rotation.y), 0, cos(n.rotation.y)) * float(V.distance) * sens
		if V.get("eau", false):
			n.rotation.y = p.rotation.y
			n.position = Vector3(p.position.x, monde.niveau(p.position.x, p.position.z) + sin(Time.get_ticks_msec() / 700.0) * 0.02, p.position.z)
			continue
		var h := monde.hauteur(q.x, q.z)
		q.y = h if absf(h - p.position.y) < 1.5 else p.position.y
		n.position = q


# ================================================================ construction : chantiers et bâtiments
var _mat_prevu: StandardMaterial3D
var _mat_en_cours: StandardMaterial3D
var vue_fp := false
var _maison := -1            # celle où l'on est
var _souches := {}           # bâtiment -> [sortie de la fumée (monde), maison de la ville ?]
var _atres := {}             # bâtiment -> structure « cheminee » d'un joueur
var _feux := {}              # bâtiment -> son feu brûle-t-il ?
var _masque := -1            # bâtiment dont on cache les étages du dessus et le toit (on est dedans)


## Un bâtiment : un nœud au centre du plan (tourné), au niveau du sol fini. Groupes : fondation, « e0 », « e1 »…
## (sols, murs, accès de chaque étage), « toit » (pignons et pans) ; pour ce qui n'est pas bâti, les mêmes groupes
## préfixés « g_ » en transparence (pâle : prévu ; plus marqué : commencé, ses matériaux sont pris).
func _ajouter_batiment(s: Dictionary) -> void:
	var id := int(s.id)
	if _structures.has(id):
		_structures[id].queue_free()
	if _mat_prevu == null:
		_mat_prevu = _mat_transparent(Color(0.85, 0.92, 1.0, 0.22))
		_mat_en_cours = _mat_transparent(Color(1.0, 0.95, 0.75, 0.55))
	var n := Node3D.new()
	n.name = "batiment_%d" % id
	n.position = Vector3(float(s.x), float(s.base_y), float(s.z))
	n.rotation.y = Batiments.theta(s)
	var groupes := {}
	for m in s.modules:
		var dm := Batiments.def(m.t)
		var cle: String = "toit" if dm.get("famille", "") in ["toit", "pignon"] else "e%d" % int(m.n)
		if not Batiments.bati(m):
			cle = ("g_" if not m.get("m", false) else "c_") + cle
		if not groupes.has(cle):
			groupes[cle] = []
		groupes[cle].append(m)
	var t := Batiments.releve_terrain(monde, s)
	var fond := MeshInstance3D.new()
	fond.name = "fondation"
	var ville := HabitVille.pour(s)                # les maisons de la ville portent l'habit du MegaKit
	if ville:
		fond.mesh = HabitVille.fondation(s, float(s.base_y) - float(t[0]) + 0.35)
	else:
		fond.mesh = FormesBatiments.fondation(s, float(s.base_y) - float(t[0]) + 0.35)
	fond.material_override = Kits.materiau() if ville else Formes.materiau()
	n.add_child(fond)
	for cle in groupes:
		var mi := MeshInstance3D.new()
		mi.name = cle
		var bati: bool = not (cle.begins_with("g_") or cle.begins_with("c_"))
		mi.mesh = HabitVille.assembler(s, groupes[cle]) if ville and bati else FormesBatiments.assembler(s, groupes[cle], not bati)
		if cle.begins_with("g_"):
			mi.material_override = _mat_prevu
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif cle.begins_with("c_"):
			mi.material_override = _mat_en_cours
		else:
			mi.material_override = Kits.materiau() if ville else Formes.materiau()
			_alleger(mi, s, groupes[cle], ville)
		n.add_child(mi)
	for m in s.modules:
		if Portes.est_porte(m):
			_battant(s, m, n)
	if s.type == "chantier":
		var l := Label3D.new()
		l.name = "etiquette"
		l.text = "%s — %d %%" % [s.nom, roundi(Chantiers.avancement(s) * 100.0)]
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.pixel_size = 0.012
		l.outline_size = 8
		l.position = Vector3(0, 3.0 * float(s.get("etages", Donnees.construction.plans.get(s.plan, {}).get("etages", 1))) + 2.4, 0)
		n.add_child(l)
	add_child(n)
	_structures[id] = n
	herbe.occuper(id, float(s.x), float(s.z), Batiments.rayon(s) + 0.5, s)
	if ville:
		_feu_de_cheminee(s, n)
	var conduit := HabitVille.sortie_cheminee(s) if ville else Vector3.INF
	if not ville and s.get("atre") is Array:
		conduit = _conduit(s, n)
	_souches.erase(id)
	if conduit.is_finite():
		_souches[id] = [n.transform * conduit, ville]
	_fumer(id)
	if _masque == id:
		_masque = -1
	if _maison == id:
		_maison = -1


## La cheminée d'une maison de joueur : son conduit dans les étages, et sa souche sur le toit. Rend la sortie de la fumée.
func _conduit(s: Dictionary, n: Node3D) -> Vector3:
	var a := Atres.de(s)
	if a.is_empty():
		return Vector3.INF
	var P := FormesAtre.pose(a, 0.0)
	var poser := func(groupe: String, formes: Array) -> void:
		var g := n.get_node_or_null(groupe)
		if g == null:
			return                                     # cet étage n'est pas encore bâti
		for f in formes:
			var mi := MeshInstance3D.new()
			if Kits.disponible():                          # de vraies pierres, comme en ville
				var k := Kits.Assemblage.new()
				k.forme(Kits.habiller(f))
				mi.mesh = k.maillage()
				mi.material_override = Kits.materiau()
			else:
				mi.mesh = ArrayMesh.new()
				(mi.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, f)
				mi.material_override = Formes.materiau()
			mi.transform = P
			g.add_child(mi)
	for k in range(1, int(a.niveaux)):
		poser.call("e%d" % k, [FormesAtre.etage(a, k)])
	poser.call("toit", [FormesAtre.combles(a), FormesAtre.souche(a)])
	return P * FormesAtre.sortie(a)


## Fume-t-elle ? En ville, selon l'heure et le froid (Ambiance) ; chez un joueur, quand son feu brûle.
func _fumer(id: int) -> void:
	ambiance.brulent.erase(id)
	if not _souches.has(id) or not (_souches[id][1] or _feux.get(id, false)):
		ambiance.cheminees.erase(id)
		return
	ambiance.cheminees[id] = _souches[id][0]
	if not _souches[id][1]:
		ambiance.brulent[id] = true


## Le feu dans la cheminée d'une maison de la ville. On le voit par les fenêtres ; il n'éclaire et ne crépite que pour qui est entré
## (sa lumière passerait à travers les murs, et la rue a ses lanternes).
func _feu_de_cheminee(s: Dictionary, n: Node3D) -> void:
	var a := Atres.de(s)
	var mur := n.get_node_or_null("e0") as Node3D
	if a.is_empty() or mur == null:
		return
	var f := Node3D.new()
	f.name = "feu"
	f.transform = FormesAtre.pose(a, 0.0)
	var l := flamme_posee("cheminee", Donnees.lumieres.foyers.cheminee)
	l.name = "flamme"
	f.add_child(l)
	var b := _braises_atre()
	f.add_child(b)
	for x in l._langues.get_children() + [b]:
		(x as MeshInstance3D).visibility_range_end = 45.0
	mur.add_child(f)
	_animer_cheminee(n, false)


static func _animer_cheminee(n: Node3D, dedans: bool) -> void:
	_eclairer_piece(n.get_node_or_null("e0/feu/flamme") as Flamme, dedans)


static func _eclairer_piece(l: Flamme, dedans: bool) -> void:
	if l == null:
		return
	l.eclaire = dedans
	l.s_entend = dedans
	for c in l.get_children():
		if c is CPUParticles3D:
			c.visible = dedans


## De près, le bâtiment détaillé (pierres, tuiles) ; de loin et pour les ombres, une version légère, posée dessous.
func _alleger(mi: MeshInstance3D, s: Dictionary, modules: Array, ville := false) -> void:
	var leger: Mesh = HabitVille.assembler(s, modules, true) if ville else FormesBatiments.assembler(s, modules, false, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = DETAIL_BATIMENTS
	for ombre in [false, true]:
		var l := MeshInstance3D.new()
		l.mesh = leger
		l.material_override = Formes.materiau() if not ville else (Kits.materiau_ombre() if ombre else Kits.materiau())
		if ombre:
			l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		else:
			l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			l.visibility_range_begin = DETAIL_BATIMENTS
		mi.add_child(l)


## Un battant : un gond qui tourne. Rangé dans le groupe de son étage, pour être masqué avec lui.
func _battant(s: Dictionary, m: Dictionary, n: Node3D) -> void:
	var gond := Node3D.new()
	gond.name = "porte_" + Portes.nom_porte(m)
	gond.transform = FormesBatiments.transformation(s, m) * Transform3D(Basis(), Vector3(-0.51 if HabitVille.pour(s) else -0.48, 0, 0))
	gond.set_meta("repos", gond.transform.basis)
	var mi := MeshInstance3D.new()
	mi.mesh = HabitVille.battant(s, m) if HabitVille.pour(s) else FormesBatiments.battant()
	mi.material_override = Kits.materiau() if HabitVille.pour(s) else Formes.materiau()
	gond.add_child(mi)
	var groupe := n.get_node_or_null("e%d" % int(m.n))
	(groupe if groupe else n).add_child(gond)
	var ouverte: bool = Portes.etat(s, m).get("o", false)
	gond.set_meta("angle", 1.0 if ouverte else 0.0)
	_poser_battant(gond, 1.0 if ouverte else 0.0)
	_portes.append({"s": s, "m": m, "gond": gond, "p": Batiments.position_module(s, m), "y": float(s.base_y) + 3.0 * int(m.n)})


static func _poser_battant(gond: Node3D, a: float) -> void:
	gond.basis = (gond.get_meta("repos") as Basis) * Basis(Vector3.UP, -a * 1.75)


## Les battants bougent : ouverts ou fermés par quelqu'un (événement « porte »), ou poussés par un habitant qui passe.
func animer_portes(delta: float, passants: Array) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var o := Vector2(cam.global_position.x, cam.global_position.z)
	_portes = _portes.filter(func(d): return is_instance_valid(d.gond))
	for d in _portes:
		if o.distance_squared_to(d.p) > 1600.0:
			continue
		var e := Portes.etat(d.s, d.m)
		var gond: Node3D = d.gond
		var voulu := 1.0 if e.get("o", false) else 0.0
		if voulu == 0.0:
			for q: Vector3 in passants:
				if absf(q.y - d.y) < 1.5 and Vector2(q.x, q.z).distance_squared_to(d.p) < 1.3:
					voulu = 1.0
		var a: float = gond.get_meta("angle")
		if gond.get_meta("voulu", voulu) != voulu:
			Sons.jouer("porte_ouvre" if voulu > 0.5 else "porte_ferme", Vector3(d.p.x, d.y + 1.0, d.p.y), -6.0)
		gond.set_meta("voulu", voulu)
		if absf(a - voulu) > 0.002:
			a = move_toward(a, voulu, delta * 2.6)
			gond.set_meta("angle", a)
			_poser_battant(gond, smoothstep(0.0, 1.0, a))
		var plaque := gond.get_node_or_null("serrure")
		if (int(e.get("s", 0)) > 0) != (plaque != null):
			if plaque:
				plaque.queue_free()
			else:
				var pl := MeshInstance3D.new()
				pl.name = "serrure"
				pl.mesh = FormesBatiments.serrure()
				if HabitVille.pour(d.s):                 # les portes du kit sont plus épaisses
					pl.transform = Transform3D(Basis().scaled(Vector3(1, 1, 2.1)), Vector3(0.05, 0, 0))
				pl.material_override = Formes.materiau()
				gond.add_child(pl)


static func _mat_transparent(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	return m


## On est dans ce bâtiment, à cet étage : on cache ce qui est au-dessus (et le toit) pour voir l'intérieur d'en haut.
## id = -1 : on est dehors, tout se réaffiche.
func masquer_dessus(id: int, etage: int) -> void:
	for autre in [_masque, id]:
		if autre < 0 or not _structures.has(autre):
			continue
		for c in _structures[autre].get_children():
			if c is MeshInstance3D and c.name != "fondation":
				var nom: String = String(c.name).trim_prefix("g_").trim_prefix("c_")
				var haut := nom == "toit" or (nom.begins_with("e") and int(nom.substr(1)) > etage)
				c.visible = not (autre == id and haut)
	# les meubles des étages cachés aussi
	for sid in _structures:
		var nm: Node3D = _structures[sid]
		if nm.has_meta("bat") and int(nm.get_meta("bat")) >= 0:
			nm.visible = not (int(nm.get_meta("bat")) == id and int(nm.get_meta("etage")) > etage)
	_masque = id


## On est entré dans cette maison (-1 : on en est sorti), par les yeux du personnage ou non : sa cheminée éclaire la pièce.
func entrer_maison(id: int) -> void:
	if id == _maison:
		return
	for autre in [_maison, id]:
		if _structures.has(autre):
			_animer_cheminee(_structures[autre], autre == id)
		if _atres.has(autre) and _structures.has(_atres[autre]):
			_eclairer_piece(_structures[_atres[autre]].get_node_or_null("flamme") as Flamme, autre == id)
	_maison = id


## Le fantôme d'un cadre à accrocher au mur.
func fantome_mur(t: Vector2) -> MeshInstance3D:
	var f := fantome("tableau")
	var cle := "mur_%.2f_%.2f" % [t.x, t.y]
	if not Formes._cache.has(cle):
		var b := BoxMesh.new()
		b.size = Vector3(t.x, t.y, 0.05)
		Formes._cache[cle] = b
	f.mesh = Formes._cache[cle]
	return f


## Le fantôme d'un plan entier, pour le poser.
func fantome_plan(plan: String, P: Dictionary) -> MeshInstance3D:
	var f := fantome("feu_de_camp")
	var cle := "plan_" + plan
	if not Formes._cache.has(cle):
		Formes._cache[cle] = FormesBatiments.assembler({"w": P.w, "d": P.d}, P.modules)
	f.mesh = Formes._cache[cle]
	return f


func retirer_structure(id: int) -> void:
	if _structures.has(id):
		_structures[id].queue_free()
		_structures.erase(id)
		herbe.liberer(id)
		_souches.erase(id)
		_fumer(id)
		for b in _atres.keys():
			if _atres[b] == id:
				_atres.erase(b)
				_feux.erase(b)
				_fumer(b)


## Où brûlent les feux (pour les entendre).
func lieux_feux() -> Array:
	return Flamme.toutes.filter(func(f): return f.s_entend and f.is_visible_in_tree()).map(func(f): return f.global_position)


static func _ajouter_feu(n: Node3D) -> void:
	var l := flamme_posee("feu_de_camp", {"portee": 9.0, "flamme": [0, 0.14, 0]})
	l.s_entend = true
	Flamme.sur(n)
	n.add_child(l)
	n.add_child(braises(0.44))
	Ambiance.feu(n)


## Le lit de braises d'un foyer ; éteint, il n'en reste que de la cendre.
static func braises(rayon: float) -> MeshInstance3D:
	if _mat_braises.is_empty():
		for vif in [0.0, 1.0]:
			var m := ShaderMaterial.new()
			m.shader = load("res://rendu/braises.gdshader")
			m.set_shader_parameter("vif", vif)
			_mat_braises.append(m)
	var d := SphereMesh.new()
	d.radius = rayon
	d.height = rayon * 0.42
	d.is_hemisphere = true
	d.radial_segments = 16
	d.rings = 4
	var mi := MeshInstance3D.new()
	mi.name = "braises"
	mi.mesh = d
	mi.material_override = _mat_braises[1]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = Flamme.COUCHE
	return mi


static func _braises_atre() -> MeshInstance3D:
	var b := braises(0.3)
	b.position = Vector3(0, 0.08, 0.3)
	b.scale.z = 0.72
	return b


## Un foyer brûle, ou non : flammes, fumée, braises.
static func attiser(n: Node3D, brule: bool) -> void:
	for c in n.get_children():
		if c is Flamme or c is CPUParticles3D:
			c.visible = brule
		elif c.name == "braises":
			(c as MeshInstance3D).material_override = _mat_braises[1 if brule else 0]


## Le cimetière, hors des murs : muret bas, entrée tournée vers la ville, une grande stèle au fond.
func _cimetiere() -> void:
	if Donnees.depouilles.is_empty():
		return
	var C: Dictionary = Donnees.depouilles.cimetiere
	var c := Vector2(float(C.x), float(C.z))
	var r := float(C.r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vers := (Capitale.centre() - c).angle()
	var n := 26
	for k in n:
		var a := vers + TAU * (k + 0.5) / n
		if absf(angle_difference(a, vers)) < 0.17:
			continue
		var p := c + Vector2.from_angle(a) * r
		var h := monde.hauteur(p.x, p.y)
		var pan := r * TAU / n * 1.04
		Formes._prim(st, Formes._boite(Vector3(pan, 0.75, 0.34)), Transform3D(Basis(Vector3.UP, -a + PI / 2), Vector3(p.x, h + 0.28, p.y)), Color("857f74").lerp(Color("9a9488"), float(k % 3) / 2.0), 0.05)
		Formes._prim(st, Formes._boite(Vector3(pan, 0.1, 0.44)), Transform3D(Basis(Vector3.UP, -a + PI / 2), Vector3(p.x, h + 0.7, p.y)), Color("a8a294"), 0.02)
	for sg in [-1.0, 1.0]:
		var q := c + Vector2.from_angle(vers + 0.21 * sg) * r
		Formes._prim(st, Formes._boite(Vector3(0.45, 1.7, 0.45)), Transform3D(Basis(Vector3.UP, -vers), Vector3(q.x, monde.hauteur(q.x, q.y) + 0.8, q.y)), Color("8f897d"), 0.03)
		Formes._prim(st, Formes._cyl(0.0, 0.36, 0.35, 4), Transform3D(Basis(Vector3.UP, -vers + PI / 4), Vector3(q.x, monde.hauteur(q.x, q.y) + 1.82, q.y)), Color("6f6a60"))
	var fond := c + Vector2.from_angle(vers + PI) * (r - 1.2)
	var hf := monde.hauteur(fond.x, fond.y)
	Formes._prim(st, Formes._boite(Vector3(1.5, 0.35, 0.9)), Transform3D(Basis(Vector3.UP, -vers + PI / 2), Vector3(fond.x, hf + 0.15, fond.y)), Color("7d776c"), 0.03)
	Formes._prim(st, Formes._boite(Vector3(0.95, 2.1, 0.3)), Transform3D(Basis(Vector3.UP, -vers + PI / 2), Vector3(fond.x, hf + 1.3, fond.y)), Color("9a9488"), 0.03)
	Formes._prim(st, Formes._cyl(0.47, 0.47, 0.3, 12), Transform3D(Basis(Vector3.UP, -vers + PI / 2) * Basis(Vector3.RIGHT, PI / 2), Vector3(fond.x, hf + 2.35, fond.y)), Color("9a9488"))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Cimetiere"
	mi.mesh = st.commit()
	mi.material_override = Formes.materiau()
	add_child(mi)


# ================================================================ village-base (décor)
## Un modèle simple du jeu, avec les matières des kits s'ils sont là.
func _poser_forme(mi: MeshInstance3D, type: String) -> void:
	mi.mesh = Kits.habille(Formes.mesh(type), type) if Kits.disponible() else Formes.mesh(type)
	mi.material_override = Kits.materiau() if Kits.disponible() else Formes.materiau()


## Un groupe d'objets de la rue (DecorVille) : un seul modèle, qu'on ne dessine que de près.
func _decor_ville(r: Dictionary) -> void:
	var a := Kits.Assemblage.new()
	var o := Vector2(r.x, r.z)
	var base: float = monde.hauteur(r.x, r.z) if is_nan(r.sol) else r.sol
	for e in r.l:
		var q := o + Vector2(e[1], e[3]).rotated(-float(r.a))
		var dy := monde.hauteur(q.x, q.y) - base if is_nan(r.sol) else 0.0
		a.piece(e[0], Transform3D(Basis(Vector3.UP, e[4]).scaled(Vector3.ONE * float(e[5])), Vector3(e[1], float(e[2]) + dy, e[3])))
	var mi := MeshInstance3D.new()
	mi.mesh = a.maillage()
	mi.material_override = Kits.materiau()
	mi.position = Vector3(r.x, base, r.z)
	mi.rotation.y = r.a
	mi.visibility_range_end = 75.0 if r.has("b") else 40.0
	add_child(mi)


func _village() -> void:
	var v := monde.point("village")
	var feu := {"id": -1, "type": "feu_de_camp", "x": v.x - 1.0, "z": v.y + 1.0, "angle": 0.0}
	ajouter_structure(feu)
	# la capitale fortifiée (remparts, tours, porte, escaliers, place pavée) ; ses maisons arrivent du serveur
	if not Donnees.capitale.is_empty():
		var cap := MeshInstance3D.new()
		cap.name = "Capitale"
		cap.mesh = FormesCapitale.mesh(monde)
		if Kits.disponible():
			cap.material_override = Kits.materiau()
		else:
			var mc := Formes.materiau().duplicate() as StandardMaterial3D
			mc.cull_mode = BaseMaterial3D.CULL_DISABLED
			cap.material_override = mc
		add_child(cap)
		for q in Flamme.lanternes_ville(monde):
			var lan := MeshInstance3D.new()
			_poser_forme(lan, "lanterne")
			lan.position = _sol_ville(q.x, q.y)
			lan.rotation.y = atan2(-(Capitale.centre().y - q.y), Capitale.centre().x - q.x)      # le bras vers la rue
			add_child(lan)
			var fv := Flamme.creer(8.5, 0.75)
			var pos_f: Array = Donnees.lumieres.lumieres.lanterne.flamme
			fv.position = Vector3(float(pos_f[0]), float(pos_f[1]), float(pos_f[2]))
			fv.pied = fv.position.y
			fv.visible = false
			lan.add_child(fv)
			lan.layers = Flamme.COUCHE
			_flammes_ville.append(fv)
		if Kits.disponible():
			for r in DecorVille.liste(monde):
				_decor_ville(r)
	_cimetiere()
	var pnj: Dictionary = Donnees.village.pnj
	for qui in ["marchande", "intendant"]:
		var pq := monde.point(qui)
		var decor := MeshInstance3D.new()
		if qui == "marchande" and Kits.disponible():
			decor.mesh = HabitVille.etal()
			decor.material_override = Kits.materiau()
		else:
			_poser_forme(decor, "etal" if qui == "marchande" else "panneau")
		var dir := (v - pq).normalized()
		decor.position = _sol_ville(pq.x - dir.x * 1.6, pq.y - dir.y * 1.6)
		decor.rotation.y = atan2(dir.x, dir.y)
		add_child(decor)
		var p := Personnage.creer(pnj[qui].skin, pnj[qui].nom)
		p.position = _sol_ville(pq.x, pq.y)
		p.rotation.y = atan2(dir.x, dir.y)
		p.etiquette.modulate = Color("f0e0b0")
		add_child(p)
	# lot 8 : le prévôt, et le registre des terres sur son lutrin
	if not Donnees.parcelles.is_empty():
		var dp: Dictionary = Donnees.parcelles.prevot
		var pp := Vector2(float(dp.x), float(dp.z))
		var prevot := Personnage.creer(str(dp.skin), str(dp.nom))
		prevot.position = _sol_ville(pp.x, pp.y)
		prevot.rotation.y = atan2(v.x - pp.x, v.y - pp.y)
		prevot.etiquette.modulate = Color("f0e0b0")
		add_child(prevot)
		var de: Dictionary = Donnees.elevage.eleveuse
		var pe := Vector2(float(de.x), float(de.z))
		var eleveuse := Personnage.creer(str(de.skin), str(de.nom))
		eleveuse.position = _sol_ville(pe.x, pe.y)
		eleveuse.rotation.y = atan2(v.x - pe.x, v.y - pe.y)
		eleveuse.etiquette.modulate = Color("f0e0b0")
		add_child(eleveuse)
		# lot 4 : la barbière, son tabouret et son enseigne
		var db: Dictionary = Donnees.apparence.barbier
		var pb := Vector2(float(db.x), float(db.z))
		var barbiere := Personnage.creer(Apparence.encoder(db.apparence, {"tenue": db.tenue}), str(db.nom))
		barbiere.position = _sol_ville(pb.x, pb.y)
		barbiere.rotation.y = atan2(v.x - pb.x, v.y - pb.y)
		barbiere.etiquette.modulate = Color("f0e0b0")
		add_child(barbiere)
		var tab := MeshInstance3D.new()
		_poser_forme(tab, "tabouret")
		tab.position = _sol_ville(pb.x - 1.1, pb.y + 0.3)
		add_child(tab)
		var enseigne := MeshInstance3D.new()
		enseigne.mesh = Formes.mesh("enseigne_barbier")
		enseigne.position = _sol_ville(pb.x + 1.0, pb.y - 0.4)
		add_child(enseigne)
		var pr := Vector2(float(Donnees.parcelles.registre.x), float(Donnees.parcelles.registre.z))
		var lutrin := MeshInstance3D.new()
		_poser_forme(lutrin, "lutrin_registre")
		lutrin.position = _sol_ville(pr.x, pr.y)
		lutrin.rotation.y = atan2(v.x - pr.x, v.y - pr.y)
		add_child(lutrin)
	# palier 2 : les maîtres, et leur poste de travail en accès libre
	for id in Donnees.maitres.maitres:
		var m: Dictionary = Donnees.maitres.maitres[id]
		if not m.has("pos"):
			continue
		var pm := Vector2(float(m.pos[0]), float(m.pos[1]))
		var maitre := Personnage.creer(m.get("skin", "robot_0"), m.nom)
		maitre.position = _sol_ville(pm.x, pm.y)
		maitre.rotation.y = atan2(v.x - pm.x, v.y - pm.y)
		maitre.etiquette.modulate = Color("e0d0ff")
		add_child(maitre)
	for p in Artisanat.postes_du_village(monde).filter(func(q): return not q.get("dessine", false)):
		var poste := MeshInstance3D.new()
		_poser_forme(poste, str(p.type))
		poste.position = _sol_ville(p.x, p.z)
		poste.rotation.y = p.angle
		add_child(poste)
	# palier 4 : l'autel
	for lieu in Donnees.foi.lieux_sacres:
		var ls: Dictionary = Donnees.foi.lieux_sacres[lieu]
		var autel := MeshInstance3D.new()
		_poser_forme(autel, "autel")
		autel.position = _sol_ville(float(ls.x), float(ls.z))
		autel.rotation.y = atan2(v.x - float(ls.x), v.y - float(ls.z))
		add_child(autel)
	var veilleur := Personnage.creer("veilleur", "Le Veilleur")
	var pv := monde.point("veilleur")
	veilleur.position = _sol_ville(pv.x, pv.y)
	veilleur.rotation.y = atan2(v.x - pv.x, v.y - pv.y) + 0.6
	veilleur.etiquette.modulate = Color("c8d0ff")
	veilleur.name = "Veilleur"
	add_child(veilleur)


## Là où l'on pose un PNJ ou un meuble de la ville : sur le pavé d'une halle, sinon sur le sol.
func _sol_ville(x: float, z: float) -> Vector3:
	return Vector3(x, Capitale.sol(monde, x, z) if not Donnees.capitale.is_empty() else monde.hauteur(x, z), z)


# ================================================================ sous terre
## Entrer dans une grotte ou en sortir : tout ce qui est dehors se cache, et l'inverse.
func passer_sous_terre(oui: bool) -> void:
	if oui == sous_terre:
		return
	sous_terre = oui
	for c in get_children():
		_montrer(c)


func _montrer(c: Node) -> void:
	if not c is Node3D or c == grottes or c is Light3D or c is WorldEnvironment:
		return
	if c.has_meta("etage") and int(c.get_meta("etage")) < 0:
		c.visible = sous_terre
		return
	if sous_terre:
		if not c.has_meta("vu_dehors"):
			c.set_meta("vu_dehors", c.visible)
		c.visible = false
	elif c.has_meta("vu_dehors"):
		c.visible = bool(c.get_meta("vu_dehors"))
		c.remove_meta("vu_dehors")


# ================================================================ ciel et jour/nuit
func _ciel_et_lumiere() -> void:
	environnement = Environment.new()
	ciel = ShaderMaterial.new()
	ciel.shader = load("res://rendu/ciel.gdshader")
	var sky := Sky.new()
	sky.sky_material = ciel
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL          # il bouge tout le temps : sa lumière se recalcule peu à peu
	environnement.background_mode = Environment.BG_SKY
	environnement.sky = sky
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environnement.ambient_light_energy = 0.8
	environnement.fog_enabled = true
	environnement.fog_light_color = Color(0.7, 0.76, 0.8)
	environnement.fog_density = 0.0035
	environnement.fog_sky_affect = 0.0                       # le ciel se voile lui-même (`brume`, dans ciel.gdshader) : plus à l'horizon qu'au zénith
	var we := WorldEnvironment.new()
	we.environment = environnement
	add_child(we)
	soleil = DirectionalLight3D.new()
	soleil.shadow_enabled = true
	add_child(soleil)
	lune = DirectionalLight3D.new()
	lune.light_color = Color(0.55, 0.65, 1.0)
	lune.shadow_enabled = false
	add_child(lune)
	_regler_rendu()
	Rendu.suivre(_regler_rendu)


## Le niveau de graphismes a changé (ou on commence).
func _regler_rendu() -> void:
	Rendu.regler_moteur(get_viewport())
	Rendu.regler_air(environnement, soleil)


## heure de 0 à 24 ; met à jour soleil, lune, ciel, brouillard. lever et coucher : selon la saison (palier 5).
func regler_heure(heure: float, lever := 6.0, coucher := 18.0) -> void:
	var a: float
	if heure >= lever and heure <= coucher:
		a = (heure - lever) / (coucher - lever) * PI
	else:
		var nuit := 24.0 - (coucher - lever)
		a = PI + fposmod(heure - coucher, 24.0) / nuit * PI
	var haut := sin(a)
	soleil.rotation = Vector3(-a, deg_to_rad(-35.0), 0)
	var jour := clampf(haut * 3.0 + 0.3, 0.0, 1.0)
	var aube := clampf(1.0 - absf(haut) * 4.0, 0.0, 1.0) * clampf(haut + 0.3, 0.0, 1.0)
	var beau := environnement.ssao_enabled                     # rendu avancé : la lumière porte plus loin, les creux s'ombrent
	soleil.light_energy = jour * (1.55 if beau else 0.85) * _lum_meteo
	soleil.light_color = Color(1.0, 0.95, 0.88).lerp(Color(1.0, 0.55, 0.3), aube)
	soleil.visible = jour > 0.01
	soleil.shadow_enabled = ombres and jour > 0.2
	lune.rotation = Vector3(-a - PI, deg_to_rad(20.0), 0)
	lune.light_energy = (1.0 - jour) * 0.35
	lune.visible = jour < 0.99
	var c_jour := Color(0.36, 0.55, 0.85)
	var c_nuit := Color(0.02, 0.03, 0.08)
	var haut_ciel := c_nuit.lerp(c_jour, jour)
	var horizon := Color(0.06, 0.07, 0.12).lerp(Color(0.72, 0.78, 0.82), jour).lerp(Color(0.95, 0.6, 0.4), aube * 0.7)
	environnement.ambient_light_energy = lerpf(0.3, 0.45, jour) * (1.35 if beau else 1.0)
	if _lum_meteo < 0.9:
		haut_ciel = haut_ciel.lerp(Color(0.4, 0.42, 0.45) * jour, 1.0 - _lum_meteo)
		horizon = horizon.lerp(Color(0.55, 0.57, 0.6) * maxf(jour, 0.15), 1.0 - _lum_meteo)
	var gris := smoothstep(0.45, 0.85, _couvert)                 # ciel bouché : plus de bleu, un soleil pâle, une lumière égale partout
	if gris > 0.0:
		haut_ciel = haut_ciel.lerp(Color(0.44, 0.47, 0.52) * maxf(jour, 0.06), gris * 0.85)
		horizon = horizon.lerp(Color(0.60, 0.63, 0.67) * maxf(jour, 0.10), gris * 0.85)
		soleil.light_energy *= 1.0 - 0.72 * gris
		environnement.ambient_light_energy *= 1.0 + (0.9 if beau else 0.25) * gris
	environnement.fog_light_color = horizon
	environnement.fog_density = 0.0035 + _brouillard_meteo
	_air(heure, lever, jour, aube, haut_ciel, horizon)
	if _meteo == "orage":
		_eclair_t -= 1.0 / 60.0
		if _eclair_t <= 0.0:
			_eclair_t = randf_range(4.0, 14.0)
		if _eclair_t > randf_range(0.0, 1.0) and _eclair_t < 0.25 + randf() * 0.1:
			environnement.ambient_light_energy = 2.5
	environnement.background_mode = Environment.BG_COLOR if sous_terre else Environment.BG_SKY
	environnement.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR if sous_terre else Environment.AMBIENT_SOURCE_SKY
	if sous_terre:
		environnement.background_color = Color("050505")
		environnement.ambient_light_color = Color("8a8fa8")
		environnement.ambient_light_energy = 0.3
		environnement.fog_light_color = Color("050505")
		environnement.fog_density = 0.012
		environnement.volumetric_fog_density = 0.006
		if clair_dessous:
			environnement.background_color = Color("15191a")
			environnement.ambient_light_color = Color("d5d9e2")
			environnement.ambient_light_energy = 1.1
			environnement.fog_density = 0.0
			environnement.volumetric_fog_density = 0.0
		soleil.visible = false
		lune.visible = false
	grottes.regler(sous_terre, vue_fp, jour)
	Flamme.sous_terre = sous_terre
	var cam := get_viewport().get_camera_3d()
	Flamme.gerer(cam.global_position if cam else Vector3.ZERO, jour, get_process_delta_time(), cam)
	# les lanternes de la ville s'allument au coucher du soleil
	var nuit := int(Lumieres.il_fait_nuit(heure, {"lever": lever, "coucher": coucher}))
	if nuit != _nuit_ville:
		_nuit_ville = nuit
		for f in _flammes_ville:
			f.visible = nuit == 1


var _ciel_dit := []
var _ciel_t := -1.0


## Le ciel, et l'air entre les choses : brume du matin, rayons, brouillard.
func _air(heure: float, lever: float, jour: float, aube: float, haut_ciel: Color, horizon: Color) -> void:
	var t := Time.get_ticks_msec() / 1000.0
	_couvert = move_toward(_couvert, _couvert_voulu, get_process_delta_time() * 0.06) if _ciel_t >= 0.0 else _couvert_voulu
	_mouille = move_toward(_mouille, _mouille_voulu, get_process_delta_time() * (0.05 if _mouille_voulu > _mouille else 0.012)) if _ciel_t >= 0.0 else _mouille_voulu
	# le ciel se redessine quand quelque chose a changé, et vingt fois par seconde au plus pour les nuages
	var matin := smoothstep(-1.2, 0.3, heure - lever) * (1.0 - smoothstep(1.2, 3.6, heure - lever))         # elle se lève une heure avant le soleil
	var dit := [snappedf(heure, 0.004), _couvert, _lum_meteo]
	if dit != _ciel_dit or t - _ciel_t > 0.05:
		_ciel_dit = dit
		_ciel_t = t
		for x in [["haut", haut_ciel], ["horizon", horizon], ["sol", Color(0.05, 0.05, 0.06).lerp(Color(0.3, 0.32, 0.3), jour)], ["vers_soleil", soleil.basis.z], ["couleur_soleil", soleil.light_color],
				["vers_lune", lune.basis.z], ["jour", jour], ["aube", aube], ["couvert", _couvert], ["temps", t],
				["brume", 0.012 + 0.03 * matin + _brouillard_meteo * 55.0]]:
			ciel.set_shader_parameter(x[0], x[1])
		RenderingServer.global_shader_parameter_set("mouille", _mouille)
	# la clarté de l'air, pour ce qui n'a pas d'ombre : fumées, neige, éclaboussures
	var cl := (horizon.srgb_to_linear() * 0.75 + soleil.light_color.srgb_to_linear() * soleil.light_energy * 0.28 + Color(0.012, 0.016, 0.03)) * (1.0 if environnement.ssao_enabled else 0.9)
	RenderingServer.global_shader_parameter_set("clarte", Vector3(cl.r, cl.g, cl.b))
	if _pluie:
		(_pluie.mesh.material as StandardMaterial3D).albedo_color = Color(0.75, 0.8, 0.9, 0.5) * Color(1, 1, 1) * clampf(0.12 + jour * 0.75, 0.0, 1.0)
	ambiance.heure = heure
	ambiance.jour = jour
	environnement.ssr_enabled = Rendu.avance() and Rendu.niveau == Rendu.TRES_BEAU and _mouille > 0.25
	if not environnement.volumetric_fog_enabled:
		return
	var d := 0.003 + 0.012 * matin * _lum_meteo + _brouillard_meteo * 2.2 + 0.004 * aube + 0.004 * _mouille
	environnement.volumetric_fog_density = d
	# cette brume-là est éclairée par les lanternes : si le ciel n'en avait pas sa part, les toits se découperaient sur du noir
	environnement.volumetric_fog_sky_affect = lerpf(0.3, 1.0, maxf(1.0 - jour, smoothstep(0.004, 0.011, d)))
	environnement.volumetric_fog_albedo = Color(0.92, 0.94, 1.0).lerp(Color(1.0, 0.9, 0.8), aube)
	environnement.volumetric_fog_emission = horizon * 0.006
	soleil.light_volumetric_fog_energy = 0.7 + 0.35 * matin
	environnement.fog_density = 0.0012 + 0.0012 * matin + _brouillard_meteo
	environnement.fog_aerial_perspective = 0.55


# ================================================================ saisons et météo (palier 5)
## Couleur de l'herbe et du feuillage selon la saison (l'hiver blanchit la vallée).
func regler_saison(saison: String) -> void:
	if saison == _saison or not Donnees.saisons.saisons.has(saison):
		return
	_saison = saison
	var s: Dictionary = Donnees.saisons.saisons[saison]
	var th: Array = s.get("teinte_herbe", [1, 1, 1])
	if _herbe:
		# l'hiver recouvre l'herbe d'une texture de neige ; les autres saisons la teintent
		var neige: bool = s.get("neige_sol", false)
		_herbe.set_albedo_texture(load("res://monde/textures/%s.png" % ("neige" if neige else "herbe")))
		if ResourceLoader.exists("res://monde/textures/neige_relief.png"):
			_herbe.set_normal_texture(load("res://monde/textures/%s_relief.png" % ("neige" if neige else "herbe")))
		_herbe.set_albedo_color(Color.WHITE if neige else Color(float(th[0]), float(th[1]), float(th[2])))
	ambiance.saison = saison
	var fe: Array = s.get("teinte_feuillage", [1, 1, 1])
	ambiance.feuilles.color = Color(0.85, 0.45, 0.12) if saison == "automne" else Color(0.42, 0.52, 0.16) * Color(float(fe[0]), float(fe[1]), float(fe[2]))
	herbe.saison(saison, Color(float(th[0]), float(th[1]), float(th[2])))
	Nature.regler_saison(saison, Color.WHITE if s.get("neige_sol", false) else Color(float(th[0]), float(th[1]), float(th[2])))


func regler_meteo(type: String) -> void:
	if type == _meteo or not Donnees.meteo.types.has(type):
		return
	_meteo = type
	var m: Dictionary = Donnees.meteo.types[type]
	var vis := float(m.get("visibilite", 1.0))
	_lum_meteo = clampf(0.35 + vis * 0.65, 0.3, 1.0) if vis < 0.99 else 1.0
	_brouillard_meteo = (1.0 - vis) * 0.03
	_creer_precipitations()
	var part: String = m.get("particules", "")
	_couvert_voulu = 0.34 if vis >= 0.99 else clampf(0.55 + (1.0 - vis) * 0.9, 0.55, 1.0)
	_mouille_voulu = 1.0 if part == "pluie" else 0.0
	_pluie.emitting = part == "pluie"
	_neige.emitting = part == "neige"
	_pluie.amount = 900 if type == "orage" else 600
	_neige.amount = 900 if type == "blizzard" else 400
	_neige.gravity = Vector3(6.0 if type == "blizzard" else 0.6, -1.2, 0)


func _creer_precipitations() -> void:
	if precipitations:
		return
	precipitations = Node3D.new()
	add_child(precipitations)
	_pluie = _particules(Color(0.75, 0.8, 0.9, 0.55), Vector2(0.03, 0.6), Vector3(0, -24, 0), 1.1)
	_neige = _particules(Color(1, 1, 1, 0.95), Vector2(0.10, 0.10), Vector3(0.6, -1.2, 0), 7.0)
	_neige.mesh.material = Ambiance.matiere("particule")
	_neige.color = Color(1.2, 1.2, 1.25, 0.9)


func _particules(couleur: Color, taille: Vector2, gravite: Vector3, vie_s: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.amount = 500
	p.lifetime = vie_s
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(22, 1, 22)
	p.position = Vector3(0, 14, 0)
	p.direction = Vector3.DOWN
	p.spread = 4.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.0
	p.gravity = gravite
	var q := QuadMesh.new()
	q.size = taille
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = couleur
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y if taille.y > taille.x * 2.0 else BaseMaterial3D.BILLBOARD_ENABLED
	q.material = m
	p.mesh = q
	precipitations.add_child(p)
	return p


# ================================================================ aperçu de construction
var _fantome: MeshInstance3D
var _mat_ok: StandardMaterial3D
var _mat_non: StandardMaterial3D


func fantome(type: String) -> MeshInstance3D:
	if _fantome == null:
		_fantome = MeshInstance3D.new()
		_mat_ok = _mat_fantome(Color(0.3, 1.0, 0.4, 0.45))
		_mat_non = _mat_fantome(Color(1.0, 0.3, 0.25, 0.45))
		add_child(_fantome)
	_fantome.mesh = Formes.mesh(type)
	_fantome.visible = true
	_fantome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return _fantome


func fantome_valide(ok: bool) -> void:
	_fantome.material_override = _mat_ok if ok else _mat_non


func cacher_fantome() -> void:
	if _fantome:
		_fantome.visible = false


static func _mat_fantome(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
