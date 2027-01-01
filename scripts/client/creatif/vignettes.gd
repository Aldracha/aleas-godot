class_name Vignettes
extends Node
## Les petites images en 3D du catalogue créatif : chacune est photographiée une fois, à la demande, sur un plateau à part.
##   vignettes.demander("kit:Barrel", func(t): image.texture = t)
## Clés : objets du catalogue, « bat:rue_taverne » (plan), « mur:muret » (style), « ouv:arche », « pnj:<apparence> »,
## « modele:<n> » (n-ième modèle de la bibliothèque).

const COTE := 144
const BUSTE := AABB(Vector3(-0.4, 0.85, -0.2), Vector3(0.8, 0.95, 0.4))

static var _images := {}                # clé -> ImageTexture, gardées d'un projet à l'autre

var _vue: SubViewport
var _cam: Camera3D
var _scene: Node3D
var _file: Array = []                   # [[clé, retour], …]
var _en_cours := false


func _init() -> void:
	_vue = SubViewport.new()
	_vue.size = Vector2i(COTE, COTE)
	_vue.own_world_3d = true
	_vue.transparent_bg = true
	_vue.msaa_3d = Viewport.MSAA_4X
	_vue.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vue)
	eclairer(_vue)
	_cam = Camera3D.new()
	_cam.fov = 28
	_vue.add_child(_cam)
	_scene = Node3D.new()
	_vue.add_child(_scene)


static func eclairer(vue: SubViewport) -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("dfe4f0")
	e.ambient_light_energy = 0.55
	we.environment = e
	vue.add_child(we)
	var l := DirectionalLight3D.new()
	l.rotation = Vector3(-0.75, 0.75, 0)
	l.light_energy = 1.0
	vue.add_child(l)


static func oublier(cle: String) -> void:
	for k in _images.keys():
		if str(k).begins_with(cle):
			_images.erase(k)


func demander(cle: String, retour: Callable) -> void:
	if _images.has(cle):
		retour.call(_images[cle])
		return
	_file.append([cle, retour])


## Ce qu'on attendait pour un rayon qu'on vient de quitter n'est plus utile.
func vider() -> void:
	_file.clear()


func _process(_d: float) -> void:
	if not _en_cours and not _file.is_empty():
		_photographier()


func _photographier() -> void:
	_en_cours = true
	var x: Array = _file.pop_front()
	var cle: String = x[0]
	if not _images.has(cle):
		var c := contenu(cle)
		if c:
			_scene.add_child(c)
			if cle.begins_with("pnj:") and not cle.begins_with("pnj:bete_"):
				var p := c.find_child("perso", true, false) as Personnage
				for k in 90:                       # son corps se compose à côté
					await get_tree().process_frame
					if p == null or p._sq != null and k > 3:
						break
			cadrer(_cam, cadre(c, cle), cle)
			_vue.render_target_update_mode = SubViewport.UPDATE_ONCE
			await RenderingServer.frame_post_draw
			var im := _vue.get_texture().get_image() if DisplayServer.get_name() != "headless" else null
			_images[cle] = ImageTexture.create_from_image(im) if im else PlaceholderTexture2D.new()
			_scene.remove_child(c)
			c.queue_free()
	if _images.has(cle) and (x[1] as Callable).is_valid():
		(x[1] as Callable).call(_images[cle])
	_en_cours = false


static func cadrer(cam: Camera3D, b: AABB, cle := "", tour := 0.62) -> void:
	var r := maxf(0.05, b.size.length() * 0.5)
	var c := b.get_center()
	var dir := Vector3(sin(tour), 0.42, cos(tour)).normalized()
	if cle.begins_with("pnj:") and not cle.begins_with("pnj:bete_"):
		dir = Vector3(sin(tour - 0.3), 0.08, cos(tour - 0.3)).normalized()
	if cle.begins_with("route:") or cle.begins_with("eau:") or cle.begins_with("peindre:") or cle.begins_with("galerie:"):                     # vue de plus haut, et de plus près : c'est un sol
		dir = Vector3(sin(tour) * 0.8, 1.0, cos(tour) * 0.8).normalized()
		r *= 0.66
	cam.near = maxf(0.01, r * 0.05)
	cam.far = r * 40.0
	cam.look_at_from_position(c + dir * r / sin(deg_to_rad(cam.fov * 0.5)) * 0.92, c)


