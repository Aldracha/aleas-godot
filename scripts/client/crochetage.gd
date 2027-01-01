class_name EcranCrochetage
extends CanvasLayer
## L'écran de crochetage (1er janvier) : la serrure ouverte en coupe, en 3D. On ne voit que le bas des chevilles ; la bonne hauteur ne
## se voit pas, elle s'entend. La souris mène le crochet, le clic gauche tire sur le pêne. Le calcul (Serrures.pas) tourne ici
## sans délai ; les mêmes gestes partent au serveur, qui refait le calcul et décide. Doc : docs/crochetage.md

signal ferme

const ECART := 0.34                  # d'une cheville à l'autre (m de la maquette)
const HAUT := 0.60                   # hauteur de la gorge où passe le crochet
const SONS := {"touche": "serr_touche", "touche_dure": "serr_dure", "declic": "serr_declic", "faux": "serr_faux", "trop_haut": "serr_haut", "relache": "serr_relache",
	"retombe": "serr_dure", "tombe": "serr_touche", "bute": "serr_bute", "plie": "serr_plie", "casse": "serr_casse", "ouverte": "serr_ouvre", "tend": "serr_plie"}
const DB := {"touche": -7.0, "tombe": -13.0, "tend": -16.0, "touche_dure": -2.0, "bute": -6.0}

var etat: EtatClient
var L := {}
var E := {}
var ev_ := {}
var indice := 0.25
var couvre := 1.0
var main_x := -0.9
var main_y := 0.0
var cran := 2
var tenue := false                   # Espace : la tension reste sans garder le clic
var robot: Variant = null            # essais et captures : un RobotCrocheteur joue à sa place

var _acc := 0.0
var _paquet := PackedByteArray()
var _fini := false
var _attend := 0.0
var _rayon := 0.0                    # jusqu'où l'on entend en ce moment (m)
var _pire := 0.0
var _monde: SubViewport
var _pieces := []                    # [nœud de la cheville, matériau du bout]
var _pene: Node3D
var _tendeur: Node3D
var _crochet: MeshInstance3D
var _m_crochet: StandardMaterial3D
var _bougie: OmniLight3D
var _cam: Camera3D
var _secousse := 0.0
var _jauge: Control
var _texte: Label
var _titre: Label
var _aide: Label
var _t := 0.0
var _x0 := 0.0
var _souris_avant := Input.MOUSE_MODE_VISIBLE


func ouvrir(p_etat: EtatClient, ev: Dictionary) -> void:
	etat = p_etat
	ev_ = ev
	layer = 20
	L = Serrures.creer(int(ev.graine), int(ev.n), ev.m, ev.outil)
	E = Serrures.depart(L)
	indice = float(ev.m.indice)
	couvre = float(ev.get("couvre", 1.0))
	_x0 = -(int(L.k) - 1) * ECART * 0.5
	_construire()
	_souris_avant = Input.mouse_mode
	if robot == null and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _exit_tree() -> void:
	if robot == null and DisplayServer.get_name() != "headless":
		Input.mouse_mode = _souris_avant


# ================================================================ la main
func _input(e: InputEvent) -> void:
	if _fini:
		if (e is InputEventKey or e is InputEventMouseButton) and e.pressed and _attend > 0.5:
			get_viewport().set_input_as_handled()
			_fermer()
		return
	if e is InputEventMouseMotion:
		main_x = clampf(main_x + e.relative.x / 120.0, -1.0, float(L.k) - 0.5)
		main_y = clampf(main_y - e.relative.y / 330.0, 0.0, 1.0)
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseButton:
		if e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			cran = mini(5, cran + 1)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cran = maxi(1, cran - 1)
		get_viewport().set_input_as_handled()
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_ESCAPE:
				Reseau.action_ext("crocheter_fin", [])
				_fermer()
			KEY_SPACE:
				tenue = not tenue
			KEY_E, KEY_UP:
				cran = mini(5, cran + 1)
			KEY_Q, KEY_A, KEY_DOWN:
				cran = maxi(1, cran - 1)
			_:
				return
		get_viewport().set_input_as_handled()


## De 0 (on ne tire pas) à 5. Clic droit : on relâche juste un peu.
func tension() -> int:
	if not tenue and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return 0
	return 1 if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) else cran


func _process(delta: float) -> void:
	_t += delta
	if not _fini:
		_acc = minf(_acc + delta, 0.25)
		while _acc >= 1.0 / Serrures.TPS and not _fini:
			_acc -= 1.0 / Serrures.TPS
			_un_pas()
	else:
		_attend += delta
		if _attend > 4.0:
			_fermer()
	_rayon = maxf(0.0, _rayon - delta * maxf(1.2, _rayon * 1.4))
	_montrer(delta)


