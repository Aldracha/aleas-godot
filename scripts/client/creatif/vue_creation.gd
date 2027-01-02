class_name VueCreation
extends Node3D
## Ce qu'on voit d'un projet créatif : un nœud par élément, et de quoi viser chacun (corps physiques fixes). Les couches :
## 1 = plein (arrête aussi le promeneur), 2 = se vise seulement (personnages, battants, vigne).

const PLEIN := 1
const VISE := 2

signal avance(fait: int, total: int)

var jeu := false                       # dans une partie : rien à viser, et le serveur s'occupe des bâtiments, des arbres, des gens
var _sourd: StaticBody3D
var creation: Creation
var monde: Monde
var visuel: MondeVisuel
var voirie: SolCreation                # les routes, peintes sur le terrain
var relief: ReliefCreation             # ce qu'on a sculpté, et l'eau
var en_geste := false                  # on est en train de sculpter ou de tirer une rivière
var _a_suivre := Rect2i()
var mines: VueMines
var _nappes := {}                      # carré -> la surface de ses rivières et de ses lacs
var noeuds := {}                       # numéro -> Node3D
var sous := false                      # on regarde sous terre : les mines
var coupe := -1                        # étage du haut encore montré (-1 : tout ; 9 : tout sauf les toits)
var nuit := false
var _formes := {}                      # clé -> ConcavePolygonShape3D
var _cadres: Array[MeshInstance3D] = []
var _mat_cadre: StandardMaterial3D


func _init(c: Creation, m: Monde, v: MondeVisuel) -> void:
	creation = c
	monde = m
	visuel = v


func _ready() -> void:
	_mat_cadre = trait_visible(Color("ffd76a"))
	relief = ReliefCreation.new(monde, visuel.terrain)
	voirie = SolCreation.new(monde, visuel.terrain, relief, monde.base == "" or creation.terrain.has("calque"))
	mines = VueMines.new(self)
	add_child(mines)


func _process(_d: float) -> void:
	if not get_viewport().disable_3d:
		recomposer()
	if voirie.a_peindre() and not get_viewport().disable_3d:
		peindre()


## Le relief ou l'eau ont changé : on recalcule le sol, puis ce qui repose dessus suit. Pendant un geste (pinceau, rivière qu'on tire),
## seulement le sol : les maisons et l'herbe attendent qu'on lâche.
func recomposer() -> void:
	if relief.a_composer() and relief.composer():
		sol_change(relief.changes)
	_redessiner_nappes()
	if not en_geste:
		_suite_du_sol()


func sol_change(r: Rect2i) -> void:
	voirie.renaturer(r.grow(1))
	visuel.relief_change(r.grow(1))
	_a_suivre = r if not _a_suivre.has_area() else _a_suivre.merge(r)


func _suite_du_sol() -> void:
	if not _a_suivre.has_area():
		return
	var z := Rect2(_a_suivre).grow(8.0)
	_a_suivre = Rect2i()
	visuel.herbe.refaire_zone(z)
	for id in noeuds.keys():
		var e: Dictionary = creation.elements.get(id, {})
		if e.get("g", "") in ["batiment", "mur", "entree", "passage"] and not e.has("sur") and _touche(e, z):
			if e.g == "batiment":
				noeuds[id].set_meta("e", {"g": "batiment"})
			refaire(id)
		elif e.get("g", "") == "route" and not Routes.dessous(e) and str(e.get("bord", "")) != "" and _touche(e, z):
			_border(id, noeuds[id], e)


static func _touche(e: Dictionary, z: Rect2) -> bool:
	if e.has("points"):
		return z.intersects(Cadastre.boite(FormesMurs.points(e)).grow(0.1), true)
	return e.has("x") and z.has_point(Vector2(float(e.x), float(e.z)))


func _redessiner_nappes() -> void:
	for k in relief.nappes:
		if _nappes.has(k):
			_nappes[k].queue_free()
			_nappes.erase(k)
		visuel.reflet.locales.erase(k)
		var m := relief.nappe(k)
		if m == null:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = visuel.eau.material_override
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.layers = Reflet.COUCHE_CACHEE
		mi.visible = not sous
		add_child(mi)
		_nappes[k] = mi
		visuel.reflet.locales[k] = m.get_aabb().get_center()
	relief.nappes.clear()


## Repeint le sol là où des routes ont changé, puis refait les bordures d'alentour (elles s'ouvrent aux croisements).
func peindre() -> void:
	voirie.peindre()
	if en_geste:
		return
	var z := voirie.peints
	visuel.herbe.refaire_zone(Rect2(z))
	for id in voirie.routes:
		if id > 0 and noeuds.has(id) and str(voirie.routes[id].e.get("bord", "")) != "" and voirie.peints.intersects(voirie.routes[id].rect):
			_border(id, noeuds[id], voirie.routes[id].e)


## Les routes du projet (sans celle qu'on est en train de tracer).
func routes() -> Array:
	return voirie.ordre.filter(func(i): return i > 0)


func _border(id: int, n: Node3D, e: Dictionary) -> void:
	for x in n.get_children():
		x.queue_free()
	if str(e.get("bord", "")) == "":
		return
	var m := Routes.bordure(e, monde, func(q: Vector2) -> bool: return not voirie.croise(q, id))
	if m and m.get_surface_count() > 0:
		var mi := Vignettes._mi(m, Kits.materiau())
		mi.visibility_range_end = 160.0
		n.add_child(mi)