## Ce que l'image doit contenir : le buste d'un personnage, la bête entière (son squelette fausse les mesures), l'objet.
static func cadre(n: Node3D, cle: String) -> AABB:
	if not cle.begins_with("pnj:"):
		return encombrement(n)
	var p := n.get_node_or_null("perso") as Personnage
	if p == null or p._bete == null:
		return BUSTE
	var h: float = p._haut_bete
	var l: float = h * float(p._bete.forme.get("L", 1.2)) / maxf(0.05, float(p._bete.forme.get("H", 1.0)))
	return AABB(Vector3(-h * 0.2, 0, -l * 0.6), Vector3(h * 0.4, h * 1.35, l * 1.25))


static func encombrement(n: Node3D) -> AABB:
	var b := AABB()
	var premier := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or not mi.visible:
			continue
		var t := mi.transform
		var p := mi.get_parent()
		while p and p != n:
			if p is Node3D:
				t = (p as Node3D).transform * t
			p = p.get_parent()
		var x := t * mi.mesh.get_aabb()
		b = x if premier else b.merge(x)
		premier = false
	return b if not premier else AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)


static func _mi(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = null if m and m.has_meta("matieres") else mat
	return mi


## Le modèle à montrer pour une clé (un nœud neuf, à soi), ou null.
static func contenu(cle: String) -> Node3D:
	var n := Node3D.new()
	var quoi := cle.get_slice(":", 0)
	var nom := cle.substr(quoi.length() + 1)
	match "objet" if quoi in Creation.OBJETS else quoi:
		"objet":
			var m := FormesCreation.mesh(cle)
			if m == null:
				return null
			n.add_child(_mi(m, FormesCreation.materiau(cle)))
		"bat":
			_batiment(n, {"g": "batiment", "plan": nom, "x": 0.0, "z": 0.0, "graine": 1 + absi(hash(nom)), "habit": Creation.habit_de(nom)})
		"mur":
			nom = cle.substr(4)                            # « mur:perso:Mon mur »
			if not Creation.D().murs.has(nom):
				return null
			var S: Dictionary = Creation.D().murs[nom]
			var l := 7.0 if str(S.genre) == "rempart" else (3.2 if float(S.haut) < 3.0 else 5.0)
			var e := {"g": "mur", "style": nom, "points": [[-l, 0.0], [l * 0.35, 0.0], [l * 0.9, -l * 0.55]]}
			if str(S.genre) == "maison":
				e.points = [[-2.0, 0.0], [2.0, 0.0], [2.0, -3.0]]
				e.pans = {"0:1:0": "fenetre"} if MesModeles.est(nom) or nom != "maison_cloison" else {"0:1:0": "porte"}
				e.graine = 7
			if S.get("tours", false):
				e.tours = {"1": {"r": 2.6}}
				e.alt = float(S.haut)
			_mur(n, e)
		"route":
			var P := FormesCreation.Plat.new()
			var pre := PlaneMesh.new()
			pre.size = Vector2(8, 8)
			pre.orientation = PlaneMesh.FACE_Y
			var e := {"g": "route", "genre": nom, "points": [[-3.6, 2.6], [-0.8, 1.2], [0.6, -1.2], [3.6, -2.4]], "larg": minf(3.0, float(Creation.D().routes[nom].larg)), "bord": "pierres" if nom in ["pave", "dalles"] else ""}
			var herbe := Routes.matiere(int(Creation.D().routes[nom].get("sol", 0)) if nom == "herbe" else 0).duplicate()
			herbe.uv1_scale = Vector3.ONE * 8.0 * Routes.ECHELLES[0]
			n.add_child(_mi(pre, herbe))
			if nom == "herbe":                         # une route à demi effacée
				e.genre = "terre"
				e.points = [[-3.6, 2.6], [-0.8, 1.2], [0.0, 0.0]]
			n.add_child(_mi(Routes.ruban(e, P, 0.02), Routes.matiere(int(Routes.genre(e).sol))))
			if nom == "ornieres":
				n.add_child(_mi(Routes.ruban(e.merged({"larg": 0.7}, true), P, 0.03), Routes.matiere(0)))
			if str(e.bord) != "":
				n.add_child(_mi(Routes.bordure(e, P), Kits.materiau()))
		"passage":
			n.add_child(PassageVisuel.creer({"g": "passage", "x": 0.0, "z": 0.0, "a": 0.0, "larg": 3.0}, FormesCreation.Plat.new(), "Ailleurs"))
		"relief", "peindre", "eau", "galerie", "chemin", "entree":
			_terrain(n, quoi, nom)
		"pan":
			nom = cle.substr(4)
			if nom == "pignon":
				_mur(n, {"g": "mur", "style": "maison_colombage", "points": [[-2.0, -1.6], [2.0, -1.6], [2.0, 1.6], [-2.0, 1.6]], "ferme": true, "niveaux": 1, "graine": 12, "sol": "", "toit": "toit_tuile", "pignons": [2]})
				return n
			if nom == "avance":
				_mur(n, {"g": "mur", "style": "maison_pierre", "mat_haut": "colombage", "points": [[-2.0, 0.0], [2.0, 0.0], [2.0, -2.5]], "niveaux": 2, "avance": {"0:1": 1.0}, "graine": 12})
				return n
			if PanneauxKit.est(nom):
				var q := PanneauxKit.lire(nom)
				if q.is_empty():
					return null
				var a := Kits.Assemblage.new()
				var T := {Kits.ENDUIT: HabitVille.ENDUITS[0], Kits.BOIS: HabitVille.CHARPENTES[0]}
				var ty := PanneauxKit.type(q, "colombage")
				PanneauxKit.dessiner(a, Transform3D(), ty, q, nom == "kit:balcon", T, 12)
				var b := PanneauxKit.battant(q, 12)
				if not b.is_empty():
					a.piece(b[0], Transform3D(Basis(), b[1]), {Kits.FERRONNERIE: HabitVille.FER})
				n.add_child(_mi(a.maillage(), Kits.materiau()))
				return n
			if nom in ["vide", "garde"]:
				_mur(n, {"g": "mur", "style": "maison_pierre", "points": [[-2.0, 0.0], [2.0, 0.0]], "pans": {"0:0:0": nom, "0:1:0": nom}, "graine": 12})
				return n
			_mur(n, {"g": "mur", "style": "maison_pierre", "points": [[-1.0, 0.0], [1.0, 0.0]], "pans": {"0:0:0": nom}, "graine": 12})
		"ouv":
			var O: Dictionary = Creation.D().ouvertures[nom]
			var h := float(O.haut)
			_mur(n, {"g": "mur", "style": {"portillon": "muret", "passage": "muret", "porte": "mur_enduit", "cochere": "mur_pierre", "arche": "mur_pierre", "fortifiee": "enceinte"}[nom], "haut": {"portillon": 0.9, "passage": 0.9}.get(nom, h + 1.0),
				"points": [[-float(O.larg) - 0.8, 0.0], [float(O.larg) + 0.8, 0.0]], "ouv": [{"s": 0, "u": 0.5, "t": nom, "tours": false}]})
		"pnj":
			var p := Personnage.creer(nom, "")
			p.name = "perso"
			p.calme = 0.9
			n.add_child(p)
		"modele":
			var L := Creation.bibliotheque() if not nom.begins_with("jeu") else Creation.modeles_du_jeu()
			var k := int(nom.trim_prefix("jeu"))
			if k >= L.size():
				return null
			_modele(n, L[k])
	return n


## Les outils du terrain : un carré de sol, avec l'effet de l'outil.
static func _terrain(n: Node3D, quoi: String, nom: String) -> void:
	if quoi == "entree":
		GrottesVisuel.dessiner_bouche(n, {"nom": "Mine", "x": 0.0, "z": 0.0, "u": Vector2(0, -1), "y1": 0.0, "larg": 3.0, "couleur": VueMines.TEINTES.fer.darkened(0.12)}, FormesCreation.Plat.new())
		return
	if quoi in ["galerie", "chemin"]:
		var sol_de_mine := nom
		if quoi == "chemin":
			nom = "boyau"
		var G: Dictionary = Creation.D().galeries[nom]
		var l := []
		if G.get("plein", false):
			l = [{"g": "galerie", "genre": nom, "points": [[-3.5, -2.5], [1.5, -3.5], [3.8, 0.5], [1.0, 3.2], [-3.0, 2.2]], "ys": [0, 0, 0, 0, 0], "ferme": true, "plein": true}, {"g": "galerie", "genre": "galerie", "points": [[2.0, 0.0], [7.0, 1.0]], "ys": [0, 0], "etais": true}]
		else:
			l = [{"g": "galerie", "genre": nom, "points": [[-5.5, 2.5], [0.0, 0.0], [5.5, 1.5]], "ys": [0, 0, 0]}, {"g": "galerie", "genre": nom, "points": [[0.0, 0.0], [0.5, -5.0]], "ys": [0, 0]}]
		var ms := []
		for k in l.size():
			l[k].larg = (float(G.larg) if not G.get("plein", false) else 2.4) + (1.6 if quoi == "chemin" else 0.0)
			ms.append(Mines.morceau(k + 1, l[k]))
		var R := Mines.creuser(ms)
		var mat: ShaderMaterial = VueMines.materiau("fer").duplicate()
		mat.set_shader_parameter("atelier", 1.0)
		n.add_child(_mi(R.sol, mat))
		for m in ms:
			var g := Mines.garnir(m, R.trame)
			if g[0] and g[0].get_surface_count() > 0:
				n.add_child(_mi(g[0], Kits.materiau()))
		if quoi == "chemin":
			for x in l:
				var e := {"g": "route", "genre": sol_de_mine, "points": x.points, "ys": x.ys, "larg": 1.9}
				var t := Mines.tapis(e, R.trame)
				if t:
					var mc: ShaderMaterial = VueMines.materiau_chemin(e).duplicate()
					mc.set_shader_parameter("atelier", 1.0)
					n.add_child(_mi(t, mc))
		return
	var bosse := FastNoiseLite.new()
	bosse.frequency = 0.35
	var h := func(x: float, z: float) -> float:
		var d := sqrt(x * x + z * z) / 3.0
		var b := maxf(0.0, 1.0 - d * d)
		b = b * b * (3.0 - 2.0 * b)
		match nom if quoi == "relief" else quoi:
			"monter": return b * 3.4
			"creuser": return -b * 3.0
			"aplanir": return minf(1.5, b * 5.0)
			"adoucir": return b * 1.5
			"rampe": return clampf(x / 4.0 + 0.5, 0.0, 1.0) * 2.6 if absf(z) < 1.6 else (2.6 if x > 0.0 else 0.0)
			"bosseler": return bosse.get_noise_2d(x, z) * 3.6 * minf(1.0, b * 2.0)
			"retablir": return b * 3.0 if x < 0.0 else 0.0
			"eau":
				var y := _creux(nom, x, z)
				return -1.1 * smoothstep(0.5, -0.6, y)
		return 0.0
	var P := FormesCreation.Plat.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 32:
		for i in 32:
			for q in [[0, 0], [1, 0], [0, 1], [1, 0], [1, 1], [0, 1]]:
				var x: float = (i + q[0]) * 0.25 - 4.0
				var z: float = (j + q[1]) * 0.25 - 4.0
				st.set_smooth_group(0)
				st.set_uv(Vector2(x, z) * Routes.ECHELLES[0])
				st.add_vertex(Vector3(x, h.call(x, z), z))
	st.generate_normals()
	n.add_child(_mi(st.commit(), Routes.matiere(0)))
	if quoi == "peindre":
		var s := int(nom)
		if s != 255:
			var e := {"g": "route", "genre": "terre", "points": [], "ferme": true, "plein": true, "courbe": true}
			for k in 7:
				e.points.append([cos(TAU * k / 7.0) * (2.5 + 0.5 * (k % 2)), sin(TAU * k / 7.0) * (2.7 - 0.4 * (k % 3))])
			var st2 := Routes.ruban(e, P, 0.03)
			n.add_child(_mi(st2, Routes.matiere(s)))
	elif quoi == "eau":
		var pl := PlaneMesh.new()
		pl.size = Vector2(8, 8)
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.16, 0.40, 0.46, 0.92)
		m.roughness = 0.12
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var mi := _mi(pl, m)
		mi.position.y = -0.28
		n.add_child(mi)