func _un_pas() -> void:
	var g := [main_x, main_y, tension()]
	if robot:
		g = robot.jouer()
		cran = maxi(1, int(g[2]))
	var b := Serrures.coder(g[0], g[1], g[2])        # exactement ce que lira le serveur
	g = Serrures.decoder(b, 0)
	_paquet.append_array(b)
	var faits := Serrures.pas(L, E, g[0], g[1], g[2])
	if robot:
		robot.E = E
		robot.entendre(faits)
	for e in faits:
		_arrive(e)
	if _paquet.size() >= 4 * 4 or E.fini != "":
		if etat:
			Reseau.gestes(_paquet)
		_paquet = PackedByteArray()
	if E.fini != "":
		_fini = true
		_attend = 0.0
		_dire("La serrure cède." if E.fini == "ouverte" else "Le crochet a cassé net.", Color("9fd08a") if E.fini == "ouverte" else Color("e08a6a"))


func _arrive(e: Array) -> void:
	var nom := str(e[0])
	var r := float(e[2]) * couvre
	if r > _rayon:
		_rayon = r
	_pire = maxf(_pire, r)
	if SONS.has(nom):
		Sons.jouer(SONS[nom], null, float(DB.get(nom, 0.0)))
	match nom:
		"declic":
			_secousse = 0.5
			if int(E.prises) < int(L.k):
				_dire(["Clic.", "Le pêne a bougé.", "Une de plus."][int(E.prises) % 3], Color("e8d9a8"))
		"faux":
			_secousse = 0.3
			_dire("Un déclic… mat.", Color("c9bda0"))
		"trop_haut":
			_secousse = 1.0
			_dire("Trop haut : elle s'est coincée. Relâche un peu (clic droit).", Color("e0a06a"))
		"plie":
			_dire("Le crochet plie…", Color("e0a06a"))
		"relache":
			_dire("Tout est retombé.", Color("c9bda0"))
		"casse", "ouverte":
			_secousse = 1.4


## Le serveur a tranché.
func verdict(ev: Dictionary) -> void:
	_fini = true
	_attend = 0.0
	var ok: bool = ev.get("ok", false)
	if str(ev.get("texte", "")) == "":
		_fermer()
		return
	_dire(str(ev.texte), Color("9fd08a") if ok else Color("e08a6a"))


func _fermer() -> void:
	if is_queued_for_deletion():
		return
	ferme.emit()
	queue_free()


func _dire(t: String, c := Color.WHITE) -> void:
	_texte.text = t
	_texte.add_theme_color_override("font_color", c)
	_texte.modulate.a = 1.0


# ================================================================ l'image
func _montrer(delta: float) -> void:
	var k := 1.0 - exp(-delta * 30.0)
	for i in _pieces.size():
		var n: Node3D = _pieces[i][0]
		var y := (Serrures.REPOS + float(E.h[i]) * (1.0 - Serrures.REPOS)) * HAUT
		n.position.y = lerpf(n.position.y, y, k)
		var m: StandardMaterial3D = _pieces[i][1]
		var lueur := Serrures.proche(L, E) * indice * indice if i == int(E.touche) else 0.0
		if i == int(E.touche) and i == Serrures.coincee(L, E):
			lueur += 0.10 * indice
			n.position.x = _x0 + i * ECART + sin(_t * 70.0) * 0.0025 * (0.3 + indice)
		else:
			n.position.x = _x0 + i * ECART
		m.emission_energy_multiplier = lerpf(m.emission_energy_multiplier, lueur, k)
	var avance := float(E.prises) / float(L.k)
	var tire := 0.012 * int(E.t) if int(E.t) > 0 else 0.0
	_pene.position.x = lerpf(_pene.position.x, avance * 0.16 + tire * 0.5 + (0.5 if E.fini == "ouverte" else 0.0), 1.0 - exp(-delta * (18.0 if E.fini == "" else 7.0)))
	_tendeur.rotation.z = lerpf(_tendeur.rotation.z, -0.05 * int(E.t), k)
	_crochet.mesh = _forme_crochet()
	_secousse = maxf(0.0, _secousse - delta * 4.0)
	_cam.h_offset = sin(_t * 61.0) * 0.006 * _secousse
	_cam.v_offset = sin(_t * 47.0) * 0.006 * _secousse
	var nuit := float(ev_.get("sombre", 0.0))
	_bougie.light_energy = (1.7 if nuit < 0.5 else 0.45) * (1.0 + 0.10 * sin(_t * 9.0) + 0.07 * sin(_t * 23.0))
	if _texte.modulate.a > 0.0 and not _fini:
		_texte.modulate.a = maxf(0.0, _texte.modulate.a - delta * 0.35)
	_jauge.queue_redraw()