static func trait_visible(c: Color, dessus := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.no_depth_test = dessus
	m.disable_fog = true
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = 10 if dessus else 0
	return m


## Tout construire, un peu à chaque image : la fenêtre reste vivante pendant le chargement.
func tout() -> void:
	var ids := creation.elements.keys()
	var d_abord := ids.filter(func(i): return creation.elements[i].g in ["relief", "eau", "entree"])        # les maisons se posent sur le sol fini
	for i in d_abord:
		refaire(i)
	recomposer()
	ids = ids.filter(func(i): return not creation.elements[i].g in ["relief", "eau", "entree"])
	var t := Time.get_ticks_msec()
	for k in ids.size():
		refaire(ids[k])
		if Time.get_ticks_msec() - t > 40:
			avance.emit(k + 1, ids.size())
			await get_tree().process_frame
			t = Time.get_ticks_msec()
	peindre()
	avance.emit(ids.size(), ids.size())
	creation.change.connect(func(l): for i in l: refaire(i))


var vite := false                      # pendant qu'on étire un mur : les toits restent sans relief


## Refait un élément ; un étage à part qui a bougé fait refaire aussi le toit ou la terrasse du dessous.
func refaire(id: int) -> void:
	var a: Dictionary = noeuds[id].get_meta("e", {}) if is_instance_valid(noeuds.get(id)) else {}
	_refaire(id)
	var e: Dictionary = creation.elements.get(id, {})
	if vite or (not a.has("sur") and not e.has("sur")) or (a.get("sur") == e.get("sur") and a.get("points") == e.get("points")):
		return
	for i in ([int(a.get("sur", 0))] if a.get("sur") == e.get("sur") else [int(a.get("sur", 0)), int(e.get("sur", 0))]):
		if creation.elements.has(i) and noeuds.has(i):
			_refaire(i)


func _refaire(id: int) -> void:
	if not creation.elements.has(id):
		_retirer(id)
		return
	var e: Dictionary = creation.elements[id]
	var ancien: Node3D = noeuds.get(id)
	if ancien and is_instance_valid(ancien) and ancien.has_meta("e"):
		var a: Dictionary = ancien.get_meta("e")
		if e.g in ["objet", "pnj"] and a.g == e.g and _memes(a, e, ["x", "y", "z", "a", "rx", "rz", "dans", "nom", "metier", "dialogue", "passant", "role", "rayon"] if e.g == "pnj" else ["x", "y", "z", "a", "rx", "rz", "dans"]):
			ancien.set_meta("e", e)              # il n'a fait que bouger
			placer(ancien, e)
			if e.g == "pnj":
				(ancien.get_node("perso") as Personnage).etiquette.text = str(e.get("nom", ""))
			_couper_un(id)
			_degager(id, e)
			return
	_retirer(id)
	if jeu and (e.g in ["batiment", "pnj", "coupe"] or (e.g == "objet" and (CarteCreation.type_ressource(str(e.c)) != "" or CarteCreation.utile(e)))):
		return
	var n: Node3D = null
	match str(e.g):
		"objet": n = _objet(id, e)
		"batiment": n = _batiment(id, e)
		"mur": n = _mur(id, e)
		"route":
			if Routes.dessous(e):
				mines.chemin(id, e)
			else:
				voirie.changer(id, e)
			n = Node3D.new()
			add_child(n)
		"relief":
			relief.carre(id, e)
			n = Node3D.new()
			add_child(n)
		"eau":
			relief.eau(id, e)
			n = Node3D.new()
			add_child(n)
		"galerie":
			mines.galerie(id, e)
			n = Node3D.new()
			add_child(n)
		"entree":
			relief.entree(id, e)
			n = mines.entree(id, e)
			for m in n.get_children():
				if m is MeshInstance3D and m.get_index() == 0:
					_corps(id, PLEIN, _forme("", m.mesh), n)
			add_child(n)
		"pnj": n = _pnj(id, e)
		"passage":
			n = PassageVisuel.creer(e, monde, Cartes.titre(str(e.get("vers", ""))) if str(e.get("vers", "")) != "" else "")
			for m in n.get_children():
				if m is MeshInstance3D:
					_corps(id, PLEIN, _forme("", m.mesh), m)
			add_child(n)
		"coupe":
			visuel_ressource(int(e.res), true)
			n = Node3D.new()                     # rien à voir : de quoi remettre l'arbre si on annule
			add_child(n)
	if n:
		n.set_meta("e", e)
		noeuds[id] = n
		_couper_un(id)
		_degager(id, e)


## L'herbe ne pousse pas sous ce qui est posé au sol (les bâtiments s'en chargent eux-mêmes ; un mur est trop mince pour la gêner).
func _degager(id: int, e: Dictionary) -> void:
	if e.g != "objet" or Nature.existe(str(e.c)):
		return
	var c := cadre(id)
	var b: AABB = (c[0] as Transform3D) * (c[1] as AABB)
	var m := b.get_center()
	if b.position.y - monde.hauteur(m.x, m.z) < 0.5:
		visuel.herbe.occuper(id, m.x, m.z, clampf(maxf(b.size.x, b.size.z) * 0.5, 0.25, 9.0))
	else:
		visuel.herbe.liberer(id)


static func _memes(a: Dictionary, b: Dictionary, sauf: Array) -> bool:
	for k in a:
		if not k in sauf and (not b.has(k) or b[k] != a[k]):
			return false
	for k in b:
		if not k in sauf and not a.has(k):
			return false
	return true


func _retirer(id: int) -> void:
	var n: Node3D = noeuds.get(id)
	if n == null:
		return
	noeuds.erase(id)
	visuel.herbe.liberer(id)
	if not is_instance_valid(n):
		return
	var e: Dictionary = n.get_meta("e", {})
	if e.get("g", "") == "route":
		if Routes.dessous(e):
			mines.chemin(id, {})
		else:
			voirie.changer(id, {})
		n.queue_free()
	elif e.get("g", "") in ["galerie", "entree"]:
		if not creation.elements.has(id):
			if e.g == "galerie":
				mines.galerie(id, {})
			else:
				mines.entree(id, {})
				relief.entree(id, {})
		n.queue_free()
	elif e.get("g", "") in ["relief", "eau"]:
		if not creation.elements.has(id):
			if e.g == "eau":
				relief.eau(id, {})
			else:
				relief.carre(id, {})
		n.queue_free()
	elif e.get("g", "") == "batiment":
		visuel.retirer_structure(id)
	elif e.get("g", "") == "coupe":
		visuel_ressource(int(e.res), false)
		n.queue_free()
	else:
		n.queue_free()


## Un arbre ou un rocher de la carte, enlevé (sans laisser de souche) ou remis.
func visuel_ressource(res: int, enlever: bool) -> void:
	if visuel.foret.a(res):
		visuel.foret.oter(res, enlever)
		return
	var x: Array = visuel._index.get(res, [])
	if x.is_empty():
		return
	var cache := Transform3D(Basis().scaled(Vector3.ZERO), (x[2] as Transform3D).origin)
	x[3].multimesh.set_instance_transform(x[1], cache if enlever else x[2])


# ================================================================ poser les nœuds
static func placer(n: Node3D, e: Dictionary) -> void:
	n.position = Vector3(float(e.x), float(e.get("y", 0.0)), float(e.z))
	n.basis = base(e)


static func base(e: Dictionary) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(float(e.get("a", 0.0)))) * Basis(Vector3.RIGHT, deg_to_rad(float(e.get("rx", 0.0)))) * Basis(Vector3.BACK, deg_to_rad(float(e.get("rz", 0.0))))


