extends Node
## Images de l'écran de crochetage, sans lancer le jeu : un robot joue la serrure.
##   godot --rendering-method gl_compatibility res://outils/vitrine/serrure.tscn -- --n 3 --pas 200,400 --sortie /tmp/serrure.png
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var lire := func(cle: String, d: String) -> String: return a[a.find(cle) + 1] if a.has(cle) else d
	var n := int(lire.call("--n", "1"))
	var objet := str(lire.call("--crochet", "Item_Out_CrochetFer"))
	var fond := ColorRect.new()
	fond.color = Color("3a4a3a")
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fond)
	var ev := {"t": "crochetage", "graine": int(lire.call("--graine", "4242")), "n": n, "m": Serrures.maitrise(n, float(lire.call("--maraudage", "30")), 4.0, 4.0), "outil": Serrures.D().crochets[objet], "objet": objet,
		"titre": "Maison de la rue des Tisserands", "couvre": 1.0, "sombre": float(lire.call("--sombre", "0"))}
	var s := EcranCrochetage.new()
	s.robot = load("res://tests/robot_crocheteur.gd").new(Serrures.creer(ev.graine, n, ev.m, ev.outil), 1.0)
	add_child(s)
	s.ouvrir(null, ev)
	s.set_process(false)
	var fait := 0
	var k := 0
	for v in str(lire.call("--pas", "200")).split(","):
		while fait < int(v) and s.E.fini == "":
			s._un_pas()
			s._montrer(1.0 / 30.0)
			fait += 1
		for z in 12:
			s._t += 0.03
			s._montrer(0.03)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(str(lire.call("--sortie", "/tmp/serrure.png")).replace(".png", "_%d.png" % k))
		k += 1
	get_tree().quit()