## Distance au bord de l'eau, pour l'image d'une rivière ou d'un lac.
static func _creux(nom: String, x: float, z: float) -> float:
	match nom:
		"etang", "lac": return sqrt(x * x + z * z * 1.3) - (1.7 if nom == "etang" else 2.9) + 0.25 * sin(x * 1.7)
		"douves": return absf(maxf(absf(x), absf(z)) - 2.5) - 0.75
	return absf(z - sin(x * 0.9) * 0.9) - {"ruisseau": 0.25, "riviere": 0.85, "fleuve": 2.0}.get(nom, 0.8)


static func _batiment(n: Node3D, e: Dictionary) -> void:
	var s := Creation.structure(1, e, FormesCreation.Plat.new())
	if s.modules.is_empty():
		return
	var ville := HabitVille.pour(s)
	var mi := _mi(HabitVille.assembler(s, s.modules, true) if ville else FormesBatiments.assembler(s, s.modules, true, true), Kits.materiau() if ville else Formes.materiau())
	mi.position = Vector3(s.x, 0.0, s.z)
	mi.rotation.y = s.a
	n.add_child(mi)


static func _mur(n: Node3D, e: Dictionary, monde: Monde = null) -> void:
	var r := FormesMurs.assembler(e, monde if monde else FormesCreation.Plat.new())
	for k in ["mur", "battants"]:
		if r[k] and r[k].get_surface_count() > 0:
			n.add_child(_mi(r[k], Kits.materiau()))


static func _modele(n: Node3D, M: Dictionary) -> void:
	for e in M.elements:
		match str(e.g):
			"batiment":
				_batiment(n, e)
			"mur":
				_mur(n, e)
			"route":
				n.add_child(_mi(Routes.ruban(e, FormesCreation.Plat.new(), 0.12), Routes.matiere(int(Routes.genre(e).sol))))
			"objet":
				if M.genre == "batiment":
					continue                        # derrière les murs
				var m := FormesCreation.mesh(str(e.c), e.get("p", {}))
				if m:
					var mi := _mi(m, FormesCreation.materiau(str(e.c)))
					VueCreation.placer(mi, e)
					mi.scale = Vector3.ONE * float(e.get("e", 1.0))
					n.add_child(mi)
			"pnj":
				if M.genre == "batiment":
					continue
				var p := Personnage.creer(str(e.skin), "")
				p.name = "perso"
				if M.elements.size() > 1:
					VueCreation.placer(p, e)
				n.add_child(p)