func _corps(id: int, couche: int, forme: Shape3D, ou: Node3D) -> StaticBody3D:
	if jeu:
		if _sourd == null:
			_sourd = StaticBody3D.new()
			_sourd.collision_layer = 0
			_sourd.add_child(CollisionShape3D.new())
			add_child(_sourd)
		return _sourd
	var b := StaticBody3D.new()
	b.collision_layer = couche
	b.collision_mask = 0
	b.set_meta("id", id)
	b.set_meta("couche", couche)
	var c := CollisionShape3D.new()
	c.shape = forme
	b.add_child(c)
	ou.add_child(b)
	return b


func _forme(cle: String, mesh: Mesh, e := 1.0) -> Shape3D:
	if jeu:
		return null
	var k := cle if is_equal_approx(e, 1.0) else "%s x%.3f" % [cle, e]
	if cle == "" or not _formes.has(k):
		var f := mesh.get_faces()
		if not is_equal_approx(e, 1.0):
			for i in f.size():
				f[i] *= e
		var s := ConcavePolygonShape3D.new()
		s.backface_collision = true
		s.set_faces(f)
		if cle == "":
			return s
		_formes[k] = s
	return _formes[k]


func _objet(id: int, e: Dictionary) -> Node3D:
	var c := FormesCreation.vrai(str(e.c))
	var p: Dictionary = e.get("p", {})
	var m := FormesCreation.mesh(c, p)
	var n := Node3D.new()
	var t := float(e.get("e", 1.0))
	if m and m.get_surface_count() > 0:
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = FormesCreation.materiau(c)
		mi.scale = Vector3.ONE * t
		var r := FormesCreation.boite(c, p).size.length() * t
		if r < 4.0:
			mi.visibility_range_end = maxf(28.0, r * 45.0)
		if r < 0.6:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
		if c.begins_with("nature:"):
			_plante(id, c.trim_prefix("nature:"), mi, n, t)
			placer(n, e)
			add_child(n)
			return n
		var montee := FormesCreation.montee(c, p)
		if MesModeles.est(c):
			_corps_perso(id, c, m, t, n)
			_flammes(n, str(e.c), e, t)
			placer(n, e)
			add_child(n)
			return n
		_corps(id, VISE if c.contains("Vine") or c.contains("champ") else PLEIN, _pente(montee, t) if not montee.is_empty() else _forme(c + (JSON.stringify(p) if not p.is_empty() else ""), m, t), n)
	_flammes(n, c, e, t)
	placer(n, e)
	add_child(n)
	return n


## Un modèle ajouté par un joueur : on s'y cogne d'après sa forme exacte, sa boîte, ou pas du tout.
func _corps_perso(id: int, c: String, m: Mesh, t: float, n: Node3D) -> void:
	var dur := str(MesModeles.fiche(c.trim_prefix(MesModeles.PREFIXE)).dur)
	if dur == "boite" or m.get_faces().size() > 180000:
		var b := m.get_aabb()
		var x := BoxShape3D.new()
		x.size = (b.size * t).max(Vector3.ONE * 0.02)
		(_corps(id, PLEIN if dur != "non" else VISE, x, n).get_child(0) as Node3D).position = b.get_center() * t
	else:
		_corps(id, PLEIN if dur != "non" else VISE, _forme(c, m, t), n)


