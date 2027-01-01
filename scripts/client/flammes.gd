class_name Flamme
extends Node3D
## Une flamme et sa lumière : torche en main, torche sur pied, lanterne, brasero, four, feu de camp. Toutes les flammes se voient.
##
## Lesquelles éclairent (Flamme.gerer) : celles dont la clarté touche l'écran, les plus proches d'abord, dans la limite du budget
## (MAX sur ordinateur, bien moins sur navigateur ou téléphone). S'il y en a trop, les flammes voisines se partagent une seule
## lumière, plus forte ; celles qui restent au-delà gardent un halo au sol (Halos). Sous 45 images par seconde, le budget baisse
## tout seul. Le moteur a ses propres limites, réglées dans project.godot (rendering/limits/opengl) : il faut les tenir ensemble.

const MAX := 40
const MAX_LEGER := 10                # navigateur, téléphone
const MIN := 8
const LOIN := 90.0
# en rendu avancé, les flammes les plus proches portent des ombres : leur lumière ne traverse plus les murs
const OMBRES := [0, 4, 9]
const LOIN_OMBRE := 26.0
const COUCHE := 1 << 18              # la lanterne ou le brasero qui la porte : ils ne font pas d'ombre à leur propre flamme

static var toutes: Array[Flamme] = []
static var _mat: Array = []

var force := 1.5
var ombre := true                   # faux : tenue à la main, celui qui la porte cacherait la moitié de la clarté
var s_entend := false               # feux et foyers : on les entend crépiter (Sons)
var portee := 8.0
var lumiere: OmniLight3D
var eclaire := true                 # faux : la deuxième bougie d'un même chandelier, déjà comptée dans la première
var pied := 1.6                     # sa hauteur au-dessus du sol : là où tombe son halo
var part := 1.0                     # combien de flammes voisines sa lumière remplace
var _gain := 0.0                    # monte et descend en douceur
var _voulu := false
var _q: MeshInstance3D
var _taille := 1.0
var _phase := randf() * 10.0


static func creer(p_portee := 8.0, taille := 1.0, avec_flamme := true) -> Flamme:
	var f := Flamme.new()
	f.portee = p_portee
	f._taille = taille
	f.lumiere = OmniLight3D.new()
	f.lumiere.light_color = Color(1.0, 0.66, 0.34)
	f.lumiere.omni_range = p_portee
	f.lumiere.omni_attenuation = 1.1
	f.lumiere.shadow_enabled = false
	f.lumiere.shadow_caster_mask = 0xFFFFFFFF & ~COUCHE
	f.lumiere.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	f.lumiere.shadow_bias = 0.06
	f.lumiere.light_size = 0.06
	f.lumiere.light_volumetric_fog_energy = 1.6
	f.lumiere.position.y = 0.25
	f.lumiere.visible = false
	f.add_child(f.lumiere)
	if avec_flamme:
		f._q = MeshInstance3D.new()
		f._q.mesh = _forme()
		f._q.scale = Vector3.ONE * taille
		f._q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.add_child(f._q)
	return f


