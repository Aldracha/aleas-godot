extends Node3D
## Images de l'atelier de couture, sans lancer le jeu : des personnages habillés sur mesure, côte à côte.
##   godot res://outils/vitrine/couture.tscn -- --modeles 0,2,3 --sexe f --yaw 20 --dist 3.2 --vise 1.0 --sortie /tmp/c.png
## --modeles : numéros de « modeles » (p32_couture.json), « 3+6 » pour un haut et un bas ; --patron fichier.json ; --pose T (bras écartés)
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var lire := func(cle: String, d: String) -> String: return a[a.find(cle) + 1] if a.has(cle) else d
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("8d939b")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("cdd6e4")
	e.ambient_light_energy = 0.42
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = e
	add_child(env)
	for l in [[Vector3(-0.8, 0.6, 0), 0.95, true], [Vector3(-0.3, -2.3, 0), 0.35, false]]:
		var s := DirectionalLight3D.new()
		s.rotation = l[0]
		s.light_energy = l[1]
		s.shadow_enabled = l[2]
		s.directional_shadow_max_distance = 12.0
		add_child(s)
	var sol := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(60, 60)
	sol.mesh = pl
	var ms := StandardMaterial3D.new()
	ms.albedo_color = Color("77706a")
	sol.material_override = ms
	add_child(sol)
	CorpsAleas.asynchrone = false
	var liste := str(lire.call("--modeles", "0")).split(",")
	var galerie := []                                    # --galerie fichier.json : [[patron, patron]…], un personnage chacun
	if a.has("--galerie"):
		galerie = JSON.parse_string(FileAccess.get_file_as_string(lire.call("--galerie", "")))
		liste = PackedStringArray(range(galerie.size()).map(func(_k): return "g"))
	if a.has("--patron"):
		liste = PackedStringArray(["p"])
	var M: Array = Donnees.couture.modeles
	var sexes := str(lire.call("--sexe", "f")).split(",")
	var morphos := str(lire.call("--morpho", "1")).split(",")
	var ecart := float(lire.call("--ecart", "1.15"))
	var gens := []
	for i in liste.size():
		var mes := {}
		var t0 := Time.get_ticks_msec()
		for k in (str(liste[i]).split("+") if not liste[i] in ["p", "g"] else PackedStringArray([liste[i]])):
			var ps: Array = [JSON.parse_string(FileAccess.get_file_as_string(lire.call("--patron", "")))] if k == "p" else galerie[i] if k == "g" else [M[int(k)]]
			if k == "p" and typeof(ps[0]) == TYPE_ARRAY:
				ps = ps[0]
			for p in ps:
				var q := Patrons.valider(p)
				if p.has("_pieces"):
					q["_pieces"] = p._pieces
				if p.has("_dessus"):
					q["_dessus"] = p._dessus
				var id := 1 + Patrons.connus.size()
				Patrons.connus[str(id)] = q
				mes[Patrons.place(q.genre)] = id
				print(Patrons.nom(q), " ", Patrons.cout(q), " ", Patrons.notes(q), " niv ", Patrons.exigences(q).slice(0, 2))
		var ap := Apparence.defaut(sexes[i % sexes.size()])
		ap.cheveux = [11, 5, 4, 7][i % 4] if ap.sexe == "f" else [1, 3, 2][i % 3]
		ap.couleur = [2, 6, 0, 4][i % 4]
		var tenue := {"pieds": lire.call("--pieds", "Item_Vet_Bottes"), "jambes": "" if mes.has("jambes") else "Item_Vet_Braies"}
		if a.has("--ceinture"):
			tenue.ceinture = "Item_Out_Ceinture"
		for z in str(lire.call("--tenue", "")).split(",", false):
			tenue[z.get_slice(":", 0)] = z.get_slice(":", 1)
		ap.morpho = int(morphos[i % morphos.size()])
		var code := Apparence.encoder(ap, {"tenue": tenue, "mesure": mes})
		if ap.morpho != 1:
			code = Apparence.encoder(ap.merged({"morpho": ap.morpho}, true), {"tenue": tenue, "mesure": mes})
		var p := Personnage.creer(code, "")
		p.calme = 0.9
		add_child(p)
		p.position.x = (i - (liste.size() - 1) / 2.0) * ecart
		p.rotation.y = deg_to_rad(float(lire.call("--yaw", "0")))
		gens.append(p)
		print("composé en ", Time.get_ticks_msec() - t0, " ms")
		if a.has("--marche"):
			p.set_meta("x", p.position)
	if a.has("--pose"):
		for p in gens:
			p.process_mode = Node.PROCESS_MODE_DISABLED
			for sk in p.find_children("*", "Skeleton3D", true, false):
				(sk as Skeleton3D).reset_bone_poses()
	get_viewport().mesh_lod_threshold = float(lire.call("--lod", "1"))
	var cam := Camera3D.new()
	cam.fov = 32
	add_child(cam)
	var d := float(lire.call("--dist", "3.6"))
	var v := float(lire.call("--vise", "0.95"))
	var dx := float(lire.call("--dx", "0"))
	cam.look_at_from_position(Vector3(dx, v + d * float(lire.call("--haut", "0.1")), d), Vector3(dx, v, 0))
	var pas := float(lire.call("--marche", "0"))
	if pas > 0.0 or a.has("--etat"):
		for p in gens:
			p.calme = 0.0
			p.etat = int(lire.call("--etat", str(Personnage.ETAT_COURSE if pas > 3.0 else Personnage.ETAT_MARCHE)))
	for i in int(lire.call("--images", "40")):
		for p in gens:
			if pas > 0.0:
				p.position += p.global_basis.z.normalized() * pas * get_process_delta_time()
		if pas > 0.0:
			cam.position += (gens[0] as Node3D).global_basis.z.normalized() * pas * get_process_delta_time()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(lire.call("--sortie", "/tmp/c.png")))
	get_tree().quit()