## Le crochet, retracé à chaque image : la tige, qui plie quand on force, et son bec.
func _forme_crochet() -> Mesh:
	if E.fini == "casse":
		return null if _attend > 0.06 else _crochet.mesh
	var bx := _x0 + float(E.x) * ECART
	var by := float(E.y) * HAUT
	var pli := clampf(float(E.force) / maxf(0.1, float(L.solide)), 0.0, 1.6)
	var entree := _x0 + (int(L.k) - 0.5) * ECART + 0.30
	var bas := 0.015 + by * 0.10 - pli * 0.02
	var pts: Array[Vector3] = [Vector3(entree + 0.95, 0.02 + by * 0.05 + pli * 0.11, 0.10), Vector3(entree + 0.5, 0.02 + by * 0.06 + pli * 0.06, 0.06), Vector3(entree, 0.02 + by * 0.08, 0.02)]
	var long := entree - bx
	for z in [0.66, 0.33]:
		pts.append(Vector3(bx + long * z, lerpf(bas, pts[2].y, z) - pli * 0.05 * sin(z * PI), 0.0))
	pts.append(Vector3(bx + 0.075, bas, 0.0))
	pts.append(Vector3(bx + 0.02, lerpf(bas, by, 0.35), 0.0))
	pts.append(Vector3(bx, by - 0.006, 0.0))
	var ray := [0.030, 0.026, 0.015, 0.014, 0.014, 0.014, 0.012, 0.008]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const C := 8
	for i in pts.size():
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var a := d.cross(Vector3.BACK).normalized()
		var b := d.cross(a).normalized()
		for c in C:
			var w := TAU * c / C
			var n := a * cos(w) + b * sin(w)
			st.set_normal(n)
			st.set_uv(Vector2(float(c) / C, i))
			st.add_vertex(pts[i] + n * float(ray[i]))
	for i in pts.size() - 1:
		for c in C:
			var p := i * C + c
			var q := i * C + (c + 1) % C
			for v in [p, p + C, q, q, p + C, q + C]:
				st.add_index(v)
	st.set_material(_m_crochet)
	return st.commit()


func _construire() -> void:
	var fond := ColorRect.new()
	fond.color = Color(0.02, 0.018, 0.015, 0.78)
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	fond.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fond)
	var cadre := SubViewportContainer.new()
	cadre.stretch = true
	cadre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadre.anchor_left = 0.08
	cadre.anchor_right = 0.92
	cadre.anchor_top = 0.10
	cadre.anchor_bottom = 0.80
	add_child(cadre)
	_monde = SubViewport.new()
	_monde.own_world_3d = true
	_monde.transparent_bg = true
	_monde.msaa_3d = Viewport.MSAA_4X
	_monde.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	cadre.add_child(_monde)
	_serrure()
	_titre = _etiquette(22, Color("e8d9b8"))
	_titre.text = "%s   ·   %s" % [Serrures.niveau(int(ev_.n)).nom, str(ev_.get("titre", ""))]
	_titre.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_titre.offset_top = 18
	_texte = _etiquette(24, Color.WHITE)
	_texte.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_texte.offset_top = 56
	_aide = _etiquette(14, Color(1, 1, 1, 0.62))
	_aide.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_aide.offset_top = -34
	_aide.text = "Clic gauche tenu (ou Espace) : tirer sur le pêne   ·   Souris : mener et lever le crochet   ·   Molette : tirer plus ou moins   ·   Clic droit : relâcher un peu   ·   Échap : renoncer"
	_jauge = Control.new()
	_jauge.anchor_left = 0.08
	_jauge.anchor_right = 0.92
	_jauge.anchor_top = 0.81
	_jauge.anchor_bottom = 0.94
	_jauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_jauge.draw.connect(_dessiner_jauge)
	add_child(_jauge)
	_dire("Tire sur le pêne, puis cherche la cheville qui résiste." if int(ev_.n) < 2 else "", Color("e8d9a8"))