## Un modèle a changé : formes à refaire, puis tous les éléments qui le montrent.
func modele_change(c: String) -> void:
	for k in _formes.keys():
		if str(k).begins_with(c):
			_formes.erase(k)
	var nom := c.trim_prefix(MesModeles.PREFIXE)
	var origine := str(MesModeles.fiche(nom).origine)
	for id in creation.elements.keys():
		var e: Dictionary = creation.elements[id]
		if (e.g == "objet" and (str(e.c) == c or (origine != "" and str(e.c) == origine))) or e.g == "mur" and (JSON.stringify(e).contains(MesModeles.PREFIXE)) or (e.g == "pnj" and str(e.get("main", "")) == c):
			_retirer(id)
			refaire(id)


## Un arbre, une plante, un rocher : plus simple de loin ; on se cogne au tronc et aux rochers, pas aux feuilles ni à l'herbe.
func _plante(id: int, nom: String, mi: MeshInstance3D, n: Node3D, t: float) -> void:
	var arbre := nom.contains("Tree") or nom.begins_with("Pine")
	var N := Nature.niveaux(nom) if nom != "souche" else 1
	if N > 1:
		var seuils := [40.0, 110.0, 470.0] if N == 3 else [40.0, 240.0]
		for k in N:
			var x := mi if k == 0 else MeshInstance3D.new()
			if k > 0:
				x.mesh = Nature.maillage(nom, k)
				x.material_override = mi.material_override
				x.scale = mi.scale
				x.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if k == 1 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				x.visibility_range_begin = seuils[k - 1]
				n.add_child(x)
			x.visibility_range_end = seuils[k]
	var dur := arbre or nom.begins_with("Rock_") or nom == "souche"
	var forme := _forme("nature:" + nom.get_slice("@", 0), Foret.souche() if nom == "souche" else Nature.maillage(nom, 1 if N > 1 else 0), t)
	if not arbre:
		_corps(id, PLEIN if dur else VISE, forme, n)
		return
	_corps(id, VISE, forme, n)
	var cle := "tronc:%s x%.3f" % [nom.get_slice("@", 0), t]
	if not _formes.has(cle):
		var a := Nature.tableaux(nom, 1)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var i: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var f := PackedVector3Array()
		for k in range(0, i.size(), 3):
			if roundi(c[i[k]].a * 255.0 / 16.0) in [1, 2, 3] and minf(v[i[k]].y, minf(v[i[k + 1]].y, v[i[k + 2]].y)) < 3.0:
				for q in 3:
					f.append(v[i[k + q]] * t)
		var s := ConcavePolygonShape3D.new()
		s.backface_collision = true
		s.set_faces(f)
		_formes[cle] = s
	_corps(id, PLEIN, _formes[cle], n)


## Un escalier se monte comme une pente : le pied ne bute pas sur chaque marche.
static func _pente(m: Array, t: float) -> Shape3D:
	var x: float = m[2] * 0.5 * t
	var L: float = m[0] * t
	var H: float = m[1] * t
	var s := ConcavePolygonShape3D.new()
	s.backface_collision = true
	s.set_faces(PackedVector3Array([Vector3(-x, 0, 0), Vector3(x, 0, 0), Vector3(x, H, -L), Vector3(-x, 0, 0), Vector3(x, H, -L), Vector3(-x, H, -L)]))
	return s


## Bougies, torches, lanternes et foyers : ils s'allument à la nuit, ou selon le réglage « feu ».
func _flammes(n: Node3D, c: String, e: Dictionary, t: float) -> void:
	var L: Array = FormesCreation.fiche(c).get("flammes", [])
	var type := c.trim_prefix("forme:")
	var d := {}
	if c.begins_with("forme:"):
		d = {"portee": 9.0, "flamme": [0, 0.14, 0]} if type == "feu_de_camp" else Donnees.lumieres.lumieres.get(type, Donnees.lumieres.foyers.get(type, {}))
		if d.has("flamme"):
			L = [d.flamme]
		if type == "feu_de_camp" or type == "cheminee":
			var b := MondeVisuel.braises(0.44) if type == "feu_de_camp" else MondeVisuel._braises_atre()
			b.position *= t
			b.scale *= t
			n.add_child(b)
	if not L.is_empty():
		Flamme.sur(n)
	for k in L.size():
		var f := MondeVisuel.flamme_posee(type, d) if d.has("flamme") else Flamme.creer(6.0 * maxf(t, 0.6), 0.42 * t)
		if d.has("flamme"):
			f.scale = Vector3.ONE * t
			f.portee *= maxf(t, 0.6)
		f.position = Vector3(float(L[k][0]), float(L[k][1]), float(L[k][2])) * t
		f.set_meta("feu", quand_feu(e))
		f.pied = maxf(0.15, f.position.y)
		if k > 0:
			f.eclaire = false                       # un chandelier à trois branches : une seule lumière, plus forte
		elif L.size() > 1:
			f.force *= 1.0 + 0.25 * (L.size() - 1)
		f.visible = f.get_meta("feu") == "toujours" or (nuit and f.get_meta("feu") == "nuit")
		f.add_to_group("flammes_creation")
		n.add_child(f)