## Deux langues de feu croisées, plus claires au cœur ; toujours visibles, même sans lumière du jour.
static func _forme() -> ArrayMesh:
	if not _mat.is_empty():
		return _mat[0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [[0.085, 0.34, Color("ff7a1e")], [0.055, 0.22, Color("ffd25a")]]:
		for k in 7:
			var a := TAU * k / 7.0
			var b := TAU * (k + 1) / 7.0
			var r: float = x[0]
			var bas := Vector3(0, -0.03, 0)
			var ventre := 0.10
			st.set_color(x[2])
			for v in [bas, Vector3(cos(b) * r, ventre, sin(b) * r), Vector3(cos(a) * r, ventre, sin(a) * r)]:
				st.add_vertex(v)
			st.set_color((x[2] as Color).lerp(Color("ffb038"), 0.4))
			for v in [Vector3(cos(a) * r, ventre, sin(a) * r), Vector3(cos(b) * r, ventre, sin(b) * r), Vector3(0, x[1], 0)]:
				st.add_vertex(v)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var am := st.commit()
	am.surface_set_material(0, m)
	_mat = [am]
	return am


## L'objet qui porte cette flamme n'en arrête pas la lumière.
static func sur(n: Node) -> void:
	for m in n.get_children():
		if m is MeshInstance3D:
			m.layers = COUCHE


func _enter_tree() -> void:
	toutes.append(self)


func _exit_tree() -> void:
	toutes.erase(self)


static var _t := 0.0
static var budget := -1              # combien éclairent en même temps ; -1 : pas encore choisi
static var allumees := 0             # combien éclairent maintenant (affiché avec F3)
static var sous_terre := false       # dans une grotte, les yeux s'habituent : les flammes portent plus loin


static func budget_max() -> int:
	return MAX_LEGER if OS.has_feature("web") or OS.has_feature("mobile") else MAX


## Une fois par image : la flamme danse. Dix fois par seconde : on choisit celles qui éclairent.
static func gerer(oeil: Vector3, jour: float, delta: float, cam: Camera3D = null) -> void:
	if budget < 0:
		budget = budget_max()
	_t -= delta
	if _t <= 0.0:
		_t = 0.1
		_choisir(oeil, cam)
		_mesurer(0.1)
	var t := Time.get_ticks_msec() / 1000.0
	for f in toutes:
		if f._gain <= 0.0 and not f._voulu:
			continue
		f._gain = move_toward(f._gain, 1.0 if f._voulu else 0.0, delta * 5.0)
		f.lumiere.visible = f._gain > 0.0
		if not f.lumiere.visible:
			continue
		var v := sin(t * 11.0 + f._phase) * 0.10 + sin(t * 27.0 + f._phase * 3.0) * 0.07
		f.lumiere.light_energy = (f.force + v) * (2.6 if sous_terre else lerpf(1.7, 0.75, jour)) * f._gain * minf(2.2, 1.0 + 0.3 * (f.part - 1.0))
		f.lumiere.omni_range = f.portee * (1.9 if sous_terre else 1.0) * minf(1.3, 1.0 + 0.06 * (f.part - 1.0))
		if f._q:
			f._q.scale = Vector3(1.0 - v * 0.6, 1.0 + v * 1.4, 1.0 - v * 0.6) * f._taille
			f._q.rotation.y = t * 1.7 + f._phase


static func _choisir(oeil: Vector3, cam: Camera3D) -> void:
	var plans: Array = cam.get_frustum() if cam and cam.is_inside_tree() else []
	var pres := []                                       # [distance², flamme, place]
	for f in toutes:
		f.part = 1.0
		if not f.eclaire or not f.is_visible_in_tree():
			f._voulu = false
			if not f.is_visible_in_tree():
				f._gain = 0.0                            # éteinte pour de bon : pas de fondu
				f.lumiere.visible = false
			continue
		var p: Vector3 = f.global_position
		var d := p.distance_squared_to(oeil)
		var vue := d < LOIN * LOIN
		var r: float = f.portee * (1.9 if sous_terre else 1.0)
		if vue and d > r * r:
			for k in plans.size():
				if k != 1 and (plans[k] as Plane).distance_to(p) > r:      # sa clarté est tout entière hors de l'écran (1 : le plan du fond)
					vue = false
					break
		if vue:
			pres.append([d, f, p])
		else:
			f._voulu = false
	pres.sort_custom(func(a, b): return a[0] < b[0])
	# trop de flammes : les voisines se regroupent, d'abord les plus serrées
	var prises := pres
	for rayon in [0.0, 1.2, 2.2, 3.5]:
		if rayon > 0.0:
			prises = []
			for x in pres:
				var avec: Variant = null
				for y in prises:
					if (y[2] as Vector3).distance_squared_to(x[2]) < rayon * rayon:
						avec = y
						break
				if avec == null:
					prises.append(x)
					x[1].part = 1.0
				else:
					avec[1].part += 1.0
		if prises.size() <= budget:
			break
	allumees = mini(prises.size(), budget)
	var avec_ombre: int = OMBRES[Rendu.niveau] if Rendu.avance() and Rendu.niveau >= 0 else 0
	for x in pres:
		x[1]._voulu = false
	var portent := {}
	for k in allumees:
		var f: Flamme = prises[k][1]
		f._voulu = true
		if avec_ombre > 0 and f.ombre and prises[k][0] < LOIN_OMBRE * LOIN_OMBRE:
			avec_ombre -= 1
			portent[f] = true
		if prises[k][0] > LOIN * LOIN * 0.5 or f._gain > 0.0:
			continue
		if not f.has_meta("vue"):                          # la première fois qu'on la voit : elle est déjà allumée
			f.set_meta("vue", true)
			f._gain = 1.0
	for x in pres:
		if x[1].lumiere.shadow_enabled != portent.has(x[1]):
			x[1].lumiere.shadow_enabled = portent.has(x[1])
	Halos.montrer(prises.slice(allumees) if prises.size() > allumees else [], cam)


# ---------------------------------------------------------------- budget selon la machine
static var _lent := 0.0
static var _bon := 0.0
static var _essai := {}              # {avant: images par seconde, budget} : on vient de baisser, est-ce que ça aide ?
static var _repos := 0.0


## Sous 45 images par seconde avec beaucoup de lumières, on en allume moins ; si cela n'aide pas, on les remet et on n'y touche plus.
static func _mesurer(dt: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var ips := Engine.get_frames_per_second()
	_repos = maxf(0.0, _repos - dt)
	if _repos > 0.0 or ips < 1.0:
		return
	if not _essai.is_empty():
		if ips < float(_essai.avant) * 1.06:
			budget = _essai.budget                        # le frein est ailleurs
			_repos = 90.0
		else:
			_repos = 2.0
		_essai = {}
		return
	_lent = _lent + dt if ips < 45.0 and allumees > MIN + 2 else 0.0
	_bon = _bon + dt if ips > 57.0 and budget < budget_max() and allumees >= budget else 0.0
	if _lent > 2.0:
		_essai = {"avant": ips, "budget": budget}
		budget = maxi(MIN, mini(budget, allumees) - 8)
		_lent = 0.0
		_repos = 1.5
	elif _bon > 10.0:
		budget = mini(budget_max(), budget + 4)
		_bon = 0.0


## Lanternes de la capitale : autour de la place et le long de la rue, là où aucun bâtiment ne gêne.
static func lanternes_ville(monde: Monde) -> Array:
	var c := Capitale.centre()
	var P: Dictionary = Donnees.capitale.porte
	var pe := Vector2(float(P.interieur[0]), float(P.interieur[1]))
	var murs := Capitale.batiments_ville(monde)
	var res := []
	var essais := []
	if Donnees.capitale.has("voies"):
		# une lanterne tous les 13 m, d'un côté puis de l'autre de chaque rue ; et autour de la place
		for q in Donnees.capitale.place:
			var p := Vector2(float(q[0]), float(q[1]))
			essais.append(p + (c - p).normalized() * 0.9)
		for v in Donnees.capitale.voies:
			var fait := 4.0
			var sg := 1.0
			for k in v.points.size() - 1:
				var a := Vector2(float(v.points[k][0]), float(v.points[k][1]))
				var b := Vector2(float(v.points[k + 1][0]), float(v.points[k + 1][1]))
				var t := (b - a).normalized()
				while fait < a.distance_to(b):
					essais.append(a + t * fait + Vector2(-t.y, t.x) * sg * (float(v.largeur) * 0.5 - 0.25))
					sg = -sg
					fait += 13.0
				fait -= a.distance_to(b)
		for p in essais:
			if Capitale.dedans(p) and p.distance_to(c) < float(Donnees.capitale.rayon) - 6.0 and not murs.any(func(b): return Batiments.distance(b, p.x, p.y) < 0.4) and not res.any(func(q): return q.distance_to(p) < 7.0):
				res.append(p)
		return res
	for k in 10:
		essais.append(c + Vector2.from_angle(TAU * (k + 0.5) / 10.0) * 14.2)
	var rue := (pe - c).normalized()
	var cote := Vector2(-rue.y, rue.x)
	var d := 20.0
	while d < c.distance_to(pe):
		for sg in [-1.0, 1.0]:
			essais.append(c + rue * d + cote * 3.2 * sg)
		d += 8.0
	for r in Donnees.capitale.rues:
		essais.append(Vector2(float(r[0]), float(r[1])) + (Vector2(float(r[0]), float(r[1])) - c).normalized() * 1.6)
	for p in essais:
		if murs.any(func(b): return Batiments.distance(b, p.x, p.y) < 0.7) or res.any(func(q): return q.distance_to(p) < 5.0):
			continue
		res.append(p)
	return res