func _etiquette(taille: int, c: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


## En bas : la tension, l'état du crochet, et jusqu'où l'on entend.
func _dessiner_jauge() -> void:
	var f := ThemeDB.fallback_font
	var w := _jauge.size.x
	var y := 26.0
	var c := Color(1, 1, 1, 0.75)
	_jauge.draw_string(f, Vector2(0, y - 10), "Tension", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c)
	for i in 5:
		var r := Rect2(i * 26.0, y, 20, 10 + i * 3.0)
		r.position.y = y + 22.0 - r.size.y
		_jauge.draw_rect(r, Color("d8b46a") if i < int(E.t) else (Color(0.85, 0.7, 0.4, 0.35) if i < cran else Color(1, 1, 1, 0.12)))
	var x1 := w * 0.5 - 100.0
	_jauge.draw_string(f, Vector2(x1, y - 10), "Crochet", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c)
	var use := clampf(float(E.fatigue), 0.0, 1.0)
	_jauge.draw_rect(Rect2(x1, y + 4, 200, 12), Color(1, 1, 1, 0.12))
	_jauge.draw_rect(Rect2(x1, y + 4, 200 * (1.0 - use), 12), Color("8fb3a0").lerp(Color("d0583a"), use))
	# le bruit : une échelle en mètres
	var x2 := w - 300.0
	var fort := _rayon
	_jauge.draw_string(f, Vector2(x2, y - 10), ("On t'entend à %d m" % ceili(fort) if fort > 0.6 else "Silence") if not ev_.get("etude", false) else ("On t'entendrait à %d m" % ceili(fort) if fort > 0.6 else "Silence"), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, c)
	_jauge.draw_rect(Rect2(x2, y + 4, 300, 12), Color(1, 1, 1, 0.12))
	_jauge.draw_rect(Rect2(x2, y + 4, 300 * clampf(fort / 12.0, 0.0, 1.0), 12), Color("7fa87a").lerp(Color("d0583a"), clampf((fort - 2.0) / 5.0, 0.0, 1.0)))
	for m in [3, 6, 9]:
		_jauge.draw_line(Vector2(x2 + 25.0 * m, y + 2), Vector2(x2 + 25.0 * m, y + 18), Color(0, 0, 0, 0.6), 2.0)
		_jauge.draw_string(f, Vector2(x2 + 25.0 * m - 8, y + 32), "%d m" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.45))
	var px := x2 + 300 * clampf(_pire / 12.0, 0.0, 1.0)
	_jauge.draw_line(Vector2(px, y + 1), Vector2(px, y + 19), Color(1, 1, 1, 0.7), 2.0)


# ================================================================ la maquette
static var _bois: StandardMaterial3D
static var _fer: StandardMaterial3D


static func _bruit(freq: float, graine: int, ramp: Gradient, normal := false, etire := Vector2i(512, 512)) -> NoiseTexture2D:
	var b := FastNoiseLite.new()
	b.seed = graine
	b.frequency = freq
	b.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = etire.x
	t.height = etire.y
	t.seamless = true
	t.noise = b
	t.generate_mipmaps = true
	if normal:
		t.as_normal_map = true
		t.bump_strength = 5.0
	elif ramp:
		t.color_ramp = ramp
	return t


static func _rampe(a: Color, b: Color, c: Color) -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([a, b, c])
	return g


## Le bois : un grain très étiré, en longueur. Le fer : martelé, sombre, avec un peu de rouille.
static func bois() -> StandardMaterial3D:
	if _bois == null:
		_bois = StandardMaterial3D.new()
		_bois.albedo_texture = _bruit(0.035, 3, _rampe(Color("2c2018"), Color("5b432f"), Color("7d6248")))
		_bois.normal_enabled = true
		_bois.normal_texture = _bruit(0.05, 3, null, true)
		_bois.normal_scale = 0.6
		_bois.roughness = 0.78
		_bois.uv1_triplanar = true
		_bois.uv1_scale = Vector3(0.28, 2.6, 2.6)
	return _bois


static func fer() -> StandardMaterial3D:
	if _fer == null:
		_fer = StandardMaterial3D.new()
		_fer.albedo_texture = _bruit(0.02, 8, _rampe(Color("3a2c22"), Color("55524e"), Color("7c7a76")))
		_fer.metallic = 0.85
		_fer.roughness = 0.5
		_fer.roughness_texture = _bruit(0.03, 5, _rampe(Color(0.35, 0.35, 0.35), Color(0.55, 0.55, 0.55), Color(0.9, 0.9, 0.9)))
		_fer.normal_enabled = true
		_fer.normal_texture = _bruit(0.045, 9, null, true)
		_fer.normal_scale = 0.45
		_fer.uv1_triplanar = true
		_fer.uv1_scale = Vector3.ONE * 0.9
	return _fer