## Sous terre, il fait toujours noir : les lumières y brûlent tout le temps, sauf réglage.
static func quand_feu(e: Dictionary) -> String:
	return str(e.get("feu", "toujours" if e.get("mine", false) else "nuit"))


func regler_nuit(oui: bool) -> void:
	if oui == nuit:
		return
	nuit = oui
	for f in get_tree().get_nodes_in_group("flammes_creation"):
		f.visible = f.get_meta("feu") == "toujours" or (nuit and f.get_meta("feu") == "nuit")


func _pnj(id: int, e: Dictionary) -> Node3D:
	var n := Node3D.new()
	var bete := str(e.get("skin", "")).begins_with("bete_")
	var p := Personnage.creer(str(e.get("skin", "voyageur")), str(e.get("nom", "")))
	p.name = "perso"
	p.etiquette.modulate = Color("f0e0b0")
	n.add_child(p)
	posture(p, str(e.get("posture", "debout")), str(e.get("main", "")))
	if bete:
		var H := maxf(0.25, p._haut_bete)
		var bo := BoxShape3D.new()
		bo.size = Vector3(H * 0.45, H, H * 1.3)
		(_corps(id, VISE, bo, n).get_child(0) as Node3D).position.y = H * 0.5
		placer(n, e)
		add_child(n)
		return n
	var b := CapsuleShape3D.new()
	b.radius = 0.32
	b.height = maxf(1.0, p.hauteur())
	var corps := _corps(id, VISE, b, n)
	(corps.get_child(0) as Node3D).position.y = b.height * 0.5
	placer(n, e)
	add_child(n)
	return n


static func posture(p: Personnage, quoi: String, main := "") -> void:
	p.haut = 0
	p.siege = false
	match quoi:
		"mains_jointes":
			p.etat = Personnage.ETAT_REPOS
			p.haut = 2
		"assis_siege":
			p.etat = Personnage.ETAT_ASSIS
			p.siege = true
		"debout":
			p.etat = Personnage.ETAT_REPOS
		_:
			if quoi.begins_with("g:"):
				p.etat = Gestes.BASE + maxi(0, Gestes.LISTE.find(quoi.substr(2)))
			else:
				p.etat = Gestes.ETATS.get(quoi, 0)
	p.tenir(main)


func _mur(id: int, e: Dictionary) -> Node3D:
	var n := Node3D.new()
	if FormesMaison.est(e):                       # un nœud par étage, et le toit : la vue en coupe les ôte comme ceux d'un bâtiment
		var M := FormesMaison.assembler(e, monde, creation.contours_sur(id) if FormesMurs.ferme(e) else [], vite)
		n.set_meta("souci", str(M.get("souci", "")))
		for quoi in ["groupes", "battants"]:
			for k in M[quoi]:
				if M[quoi][k].get_surface_count() == 0:
					continue
				var mi := MeshInstance3D.new()
				mi.name = k if quoi == "groupes" else "b" + str(k).substr(1)
				mi.mesh = M[quoi][k]
				mi.material_override = null if mi.mesh.has_meta("matieres") else Kits.materiau()
				n.add_child(mi)
				_corps(id, PLEIN if quoi == "groupes" else VISE, _forme("", mi.mesh), mi)
		add_child(n)
		return n
	var r := FormesMurs.assembler(e, monde)
	for k in ["mur", "battants"]:
		var m: Mesh = r[k]
		if m == null or m.get_surface_count() == 0:
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = m
		mi.material_override = null if m.has_meta("matieres") else Kits.materiau()
		n.add_child(mi)
		_corps(id, PLEIN if k == "mur" else VISE, _forme("", m), n)
	add_child(n)
	return n


func _batiment(id: int, e: Dictionary) -> Node3D:
	if Creation.plan_de(e).is_empty():
		return null
	var s := Creation.structure(id, e, monde)
	visuel.ajouter_structure(s)
	var n: Node3D = visuel._structures[id]
	n.set_meta("s", s)
	var groupes := {}
	for m in s.modules:
		var cle: String = "toit" if Batiments.def(m.t).get("famille", "") in ["toit", "pignon"] else "e%d" % int(m.n)
		if not groupes.has(cle):
			groupes[cle] = []
		groupes[cle].append(m)
	for c in n.get_children():
		if not c is MeshInstance3D:
			continue
		var nom := String(c.name)
		var mi := c as MeshInstance3D
		var forme := ConcavePolygonShape3D.new()
		forme.backface_collision = true
		if nom == "fondation":
			forme.set_faces(mi.mesh.get_faces())
		elif nom == "toit":
			forme.set_faces((mi.get_child(0) as MeshInstance3D).mesh.get_faces() if mi.get_child_count() > 0 and mi.get_child(0) is MeshInstance3D else mi.mesh.get_faces())
		else:
			forme.set_faces(faces(s, groupes.get(nom, [])))
		_corps(id, PLEIN, forme, mi)
	return n


