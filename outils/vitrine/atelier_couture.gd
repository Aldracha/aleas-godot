extends Node
## Images de l'atelier de couture, sans lancer le jeu.
##   godot res://outils/vitrine/atelier_couture.tscn -- --modele 3 --onglets coupe,etoffes --niveau 100 --sortie /tmp/a.png
## --clic x,y : clique sur le vêtement (onglet orne) ; --defile n : fait défiler le panneau
func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	var lire := func(cle: String, d: String) -> String: return a[a.find(cle) + 1] if a.has(cle) else d
	var A := AtelierCouture.new()
	add_child(A)
	A.ouvrir(null, {"niveau": float(lire.call("--niveau", "100")), "libre": not a.has("--niveau"), "p": Donnees.couture.modeles[int(lire.call("--modele", "3"))]})
	A._mannequin.cadrer(lire.call("--vue", "tout"))
	A._tissu = int(lire.call("--tissu", "0"))
	var k := 0
	for o in str(lire.call("--onglets", "coupe")).split(","):
		A.aller(o)
		for i in 50 if k == 0 else 12:
			await get_tree().process_frame
		if a.has("--clic") and o == "orne":
			A._pinceau.o = lire.call("--orne", "rosette")
			A._pinceau.c = {"garance": 5, "m": "alun"} if typeof(Donnees.couture.ornements[A._pinceau.o].couleurs) == TYPE_STRING else 1
			for c in str(lire.call("--clic", "")).split("/"):
				var ou := A._mannequin.viser(Vector2(float(c.get_slice(",", 0)), float(c.get_slice(",", 1))))
				print("clic ", c, " -> ", ou)
				if not ou.is_empty():
					A._toucher(ou, false)
				for i in 20:
					await get_tree().process_frame
		A._defile.scroll_vertical = int(lire.call("--defile", "0"))
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(str(lire.call("--sortie", "/tmp/a.png")).replace(".png", "_%d.png" % k))
		k += 1
	get_tree().quit()