static func _metal(c: Color, rug := 0.35) -> StandardMaterial3D:
	var m := fer().duplicate() as StandardMaterial3D
	m.albedo_texture = null
	m.albedo_color = c
	m.roughness_texture = null
	m.roughness = rug
	m.metallic = 0.9
	m.normal_scale = 0.2
	return m


func _boite(taille: Vector3, ou: Vector3, m: Material, pere: Node = null) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = taille
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = ou
	(pere if pere else _monde).add_child(mi)
	return mi


func _rond(r: float, h: float, ou: Vector3, m: Material, pere: Node = null, rx := 0.0, haut_r := -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if haut_r < 0.0 else haut_r
	c.height = h
	c.radial_segments = 20
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = m
	mi.position = ou
	mi.rotation.x = rx
	(pere if pere else _monde).add_child(mi)
	return mi


func _clou(ou: Vector3, m: Material, r := 0.028) -> void:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 1.2
	s.radial_segments = 14
	s.rings = 6
	var mi := MeshInstance3D.new()
	mi.mesh = s
	mi.material_override = m
	mi.position = ou
	_monde.add_child(mi)


func _serrure() -> void:
	var n := int(ev_.n)
	var k := int(L.k)
	var corps: Material = bois() if n <= 2 else fer()
	var garni: Material = fer() if n <= 2 else (_metal(Color("8a6a3a"), 0.4) if n == 3 else (_metal(Color("a07a3c"), 0.3) if n == 4 else _metal(Color("c9a24a"), 0.22)))
	var cheville: Material = bois() if n <= 1 else (fer() if n <= 3 else _metal(Color("a98a50"), 0.35))
	var large := k * ECART + 0.22
	var x := 0.0
	# le fond de la gorge, puis la façade autour
	var ombre := StandardMaterial3D.new()
	ombre.albedo_color = Color("14100c")
	ombre.roughness = 1.0
	_boite(Vector3(large + 0.3, HAUT + 0.5, 0.04), Vector3(x, HAUT * 0.5, -0.22), ombre)
	_boite(Vector3(large + 0.5, 0.62, 0.34), Vector3(x, HAUT + 0.31, -0.06), corps)
	_boite(Vector3(large + 0.5, 0.34, 0.34), Vector3(x, -0.31, -0.06), corps)
	_boite(Vector3(0.25, HAUT + 0.3, 0.34), Vector3(-large * 0.5 - 0.125, HAUT * 0.5, -0.06), corps)
	# à droite, l'entrée de la clé : un passage bas
	_boite(Vector3(0.25, HAUT - 0.16, 0.34), Vector3(large * 0.5 + 0.125, HAUT * 0.5 + 0.10, -0.06), corps)
	if n > 1:
		for z in [-1.0, 1.0]:                              # ferrures
			_boite(Vector3(0.11, 1.62, 0.03), Vector3(z * (large * 0.5 + 0.135), HAUT * 0.5 - 0.02 if z < 0.0 else HAUT * 0.5 + 0.02, 0.12), garni) if z < 0.0 else _boite(Vector3(0.11, 1.0, 0.03), Vector3(large * 0.5 + 0.135, HAUT + 0.12, 0.12), garni)
		_boite(Vector3(large + 0.5, 0.07, 0.03), Vector3(x, HAUT + 0.56, 0.12), garni)
		_boite(Vector3(large + 0.5, 0.05, 0.03), Vector3(x, HAUT + 0.03, 0.12), garni)
	for z in [-1.0, 1.0]:
		for h in [HAUT + 0.5, HAUT + 0.12] + ([-0.25] if z < 0.0 else []):
			_clou(Vector3(z * (large * 0.5 + 0.135), h, 0.14), garni)
	if n >= 3:
		for i in k + 1:
			_clou(Vector3(_x0 + (i - 0.5) * ECART, HAUT + 0.56, 0.14), garni, 0.020)
	if n >= 4:                                               # un cartouche, une rosace
		_boite(Vector3(0.9, 0.26, 0.02), Vector3(x, HAUT + 0.30, 0.118), garni)
		for i in 9:
			var a := TAU * i / 9.0
			_clou(Vector3(x + cos(a) * 0.075, HAUT + 0.30 + sin(a) * 0.075, 0.13), _metal(Color("6a1f22") if n == 5 else Color("d6b46a"), 0.15), 0.022)
		for z in [-1.0, 1.0]:
			for i in 4:
				_clou(Vector3(x + z * (0.16 + i * 0.075), HAUT + 0.30, 0.13), garni, 0.016)
	# les chevilles : on n'en voit que le bas
	for i in k:
		var p := Node3D.new()
		p.position = Vector3(_x0 + i * ECART, Serrures.REPOS * HAUT, -0.03)
		_monde.add_child(p)
		var m := cheville.duplicate() as StandardMaterial3D
		m.emission_enabled = true
		m.emission = Color("ffcf7a")
		m.emission_energy_multiplier = 0.0
		var ressort: bool = L.genres[i] == "ressort"
		_rond(0.062 if L.genres[i] != "lourde" else 0.080, 0.60, Vector3(0, 0.36, 0), cheville, p)
		_rond(0.030, 0.06, Vector3(0, 0.03, 0), m, p, 0.0, 0.062 if L.genres[i] != "lourde" else 0.080)
		if ressort:
			for q in 7:
				var t := TorusMesh.new()
				t.inner_radius = 0.062
				t.outer_radius = 0.082
				t.rings = 16
				t.ring_segments = 6
				var mt := MeshInstance3D.new()
				mt.mesh = t
				mt.material_override = fer()
				mt.position = Vector3(0, 0.22 + q * 0.05, 0)
				p.add_child(mt)
		_pieces.append([p, m])
	# le pêne, qui entre dans sa gâche à gauche ; il recule à chaque cheville gagnée
	_pene = Node3D.new()
	_monde.add_child(_pene)
	_boite(Vector3(large + 0.9, 0.13, 0.05), Vector3(-0.28, -0.30, 0.13), _metal(Color("8d8f92"), 0.3) if n >= 2 else bois(), _pene)
	_boite(Vector3(0.10, 0.52, 0.30), Vector3(-large * 0.5 - 0.72, -0.30, 0.02), corps)
	_boite(Vector3(0.02, 0.17, 0.10), Vector3(-large * 0.5 - 0.66, -0.30, 0.12), ombre)
	# le tendeur, à droite
	_tendeur = Node3D.new()
	_tendeur.position = Vector3(large * 0.5 - 0.02, -0.20, 0.17)
	_monde.add_child(_tendeur)
	_boite(Vector3(0.9, 0.035, 0.03), Vector3(0.45, 0, 0), _metal(Color("6b6e72"), 0.35), _tendeur)
	_boite(Vector3(0.035, 0.10, 0.03), Vector3(0, -0.04, 0), _metal(Color("6b6e72"), 0.35), _tendeur)
	_m_crochet = {"Item_Out_CrochetBois": _metal(Color("7a5a38"), 0.7)}.get(str(ev_.get("objet", "")), _metal(Color("b9bcc2"), 0.22))
	if str(ev_.get("objet", "")) == "Item_Out_CrochetBois":
		_m_crochet.metallic = 0.0
	_crochet = MeshInstance3D.new()
	_monde.add_child(_crochet)
	# la lumière : une flamme à gauche, un peu de jour froid
	_bougie = OmniLight3D.new()
	_bougie.position = Vector3(-1.1, 1.5, 1.5)
	_bougie.light_color = Color("ffd6a0")
	_bougie.omni_range = 6.0
	_bougie.shadow_enabled = true
	_monde.add_child(_bougie)
	var froid := DirectionalLight3D.new()
	froid.rotation = Vector3(-0.7, 0.9, 0)
	froid.light_color = Color("a8c0e0")
	froid.light_energy = 0.55 if float(ev_.get("sombre", 0.0)) < 0.5 else 0.10
	_monde.add_child(froid)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8a93a8")
	env.ambient_light_energy = 0.30 if float(ev_.get("sombre", 0.0)) < 0.5 else 0.06
	var ciel := Sky.new()
	var cm := ProceduralSkyMaterial.new()
	cm.sky_top_color = Color("2a2620")
	cm.sky_horizon_color = Color("b98a52")
	cm.ground_bottom_color = Color("17130f")
	cm.ground_horizon_color = Color("5a4530")
	ciel.sky_material = cm
	env.sky = ciel
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_monde.add_child(we)
	_cam = Camera3D.new()
	_cam.fov = 30.0
	_cam.position = Vector3(-0.08, 0.62, maxf(3.6, (large + 1.9) * 1.06))
	_cam.rotation.x = -0.06
	_monde.add_child(_cam)
	_cam.current = true