## Les murs, sols et escaliers d'un étage, en quelques faces simples (repère du bâtiment) : on les vise et on s'y cogne.
static func faces(s: Dictionary, modules: Array) -> PackedVector3Array:
	var f := PackedVector3Array()
	var cases := HabitVille.cases_de(s)
	var ville := HabitVille.pour(s)
	var boite := func(T: Transform3D, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
		var p := []
		for q in [[x0, y0, z0], [x1, y0, z0], [x1, y0, z1], [x0, y0, z1], [x0, y1, z0], [x1, y1, z0], [x1, y1, z1], [x0, y1, z1]]:
			p.append(T * Vector3(q[0], q[1], q[2]))
		for q in [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7], [4, 5, 6, 7], [0, 1, 2, 3]]:
			for k in [0, 1, 2, 0, 2, 3]:
				f.append(p[q[k]])
	for m in modules:
		var dm := Batiments.def(m.t)
		var T := FormesBatiments.transformation(s, m)
		match str(dm.get("famille", "")):
			"mur":
				var o := str(dm.get("ouverture", ""))
				var d := HabitVille._dehors(m, cases) if ville else Vector2.ZERO
				var e := FormesBatiments.epaisseur(m.t) * 0.5
				var z := [-e, e]
				if d != Vector2.ZERO and str(m.t).begins_with("mur_") and FormesBatiments.matiere(m.t) in ["colombage", "brique", "pierre", "pierre_taille", "bois"] and (not o in ["baie", "comptoir"] or m.has("kit")):
					T = HabitVille._pose_mur(s, m, d)
					z = [-0.31, 0.09]
				var l := sqrt(2.0) if int(m.c) >= 4 else 1.0
				match o:
					"porte", "baie":
						var g := 0.55 if o == "porte" else 0.86
						var h := 2.2 if o == "porte" else 2.6
						boite.call(T, -l, -g, 0.0, 3.0, z[0], z[1])
						boite.call(T, g, l, 0.0, 3.0, z[0], z[1])
						boite.call(T, -g, g, h, 3.0, z[0], z[1])
					"libre", "garde":
						boite.call(T, -l, -l + 0.12, 0.0, 3.0, -0.1, 0.1)
						boite.call(T, l - 0.12, l, 0.0, 3.0, -0.1, 0.1)
						if m.t != "garde_corps":
							boite.call(T, -l, l, 2.7, 3.0, -0.1, 0.1)
						if m.t != "portique":
							boite.call(T, -l, l, 0.0, 1.0, -0.05, 0.05)
					_:
						if m.t == "garde_corps":
							boite.call(T, -l, l, 0.0, 1.0, -0.05, 0.05)
						else:
							boite.call(T, -l, l, 0.0, 3.0, z[0], z[1])
			"sol":
				T.basis = Basis()
				var c := [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]
				var q := int(m.get("q", -1))
				for t in ([[0, 1, 2], [0, 2, 3]] if q < 0 else [[(q + 3) % 4, q, (q + 1) % 4]]):
					for y in [0.0, -0.12]:
						for k in t:
							f.append(T * (c[k] + Vector3(0, y, 0)))
			"acces":
				if m.t == "escalier":
					for k in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1)]:
						f.append(T * k)
					for k in [Vector3(-0.8, 0, 2), Vector3(0.8, 0, 2), Vector3(0.8, 3, -1), Vector3(-0.8, 0, 2), Vector3(0.8, 3, -1), Vector3(-0.8, 3, -1)]:
						f.append(T * k)
				else:
					boite.call(T, -0.3, 0.3, 0.0, 3.0, -0.95, -0.85)
	return f


# ================================================================ vue en coupe
func couper(n: int) -> void:
	coupe = n
	for id in noeuds:
		_couper_un(id)


func _couper_un(id: int) -> void:
	var n: Node3D = noeuds.get(id)
	if n == null or not is_instance_valid(n):
		return
	var e: Dictionary = n.get_meta("e")
	if bool(e.get("mine", false)) != sous:             # de l'autre côté du sol : ni vu, ni visé
		if not n.has_meta("cache"):
			n.set_meta("cache", true)
			n.visible = false
			for b in n.find_children("*", "StaticBody3D", true, false):
				b.collision_layer = 0
		return
	if n.has_meta("cache"):
		n.remove_meta("cache")
		n.visible = true
		for b in n.find_children("*", "StaticBody3D", true, false):
			b.collision_layer = int(b.get_meta("couche"))
	if Creation.conteneur(e):
		var ici := coupe if coupe < 0 or coupe == 9 else maxi(-2, coupe - creation.rang_etage(id))      # -2 : tout est au-dessus de la coupe
		for c in n.get_children():
			if not c is MeshInstance3D or c.name == "fondation":
				continue
			var nom := String(c.name)
			var vu := coupe < 0 or (ici >= 0 and nom[0] in ["e", "b"] and int(nom.substr(1)) <= ici)
			if nom == "toit" and coupe >= 0:                # la terrasse, ou le toit bas au pied d'un étage à part, se voient de cet étage
				vu = str(e.get("toit", "")) == "terrasse" and coupe == 9 or (coupe < 9 and e.g == "mur" and ici >= FormesMaison.niveaux(e) and (str(e.get("toit", "")) == "terrasse" or not creation.etages_sur(id).is_empty()))
			c.visible = vu
			for b in c.get_children():
				if b is StaticBody3D:
					b.collision_layer = int(b.get_meta("couche")) if vu else 0
	elif e.has("dans") and creation.elements.has(int(e.dans)):
		var bat: Dictionary = creation.elements[int(e.dans)]
		var ici := coupe if coupe == 9 else coupe - creation.rang_etage(int(e.dans))
		var vu := coupe < 0 or float(e.get("y", 0.0)) < Creation.sol_de(bat, monde) + 3.0 * (ici + 1) - 0.25
		n.visible = vu
		for b in n.get_children():
			if b is StaticBody3D:
				b.collision_layer = int(b.get_meta("couche")) if vu else 0


## Regarder sous terre (les mines), ou revenir au jour. atelier : d'en haut, pour dessiner ; sinon on y marche.
func passer(p_sous: bool, atelier := true) -> void:
	sous = p_sous
	visuel.passer_sous_terre(sous)
	visuel.terrain.set("collision_layer", 0 if sous else 1)    # sous terre, le terrain n'arrête plus rien
	visuel.clair_dessous = sous and atelier
	visuel.vue_fp = sous and not atelier
	for k in _nappes:
		_nappes[k].visible = not sous
	mines.montrer(sous, atelier)
	for id in noeuds:
		_couper_un(id)


## Ce qui est peint ou creusé dans le sol, à ce point : une route, une rivière, une galerie. 0 : rien. `passe` : le chemin déjà
## choisi ; un second clic prend la galerie en dessous.
func sous_le_clic(p: Vector3, passe := 0) -> int:
	var q := Vector2(p.x, p.z)
	if sous:
		var ch := mines.chemin_en(q, p.y)
		return ch if ch != 0 and ch != passe else mines.en(q, p.y)
	var e := relief.eau_en(q)
	return e if e != 0 else voirie.route_en(q)


# ================================================================ viser
## Ce que rencontre un rayon : {id (0 : le sol), p, n}, ou {} (le ciel). sauf : numéros ignorés.
func viser(o: Vector3, dir: Vector3, sauf := [], couches := PLEIN | VISE, portee := 400.0) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(o, o + dir * portee, couches)
	var res := {}
	for essai in 24:
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if r.is_empty():
			break
		var id := int(r.collider.get_meta("id", 0))
		if id in sauf:
			q.exclude = q.exclude + [r.rid]
			continue
		res = {"id": id, "p": r.position, "n": r.normal}
		if res.n.dot(dir) > 0.0:
			res.n = -res.n
		break
	if sous and not res.is_empty():
		return res
	var s := sol(o, dir, portee)
	if s != Vector3.INF and (res.is_empty() or o.distance_to(s) < o.distance_to(res.p)):
		return {"id": 0, "p": s, "n": normale(s.x, s.z), "plan": sous}      # plan : sous terre, rien que de la roche à cet endroit
	return res


## Là où le rayon touche le terrain (ou l'eau), ou INF.
func sol(o: Vector3, dir: Vector3, portee := 400.0) -> Vector3:
	if sous:                                            # dans la roche : le plan où l'on dessine
		var d := (mines.y_travail - o.y) / dir.y if absf(dir.y) > 0.01 else -1.0
		return o + dir * d if d > 0.0 and d < portee * 2.0 else Vector3.INF
	var t := 0.0
	var avant := 0.0
	while t < portee:
		var p := o + dir * t
		var h := maxf(monde.hauteur(p.x, p.z), monde.niveau(p.x, p.z) - 0.05)
		if p.y <= h:
			for k in 12:
				var m := (avant + t) * 0.5
				var q := o + dir * m
				if q.y <= maxf(monde.hauteur(q.x, q.z), monde.niveau(q.x, q.z) - 0.05):
					t = m
				else:
					avant = m
			var r := o + dir * t
			return Vector3(r.x, monde.hauteur(r.x, r.z), r.z)
		avant = t
		t += clampf((p.y - h) * 0.5, 0.25, 12.0)
	return Vector3.INF


func normale(x: float, z: float) -> Vector3:
	if sous:
		return Vector3.UP
	return Vector3(monde.hauteur(x - 0.5, z) - monde.hauteur(x + 0.5, z), 1.0, monde.hauteur(x, z - 0.5) - monde.hauteur(x, z + 0.5)).normalized()


## L'arbre ou le rocher de la carte le plus proche du rayon (son numéro), ou -1.
func arbre_vise(o: Vector3, dir: Vector3) -> int:
	var fin := sol(o, dir)
	var portee := o.distance_to(fin) + 6.0 if fin != Vector3.INF else 200.0
	var pris := {}
	for e in creation.elements.values():
		if e.g == "coupe":
			pris[int(e.res)] = true
	var mieux := -1
	var note := INF
	for r in monde.ressources:
		if pris.has(int(r[0])) or (r.size() > 6 and int(r[6]) < 0):
			continue
		var p := Vector3(float(r[2]), 0.0, float(r[3]))
		if Vector2(p.x - o.x, p.z - o.z).length() > portee:
			continue
		p.y = monde.hauteur(p.x, p.z)
		var h := (6.0 if str(r[1]) in ["pin", "chene"] else 1.2) * float(r[5])
		var l := (1.5 if str(r[1]) in ["pin", "chene"] else 1.1) * float(r[5])
		var q := Geometry3D.get_closest_points_between_segments(o, o + dir * portee, p, p + Vector3.UP * h)
		var d := q[0].distance_to(q[1])
		if d < l and o.distance_to(q[0]) < note:
			note = o.distance_to(q[0])
			mieux = int(r[0])
	return mieux


# ================================================================ cadres de sélection
## [transformation, boîte] d'un élément.
func cadre(id: int) -> Array:
	var e: Dictionary = creation.elements[id]
	match str(e.g):
		"objet":
			var b := FormesCreation.boite(str(e.c), e.get("p", {}))
			var t := float(e.get("e", 1.0))
			return [Transform3D(base(e), Vector3(float(e.x), float(e.y), float(e.z))), AABB(b.position * t, b.size * t)]
		"relief":
			return [Transform3D(), AABB(Vector3(float(e.i) * 32.0, monde.hauteur(float(e.i) * 32.0 + 16.0, float(e.j) * 32.0 + 16.0), float(e.j) * 32.0), Vector3(32, 2, 32))]
		"entree":
			return [Transform3D(base(e), Vector3(float(e.x), mines.seuil(e), float(e.z))), AABB(Vector3(-2.6, 0, -1.6), Vector3(5.2, 3.8, 3.0))]
		"passage":
			return [Transform3D(base(e), Vector3(float(e.x), float(e.get("y", 0.0)) if e.get("mine", false) else monde.hauteur(float(e.x), float(e.z)), float(e.z))), AABB(Vector3(-float(e.get("larg", 6.0)) * 0.5 - 0.8, 0, -0.8), Vector3(float(e.get("larg", 6.0)) + 1.6, 2.8, 1.6))]
		"pnj":
			return [Transform3D(base(e), Vector3(float(e.x), float(e.y), float(e.z))), AABB(Vector3(-0.35, 0, -0.35), Vector3(0.7, 1.95, 0.7))]
		"batiment":
			var P := Creation.plan_de(e)
			return [Transform3D(base(e), Vector3(float(e.x), Creation.base_y(e, monde), float(e.z))), AABB(Vector3(-float(P.w), 0, -float(P.d)), Vector3(float(P.w) * 2.0, 3.0 * float(P.get("etages", 1)) + 1.5, float(P.d) * 2.0))]
	var p := FormesMurs.points(e)
	var b := AABB(Vector3(p[0].x, FormesMurs.sommet(e, monde, p[0]), p[0].y), Vector3.ZERO)
	for q in p:
		b = b.expand(Vector3(q.x, float(e.y) if e.has("y") else monde.hauteur(q.x, q.y), q.y)).expand(Vector3(q.x, FormesMurs.sommet(e, monde, q), q.y))
	return [Transform3D(), b]


func montrer_cadres(ids: Array) -> void:
	for c in _cadres:
		c.queue_free()
	_cadres.clear()
	for id in ids:
		if not creation.elements.has(id):
			continue
		var mi := MeshInstance3D.new()
		var im := ImmediateMesh.new()
		im.surface_begin(Mesh.PRIMITIVE_LINES)
		var e: Dictionary = creation.elements[id]
		if e.g == "relief":
			continue
		if e.g == "galerie":
			var L := Mines.ligne(e)
			var demi := Mines.champ(e, "larg") * 0.5
			for sg in ([0.0] if Mines.salle(e) else [-1.0, 1.0]):
				var avant := Vector3.INF
				for k in L[0].size():
					var t: Vector2 = (L[0][mini(k + 1, L[0].size() - 1)] - L[0][maxi(k - 1, 0)]).normalized()
					var v := Vector3(L[0][k].x - t.y * sg * demi, L[1][k] + 0.15, L[0][k].y + t.x * sg * demi)
					if avant != Vector3.INF:
						im.surface_add_vertex(avant)
						im.surface_add_vertex(v)
					avant = v
		elif e.g in ["route", "eau"]:                # les deux bords, sur le terrain
			var l := Routes.ligne(e)
			for sg in ([0.0] if Routes.plein(e) else [-1.0, 1.0]):
				var demi := (Eaux.larg(e) if e.g == "eau" else Routes.larg(e)) * 0.5
				var avant := Vector3.INF
				for k in l.size():
					var t := (l[mini(k + 1, l.size() - 1)] - l[maxi(k - 1, 0)]).normalized()
					var q: Vector2 = l[k] + Vector2(-t.y, t.x) * sg * demi
					var v := Vector3(q.x, Mines.sol_en(e, l[k]) + 0.15 if Routes.dessous(e) else maxf(monde.hauteur(q.x, q.y), monde.niveau(q.x, q.y)) + 0.12, q.y)
					if avant != Vector3.INF:
						im.surface_add_vertex(avant)
						im.surface_add_vertex(v)
					avant = v
		elif e.g == "mur":
			var p := FormesMurs.points(e)
			for s in FormesMurs.nb_cotes(e):
				var a := p[s]
				var b := p[(s + 1) % p.size()]
				for k in 8:
					for q: Vector2 in [a.lerp(b, k / 8.0), a.lerp(b, (k + 1) / 8.0)]:
						im.surface_add_vertex(Vector3(q.x, FormesMurs.sommet(e, monde, q) + 0.2, q.y))
		else:
			var c := cadre(id)
			var b: AABB = (c[1] as AABB).grow(0.03)
			for q in [[0, 1], [0, 2], [0, 4], [1, 3], [1, 5], [2, 3], [2, 6], [3, 7], [4, 5], [4, 6], [5, 7], [6, 7]]:
				im.surface_add_vertex(b.get_endpoint(q[0]))
				im.surface_add_vertex(b.get_endpoint(q[1]))
			mi.transform = c[0]
		im.surface_end()
		mi.mesh = im
		mi.material_override = _mat_cadre
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_cadres.append(mi)
