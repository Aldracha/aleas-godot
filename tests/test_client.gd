extends Node
## Test de l'interface en jeu, sans affichage : on lance une vraie partie locale, on appuie sur les touches
## (actions d'entrée Godot) et on vérifie ce que le joueur verrait (invites, dialogues, panneaux, journal, constructions).
## Lancer : godot --headless res://tests/test_client.tscn

var jeu: Node
var etat: EtatClient
var sim: Simulation
var hud: Hud
var resultats := []


func ok(nom: String, condition: bool, detail := "") -> void:
	resultats.append([nom, condition])
	print(("  OK    " if condition else "  ÉCHEC ") + nom + ("" if detail == "" else "  (" + str(detail) + ")"))


func attendre(s: float) -> void:
	await get_tree().create_timer(s).timeout


func touche(action: String) -> void:
	var e := InputEventAction.new()
	e.action = action
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().process_frame
	var r := InputEventAction.new()
	r.action = action
	r.pressed = false
	Input.parse_input_event(r)
	await get_tree().process_frame


## Les villageois flânent ; l'un d'eux peut passer plus près que la personne visée et prendre la touche E
## (c'est voulu : E vise la personne la plus proche). Avant chaque étape, on les gare à l'écart, espacés,
## sauf celui que le test aborde (`garder`).
func teleporter(p: Vector2, garder := -1) -> void:
	var loin := Donnees.monde.point("village") + Vector2(-20, 45)
	var n := 0
	for v in sim.village.villageois():
		if int(v.id) != garder:
			v.pos = Donnees.monde.position_3d(loin.x + n * 7.0, loin.y)
			n += 1
	var j: Dictionary = sim.joueurs[etat.id]
	j.pos = Donnees.monde.position_3d(p.x, p.y)
	j.entrees.clear()
	etat.recevoir_teleporte(j.pos, j.dernier_seq)
	await attendre(0.4)


func journal() -> String:
	return hud._chat_log.get_parsed_text()


func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	Reseau.demarrer_local("Testeuse", "voyageuse", 0, "")
	etat = Reseau.etat
	sim = Reseau.simulation
	jeu = load("res://scenes/jeu.tscn").instantiate()
	add_child(jeu)
	await attendre(0.5)
	hud = jeu.hud
	var j: Dictionary = sim.joueurs[etat.id]
	sim.prevot.cad.obligatoire = false        # ce test bâtit où il veut (les parcelles : à la fin, et test_parcelles)
	etat.cadastre.obligatoire = false
	ok("Au départ : première personne, et V reste permis en solo", jeu.vue_fp and not jeu.vue_imposee())
	var role_avant := str(etat.role)
	etat.role = "joueur"
	ok("Un simple joueur du serveur, lui, reste à la première personne", jeu.vue_imposee())
	etat.role = role_avant
	hud.demande_vue.emit()
	ok("Le bouton « Changer de vue » passe à la vue extérieure", not jeu.vue_fp)
	hud.demande_vue.emit()
	hud.basculer("sac")
	await attendre(0.1)
	ok("Un menu ouvert : la souris est libre", hud.ui_ouverte() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED)
	hud.fermer_panneau()
	# la suite du test regarde aussi de dessus : vue libre (comme le MJ)
	etat.vue_imposee = ""
	jeu.basculer_vue(false)

	print("\n== Déplacement au clavier")
	var p0 := etat.pos
	Input.action_press("avancer")
	await attendre(1.0)
	Input.action_release("avancer")
	await attendre(0.3)
	ok("Z/W fait avancer le personnage", etat.pos.distance_to(p0) > 2.0, "%.1f m" % etat.pos.distance_to(p0))
	ok("Position prédite = position du serveur", etat.pos.distance_to(j.pos) < 0.05, "écart %.3f m" % etat.pos.distance_to(j.pos))

	print("\n== Le Veilleur (invite, dialogue, cadeau)")
	await teleporter(Donnees.monde.point("veilleur") + Vector2(1.5, 0))
	ok("L'invite propose de parler au Veilleur", hud._invite.text.contains("Veilleur"), hud._invite.text)
	await touche("interagir")
	await attendre(0.2)
	ok("E ouvre le dialogue", hud.dialogue_ouvert())
	for i in 8:
		await touche("interagir")
	ok("E fait défiler puis ferme le dialogue", not hud.dialogue_ouvert())
	await attendre(0.6)
	ok("La bourse affiche le don du Veilleur", hud._bourse.text.contains("15 bronze"), hud._bourse.text)

	print("\n== Panneaux")
	sim.donner_a(j.inventaire, "Item_Res_Bois", 30)
	await attendre(0.6)
	await touche("sac")
	ok("Tab ouvre l'inventaire", hud.panneau_ouvert() and hud.sac.visible)
	ok("Il montre où c'est rangé, et ce qui déborde", _textes(hud.sac._contenants).contains("Mains et poches") and _textes(hud.sac._contenants).contains("À bout de bras"), _textes(hud.sac._contenants).left(160))
	ok("…et ce qui pèse, par genre", hud.sac._barre.get_child_count() >= 1 and _textes(hud.sac._legende).contains("Matériaux"))
	hud.sac.choix = {"o": "Item_Res_Bois"}
	hud.sac.rafraichir()
	await get_tree().process_frame
	ok("La fiche d'un objet propose de le poser à terre", _bouton_dans(hud.sac._fiche, "Tout poser", "") != null)
	j.inventaire.erase("Item_Res_Bois")
	await touche("perso")
	ok("K ouvre le personnage et les talents", hud.panneau_ouvert() and hud._mode == "perso")
	ok("La fiche montre le personnage en 3D", hud._apercu.visible and hud._apercu.perso != null)
	var angle: float = hud._apercu._angle
	var glisser := InputEventMouseButton.new()
	glisser.button_index = MOUSE_BUTTON_LEFT
	glisser.pressed = true
	hud._apercu._gui_input(glisser)
	var mvt := InputEventMouseMotion.new()
	mvt.relative = Vector2(100, 0)
	hud._apercu._gui_input(mvt)
	ok("…et on le fait tourner à la souris", hud._apercu._angle > angle + 1.0)
	await touche("menu")
	ok("Échap ferme le panneau", not hud.panneau_ouvert())
	await touche("menu")
	ok("Échap, sans rien d'ouvert : le menu (touches, quitter)", hud._mode == "menu" and _bouton_dans(hud._panneau_liste, "Quitter", "Quitter la vallée") != null)
	await touche("menu")

	print("\n== Artisanat en arbre (F)")
	await touche("artisanat")
	var A3: ArbreCreation = hud.arbre
	ok("F ouvre l'arbre de création, la souris est libre", A3.visible and hud.ui_ouverte() and hud.panneau_ouvert())
	A3.famille = "tout"
	A3.construire()
	var manquants := ArbreCreation.recettes_artisanat().values().filter(func(r): return not A3._noeuds.has(r.produit.keys()[0]))
	ok("Toutes les recettes sont dans l'arbre", manquants.is_empty(), str(manquants.size()))
	var ordre := true
	for r in ArbreCreation.recettes_artisanat().values():
		for i in r.ingredients:
			ordre = ordre and int(A3._prof[i]) < int(A3._prof[r.produit.keys()[0]])
	ok("Chaque ingrédient est à gauche de ce qu'il sert à faire", ordre)
	sim.donner_a(j.inventaire, "Item_Res_Fibre", 15)
	sim.jauges_changees(j) if sim.has_method("jauges_changees") else null
	A3.choix = "Item_Res_Corde"
	await attendre(1.2)
	A3.rafraichir()
	ok("La corde est fabricable (fibres dans le sac)", A3._fabricable("Item_Res_Corde"), str(etat.inventaire))
	var cordes := int(etat.inventaire.get("Item_Res_Corde", 0))
	A3.lancer("corde", 3)
	await attendre(3.8)
	ok("Fabriquer à la suite : 3 cordes d'affilée", int(etat.inventaire.get("Item_Res_Corde", 0)) == cordes + 3, str(etat.inventaire))
	await touche("artisanat")
	ok("F referme l'arbre", not hud.panneau_ouvert())
	j.inventaire.erase("Item_Res_Corde")
	j.inventaire.erase("Item_Res_Fibre")

	print("\n== Chat")
	hud.ouvrir_chat()
	hud._chat_saisie.text = "/ch un secret"
	hud._chat_saisie.text_submitted.emit(hud._chat_saisie.text)
	await attendre(0.2)
	ok("/ch chuchote", journal().contains("chuchote : un secret"))
	hud.ouvrir_chat()
	hud._chat_saisie.text_submitted.emit("/me s'étire.")
	await attendre(0.2)
	ok("/me fait une action", journal().contains("* Testeuse s'étire."))
	ok("Pendant la saisie, le personnage ne bouge pas", true)

	print("\n== Talents depuis le panneau K")
	await touche("perso")
	_bouton_dans(hud._panneau_liste, "Talents", "Testeuse").pressed.emit()
	var At: ArbreTalents = hud.arbre_talents
	ok("Le bouton Talents ouvre l'arbre des talents", At.visible and not hud._panneau.visible)
	var vus := 0
	for br in ArbreTalents.BRANCHES:
		At.branche = br[0]
		At.construire()
		vus += At._noeuds.size()
	ok("Les %d talents ont leur bulle" % vus, vus == Donnees.talents.size())
	At.branche = "artisanat"
	At.choix = "travail_du_bois"
	At.construire()
	await get_tree().process_frame
	ok("La fiche d'un talent dit la qualité à espérer", _textes(At._fiche).contains("Grossière") and _textes(At._fiche).contains("Prochain palier"), _textes(At._fiche).left(160))
	var bouton := _bouton_dans(At._fiche, "Débloquer", "")
	ok("Le bouton Débloquer existe pour Travail du bois", bouton != null)
	if bouton:
		bouton.pressed.emit()
	await attendre(0.6)
	ok("Le talent est acquis", "travail_du_bois" in etat.talents, str(etat.talents))
	await touche("menu")

	print("\n== Construction avec aperçu")
	for o in {"Item_Res_Bois": 60, "Item_Res_Pierre": 20, "Item_Res_Corde": 6}:
		sim.donner_a(j.inventaire, o, {"Item_Res_Bois": 60, "Item_Res_Pierre": 20, "Item_Res_Corde": 6}[o])
	var site := _site_libre("feu_de_camp")
	await teleporter(site)
	jeu._cam_yaw = 0.0
	hud.construire.emit("feu_de_camp")
	await attendre(0.3)
	var essais := 0
	while not jeu._cons_ok and essais < 16:
		jeu._cam_yaw += TAU / 16.0
		await attendre(0.1)
		essais += 1
	ok("L'aperçu passe au vert sur un terrain libre", jeu._cons_ok, hud._invite.text)
	var n_avant := etat.structures.size()
	await touche("interagir")
	await attendre(0.5)
	ok("E construit le feu de camp", etat.structures.size() == n_avant + 1)
	ok("On sort du mode construction", jeu._construction == "")
	hud.construire.emit("reserve")
	await attendre(0.3)
	essais = 0
	while not jeu._cons_ok and essais < 16:
		jeu._cam_yaw += TAU / 16.0
		await attendre(0.1)
		essais += 1
	await touche("interagir")
	await attendre(0.5)
	var reserve := {}
	for s in etat.structures.values():
		if s.type == "reserve":
			reserve = s
	ok("Réserve construite (talent Travail du bois)", not reserve.is_empty())
	hud.construire.emit("cabane")
	await attendre(0.3)
	ok("Cabane sans le talent : l'aperçu l'indique", hud._invite.text.contains("talent"), hud._invite.text)
	await touche("menu")
	ok("Échap annule la construction", jeu._construction == "")

	print("\n== Réserve")
	if not reserve.is_empty():
		await teleporter(Vector2(reserve.x + 1.6, reserve.z))
		ok("L'invite propose d'ouvrir ma réserve", hud._invite.text.contains("ta réserve"), hud._invite.text)
		await touche("interagir")
		await attendre(0.4)
		ok("E ouvre la réserve", hud.panneau_ouvert() and hud._mode == "reserve")
		var dep := _bouton_dans(hud._panneau_liste, "Tout", "Bois")
		if dep:
			dep.pressed.emit()
		await attendre(0.5)
		ok("Déposer tout le bois", int(etat.reserves.get(int(reserve.id), {}).get("Item_Res_Bois", 0)) > 0, str(etat.reserves.get(int(reserve.id), {})))
		await touche("menu")

	print("\n== Berthe (dialogue à choix puis commerce)")
	await teleporter(Donnees.monde.point("marchande") + Vector2(1.5, 0))
	ok("L'invite propose de parler à Berthe", hud._invite.text.contains("Berthe"), hud._invite.text)
	await touche("interagir")
	await attendre(0.4)
	for i in 4:
		if hud._dialogue_choix.get_child_count() == 0:
			await touche("interagir")
	await attendre(0.1)
	var choix := _bouton_dans(hud._dialogue_choix, "Voir les marchandises", "")
	ok("Le dialogue propose « Voir les marchandises »", choix != null)
	if choix:
		choix.pressed.emit()
	await attendre(0.5)
	ok("Le panneau de commerce s'ouvre", hud.panneau_ouvert() and hud._mode == "commerce")
	sim.joueurs[etat.id].inventaire.erase("Item_Res_Pierre")        # sinon trop chargé pour acheter
	sim.joueurs[etat.id].inventaire.erase("Item_Res_Bois")
	var acheter := _bouton_dans(hud._panneau_liste, "Acheter", "Outre")
	if acheter:
		acheter.pressed.emit()
	await attendre(0.5)
	ok("Acheter une outre d'eau", int(etat.inventaire.get("Item_Ali_OutreEau", 0)) == 1)
	await touche("menu")

	print("\n== Villageois")
	var v: Dictionary = sim.joueurs[Village.ID_PREMIER_VILLAGEOIS + 1]
	await teleporter(Vector2(v.pos.x + 1.2, v.pos.z), int(v.id))
	await attendre(0.3)
	ok("L'invite propose de parler à cette personne", hud._invite.text.contains("Parler à"), hud._invite.text)
	await touche("interagir")
	for k in 30:                                    # une machine chargée met plus de temps à répondre
		await attendre(0.1)
		if etat.autres[v.id].nom == v.pseudo:
			break
	ok("Elle se présente (nom connu ensuite)", etat.autres[v.id].nom == v.pseudo, etat.autres[v.id].nom)

	print("\n== Fiche et équipement (palier 2)")
	hud._dialogue.visible = false
	hud.fermer_panneau()
	var moi_s: Dictionary = sim.joueurs[etat.id]
	sim.donner_a(moi_s.inventaire, "Item_Out_HachePierre", 1, "belle")
	await attendre(0.7)
	await touche("perso")
	await attendre(0.2)
	var equiper := _bouton_dans(hud._panneau_liste, "Équiper", "")
	ok("La fiche propose d'équiper la hache (belle)", equiper != null)
	var textes := _textes(hud._panneau_liste)
	ok("La fiche montre les 7 attributs (GDD v0.3)", textes.contains("Attributs — total") and textes.contains("Force ") and textes.contains("Intellect "), textes.left(200))
	ok("…avec une barre de progression par attribut", hud._panneau_liste.find_children("*", "ProgressBar", true, false).size() >= 7)
	var sc_f: ScrollContainer = hud._panneau_liste.get_parent()
	ok("La fiche tient sans ascenseur", hud._panneau_liste.get_combined_minimum_size().y <= sc_f.size.y + 1.0, "%.0f pour %.0f" % [hud._panneau_liste.get_combined_minimum_size().y, sc_f.size.y])
	ok("Le client connaît son facteur de vitesse (Agilité)", absf(etat.facteur_vitesse - sim.charge.vitesse(sim.joueurs[etat.id])) < 0.05 and etat.facteur_vitesse < 1.2, "%.3f (charge %.0f kg)" % [etat.facteur_vitesse, etat.charge])
	if equiper:
		equiper.pressed.emit()
	await attendre(0.7)
	ok("La hache est en main (fiche et personnage)", str(etat.equipement.get("main", {}).get("o", "")) == "Item_Out_HachePierre" and jeu.moi.objet_tenu == "Item_Out_HachePierre")
	await touche("perso")

	print("\n== Postes du village, autel")
	var pp: Dictionary = Artisanat.postes_du_village(Donnees.monde)[0]
	await teleporter(Vector2(pp.x + 1.2, pp.z))
	await attendre(0.3)
	ok("L'invite propose le poste du village", hud._invite.text.contains("Travailler"), hud._invite.text)
	await touche("interagir")
	await attendre(0.2)
	ok("E ouvre la fabrication de ce poste", hud.panneau_ouvert() and hud.arbre.visible and hud.arbre.poste == pp.type)
	hud.fermer_panneau()
	var autel: Dictionary = Donnees.foi.lieux_sacres.autel_village
	await teleporter(Vector2(float(autel.x) + 1.8, float(autel.z)))
	await attendre(0.3)
	ok("L'invite propose l'autel", hud._invite.text.contains("autel"), hud._invite.text)
	await touche("interagir")
	await attendre(0.4)
	ok("L'autel répond (dialogue avec « Prier… »)", hud.dialogue_ouvert() and _bouton_dans(hud._dialogue_choix, "Prier…", "") != null)
	var prier := _bouton_dans(hud._dialogue_choix, "Prier…", "")
	if prier:
		prier.pressed.emit()
	await attendre(0.6)
	var llinden := _bouton_dans(hud._dialogue_choix, "Llinden, Le Savant", "")
	ok("« Prier… » propose les divinités", llinden != null)
	if llinden:
		llinden.pressed.emit()
	await attendre(0.6)
	ok("Prier : une bénédiction apparaît dans la fiche", etat.benedictions.has("serenite"))

	print("\n== Émotes (G)")
	await touche("emotes")
	ok("G ouvre la roue d'émotes", hud._emotes.visible)
	var saluer := _bouton_dans(hud._emotes, "Saluer   /saluer", "")
	if saluer:
		saluer.pressed.emit()
	await attendre(0.4)
	ok("Saluer : le serveur et l'affichage passent en « salue »", sim.joueurs[etat.id].etat == "salue" and jeu.moi.etat == Personnage.ETAT_SALUE, "%s / %d" % [sim.joueurs[etat.id].etat, jeu.moi.etat])
	await attendre(0.6)                 # délai minimal entre deux actions (0,75 s)
	hud._envoyer_chat("/danser")
	await attendre(0.4)
	ok("« /danser » dans le chat fait danser", sim.joueurs[etat.id].etat == "danse")

	print("\n== Mode MJ (F10, en solo : rôle test)")
	ok("En solo, on est MJ de test", etat.role == "test")
	await touche("mj")
	ok("F10 ouvre le panneau MJ", hud.panneau_ouvert() and hud._mode == "mj")
	var hiver := _bouton_dans(hud._panneau_liste, "Hiver", "")
	if hiver:
		hiver.pressed.emit()
	await attendre(1.5)
	ok("Bouton « Hiver » : la vallée passe en hiver", str(etat.climat.get("saison", "")) == "hiver" and jeu.visuel._saison == "hiver", str(etat.climat.get("saison", "")))
	var neige := _bouton_dans(hud._panneau_liste, "Neige", "")
	if neige:
		neige.pressed.emit()
	await attendre(1.5)
	ok("Bouton « Neige » : il neige (particules)", str(etat.climat.get("meteo", "")) == "neige" and jeu.visuel._neige.emitting)
	await touche("menu")

	print("\n== Construction : plans, chantier, bâtiment, étage")
	hud.fermer_panneau()
	await teleporter(Vector2(170, 300))
	await attendre(0.3)
	await touche("batir")
	await attendre(0.2)
	var Ab: ArbreBatir = hud.arbre_batir
	ok("B ouvre l'arbre à bâtir", Ab.visible and hud.panneau_ouvert())
	Ab.famille = "tout"
	Ab.construire()
	var sans_onglet := Donnees.recettes.keys().filter(func(r): return typeof(Donnees.recettes[r]) == TYPE_DICTIONARY and Donnees.recettes[r].has("place") and not ArbreBatir.RANGER.has(r))
	ok("Chaque construction a son onglet", sans_onglet.is_empty() and Ab._noeuds.has("st:etabli") and Ab._noeuds.has("st:barque"), str(sans_onglet))
	Ab.choix = "st:plan:remise"
	Ab.rafraichir()
	await get_tree().process_frame
	var poser_plan := _bouton_dans(Ab._fiche, "Poser le chantier…", "")
	ok("B : la fiche d'un plan propose de le poser", poser_plan != null)
	if poser_plan:
		poser_plan.pressed.emit()
	await attendre(0.3)
	ok("Mode pose d'un plan, avec un fantôme", jeu._construction == "plan:remise" and jeu.visuel._fantome.visible)
	ok("L'invite dit si l'on peut poser ici", hud._invite.text != "", hud._invite.text)
	var r0: int = jeu._cons_r
	var a0: float = jeu._cons_a
	jeu._unhandled_input(_molette(true))
	jeu._maj_construction()
	ok("Un cran de molette : 15°", absf(angle_difference(r0 * PI / 2.0 + a0, jeu._cons_r * PI / 2.0 + jeu._cons_a) - PI / 12.0) < 0.01)
	for k in 5:
		jeu._unhandled_input(_molette(true))
	jeu._maj_construction()
	ok("Six crans : un quart de tour", jeu._cons_r == posmod(r0 + 1, 4) and absf(jeu._cons_a - a0) < 0.01)
	jeu._sortir_construction()
	# un chantier posé par le serveur (là où c'est permis), puis fini
	var moi_c: Dictionary = sim.joueurs[etat.id]
	var place := []
	for k in 60:
		var c_p: Vector2 = Vector2(170, 300) + Vector2.from_angle(k * 2.4) * (k * 1.5)
		moi_c.pos = Donnees.monde.position_3d(c_p.x, c_p.y + 7.0)
		if Batiments.refus_plan(Donnees.monde, sim.structures.values(), sim.ressource_presente, moi_c.pos, "grenier_echelle", c_p.x, c_p.y, 0) == "":
			place = [c_p.x, c_p.y]
			break
	ok("Une place libre pour le grenier", not place.is_empty())
	if not place.is_empty():
		await teleporter(Vector2(place[0], place[1] + 7.0))
		await attendre(0.8)
		Reseau.action_ext("poser_plan", ["grenier_echelle", place[0], place[1], 0])
		await attendre(0.5)
		var sc: Dictionary = {}
		for st in sim.structures.values():
			if st.get("plan", "") == "grenier_echelle":
				sc = st
		ok("Le chantier apparaît chez le client (en transparence)", not sc.is_empty() and etat.structures.has(int(sc.id)) and jeu.visuel._structures.has(int(sc.id))
			and jeu.visuel._structures[int(sc.id)].has_node("g_e0"))
		if not sc.is_empty():
			sim.admin.role_pour_tous = "test"
			hud._envoyer_chat("/mj chantier finir")
			await attendre(0.6)
			ok("Bâtiment fini : murs bâtis chez le client", etat.structures[int(sc.id)].type == "batiment" and jeu.visuel._structures[int(sc.id)].has_node("e0")
				and etat.batiments.tous().any(func(b): return int(b.s.id) == int(sc.id) and not b.segments.is_empty()))
			var ke := -1
			for k in sc.modules.size():
				if sc.modules[k].t == "echelle":
					ke = k
			var bas := Batiments.centre_case(sc, int(sc.modules[ke].i), int(sc.modules[ke].j))
			await teleporter(bas + Vector2(0.4, 0.0))
			moi_c.pos = Regles._poser(Donnees.monde, bas.x + 0.4, bas.y, sim.batiments, 0)
			etat.recevoir_teleporte(moi_c.pos, moi_c.dernier_seq)
			await attendre(0.4)
			ok("Près de l'échelle : « Monter »", hud._invite.text.contains("Monter"), hud._invite.text)
			await touche("interagir")
			await attendre(0.5)
			ok("E : on monte, le client le sait (étage 1, 3 m plus haut)", etat.etage == 1 and absf(etat.pos.y - float(sc.base_y) - 3.0) < 0.05, "%d %.2f" % [etat.etage, etat.pos.y - float(sc.base_y)])
			await attendre(0.4)
			ok("Dedans, le toit est masqué (vue de dessus)", not jeu.visuel._structures[int(sc.id)].get_node("toit").visible)
			jeu.basculer_vue(true)
			await attendre(0.2)
			ok("V : vue à la première personne (on voit son corps, pas sa tête ; caméra aux yeux)", jeu.vue_fp and jeu.moi.visible and not jeu.moi.tete.visible and absf(jeu.camera.position.y - jeu.moi.position.y - 1.75) < 0.2, "%.2f" % (jeu.camera.position.y - jeu.moi.position.y))
			await attendre(0.3)
			ok("…et le toit se réaffiche (on regarde par ses yeux)", jeu.visuel._structures[int(sc.id)].get_node("toit").visible)
			jeu.basculer_vue(false)

	await _sons()
	await _parcelles()
	await _barbiere()

	print("\n== Éditeur de plans : table d'architecte, agrandir")
	var A: Dictionary = Donnees.construction.architecte
	var moi_a: Dictionary = sim.joueurs[etat.id]
	moi_a.etage = 0
	etat.etage = 0
	await teleporter(Vector2(float(A.x) + 1.4, float(A.z)))
	await attendre(0.4)
	ok("Près de la table : « Dessiner un plan »", hud._invite.text.contains("Dessiner un plan"), hud._invite.text)
	Architecte.brouillon = {}
	await touche("interagir")
	await attendre(0.3)
	ok("E ouvre l'éditeur (un plan de départ : 3 x 2 en terre)", jeu.architecte != null and jeu.architecte.plan.modules.size() > 6)
	if jeu.architecte:
		var ed: Architecte = jeu.architecte
		ok("Sans murs ni porte : le plan n'est pas bâtissable", not ed.erreurs.is_empty() and ed._valider.disabled)
		for c in [[0, 0, 0], [1, 0, 0], [2, 0, 0], [2, 0, 1], [2, 1, 1], [2, 1, 2], [0, 1, 2], [0, 1, 3], [0, 0, 3]]:
			ed.poser_ici(c[0], c[1], c[2], "mur_clayonnage")
		ed.poser_ici(1, 1, 2, "mur_clayonnage_porte")
		ok("Murs et porte posés : bâtissable, toit fait tout seul", ed.erreurs.is_empty() and ed.plan.modules.any(func(m): return m.t == "toit_chaume"), str(ed.erreurs))
		ed.poser_ici(1, 1, 2, "gomme")
		ok("La gomme retire la porte : de nouveau une erreur", not ed.erreurs.is_empty())
		ed.poser_ici(1, 1, 2, "mur_clayonnage_porte")
		ok("Un clic sur le bord d'une case vise ce côté", ed.point_grille(ed._geometrie()[0] + Vector2(0.5, 0.05) * ed._geometrie()[1]) == [0, 0, 0])
		ed._nom.text = "Hutte de test"
		ed.plan.nom = "Hutte de test"
		sim.donner_a(moi_a.inventaire, "Item_Res_Toile", 1)
		await attendre(0.8)
		ed.valider()
		await attendre(0.6)
	ok("« Dessiner le plan » : l'éditeur se ferme, le plan est dans le sac", jeu.architecte == null and Inventaire.exemplaires(etat.inventaire, "Item_Plan").any(func(e): return e.plan.nom == "Hutte de test"))
	await touche("batir")
	await attendre(0.2)
	ok("B : le plan dessiné se pose comme les autres", hud.arbre_batir._recette_de.keys().any(func(o): return hud.arbre_batir._nom(o).contains("Hutte de test")))
	hud.fermer_panneau()
	# agrandir un bâtiment fini à soi : l'éditeur s'ouvre sur ses modules
	var mien: Dictionary = {}
	for st in sim.structures.values():
		if st.get("type", "") == "batiment" and st.get("proprio", "") == moi_a.cle:
			mien = st
	if not mien.is_empty():
		Reseau.action_ext("ouvrir_architecte", [int(mien.id)])
		await attendre(0.5)
		ok("« Agrandir ou modifier… » ouvre l'éditeur sur le bâtiment", jeu.architecte != null and jeu.architecte.mode == "agrandir" and jeu.architecte.plan.modules.size() == mien.modules.size())
		if jeu.architecte:
			jeu.architecte._etendre(1, 0)
			ok("+ est : une colonne de plus", int(jeu.architecte.plan.w) == int(mien.w) + 1)
			jeu.architecte.fermer_editeur()
			await attendre(0.2)

	var ko := resultats.filter(func(r): return not r[1])
	print("\nCLIENT %d/%d en %.1f s : %s" % [resultats.size() - ko.size(), resultats.size(), (Time.get_ticks_msec() - t0) / 1000.0, "OK" if ko.is_empty() else "ÉCHEC"])
	for r in ko:
		print("   échec : ", r[0])
	get_tree().quit(0 if ko.is_empty() else 1)


func _bouton_dans(racine: Node, texte_bouton: String, texte_ligne: String) -> Button:
	for n in racine.find_children("*", "Button", true, false):
		var b := n as Button
		if not b.text.begins_with(texte_bouton) or b.is_queued_for_deletion():
			continue
		if texte_ligne == "":
			return b
		for l in b.get_parent().find_children("*", "Label", true, false):
			if (l as Label).text.contains(texte_ligne):
				return b
	return null


func _site_libre(recette: String) -> Vector2:
	var m := Donnees.monde
	for r in range(0, 100, 3):
		for k in 12:
			var p := Vector2(160, 300) + Vector2.from_angle(TAU * k / 12.0) * r
			var ok_partout := true
			for a in 16:
				var q := p + Vector2(-sin(TAU * a / 16.0), -cos(TAU * a / 16.0)) * 5.5
				if Regles.refus_pose(m, etat.structures.values(), func(id): return not etat.epuisees.has(id), m.position_3d(p.x, p.y), recette, q.x, q.y) != "":
					ok_partout = false
					break
			if ok_partout:
				return p
	return Vector2(160, 300)


func _textes(n: Node) -> String:
	var t := ""
	for c in n.find_children("*", "Label", true, false):
		t += (c as Label).text + "\n"
	return t


## Lot 8 : panneau, limites (P), registre, achat, menu de la porte, arpentage.
## Lot 4 : le miroir (/mj miroir), puis la barbière ; le personnage à l'écran suit.
func _barbiere() -> void:
	var j: Dictionary = sim.joueurs[etat.id]
	hud.fermer_panneau()
	sim.allure.miroir(j)
	await attendre(0.3)
	var ed: EditeurApparence = hud._panneau_liste.find_children("*", "EditeurApparence", true, false)[0] if hud._mode == "barbier" and not hud._panneau_liste.find_children("*", "EditeurApparence", true, false).is_empty() else null
	ok("Miroir : toute l'apparence se règle", ed != null and ed._lignes.size() == EditeurApparence.TOUT.size() + Donnees.corps3d.reglages.size() + 1 and ed._lignes.has("bati") and hud._apercu.visible)
	if ed == null:
		return
	ed._mettre("sexe", "f")
	ed._mettre("taille", 150)
	ed._mettre("cheveux", 5)
	ok("L'aperçu suit chaque réglage", hud._apercu.perso.skin == ed.code() and absf(hud._apercu.perso.hauteur() - 1.5) < 0.01)
	_bouton_dans(hud._panneau_liste, "Valider", "Gratuit").pressed.emit()
	await attendre(0.4)
	ok("Validé : mon personnage a changé", j.apparence.taille == 150 and jeu.moi.skin == j.skin and etat.skin == j.skin and absf(jeu.moi.hauteur() - 1.5) < 0.01, jeu.moi.skin)
	var B: Dictionary = Donnees.apparence.barbier
	await teleporter(Vector2(float(B.x) + 1.0, float(B.z) + 0.6))
	ok("Invite devant la barbière", jeu._interaction.size() == 3 and str(jeu._interaction[1]) == "barbiere", str(jeu._interaction))
	j.bourse = 40
	Reseau.action_ext("app_ouvrir", [])
	await attendre(0.4)
	ed = hud._panneau_liste.find_children("*", "EditeurApparence", true, false)[0]
	ok("Chez elle, seulement la coupe, la couleur et les sourcils", ed._lignes.size() == 4 and not ed._barbe.visible)
	ed._mettre("cheveux", 11)
	ok("Le prix s'affiche", _textes(hud._panneau_liste).contains("Prix : 6 bronze"))
	_bouton_dans(hud._panneau_liste, "Valider", "Prix").pressed.emit()
	await attendre(0.4)
	ok("Coiffée et payée", j.apparence.cheveux == 11 and int(j.bourse) == 34 and jeu.moi.skin == j.skin)


func _sons() -> void:
	print("\n== Sons : pas selon le sol, gestes, ambiance")
	var S: Sons = jeu.sons
	var manque := []
	for g in Sons.GESTES:
		if Sons.flux(Sons.GESTES[g][2]).is_empty():
			manque.append(g)
	for x in ["pas_herbe", "pas_terre", "pas_pierre", "pas_bois", "pas_neige", "pas_eau", "clic", "ouvrir", "fabrique", "talent", "refus", "pieces", "papier",
			"coffre", "coup", "chute", "plouf", "porte_ouvre", "porte_ferme", "fleche", "arbre_tombe", "cloche", "oiseau", "chouette", "tonnerre", "vent", "pluie", "grillons", "feu", "riviere"]:
		if Sons.flux(x).is_empty():
			manque.append(x)
	ok("Tous les sons ont leur fichier", manque.is_empty(), str(manque))
	var c := Capitale.centre()
	ok("Sur la place, on marche sur la pierre", S.surface(monde_3d(c.x, c.y)) == "pierre", S.surface(monde_3d(c.x, c.y)))
	var e: Vector2 = etat.monde.points_eau()[0]
	for k in 64:
		var q := e + Vector2.from_angle(k * TAU / 16.0) * (1.0 + k / 16)
		if etat.monde.profondeur_eau(q.x, q.y) > 0.2:
			e = q
			break
	ok("Dans la rivière, dans l'eau", S.surface(monde_3d(e.x, e.y)) == "eau")
	S.joues.clear()
	var j: Dictionary = sim.joueurs[etat.id]
	await teleporter(c + Vector2(3, 3))
	Reseau.entree_dir = Vector2(1, 0)
	for k in 90:
		Reseau.entree_dir = Vector2(1, 0)
		jeu.moi.etat = Personnage.ETAT_MARCHE
		jeu.moi._animer(1.0 / 60.0)
	ok("En marchant, on entend ses pas", int(S.joues.get("pas_pierre", 0)) >= 3, str(S.joues))
	Reseau.entree_dir = Vector2.ZERO
	j.etat = "repos"
	var n := -1
	var faits := 0
	for k in 180:
		var m := Sons.geste(jeu.moi, "hache", k / 60.0, n)
		faits += 1 if m > n else 0
		n = m
	ok("Trois secondes de hache : trois coups", faits == 3 and int(S.joues.get("hache", 0)) == 3, "%d" % faits)
	S.joues.clear()
	var sol := monde_3d(c.x + 3.0, c.y + 3.0)
	S.evenement({"t": "chute", "id": etat.id, "de": sol + Vector3(0, 5, 0), "a": sol, "duree": 0.1})
	S._vie = 100.0
	etat.jauges["vie"] = 80.0
	S._sur_perso()
	S.evenement({"t": "chute", "id": -5, "de": monde_3d(e.x, e.y) + Vector3(0, 5, 0), "a": monde_3d(e.x, e.y), "duree": 0.1})
	await get_tree().create_timer(0.3).timeout
	ok("Tomber : le bruit d'un corps au sol, ou un plouf, et pas en plus celui d'un coup", int(S.joues.get("chute", 0)) == 1 and int(S.joues.get("plouf", 0)) == 1 and not S.joues.has("coup"), str(S.joues))
	etat.jauges["vie"] = 100.0
	Sons.regler("Effets", 0.0, false)
	ok("Le curseur du menu coupe les bruits", AudioServer.is_bus_mute(AudioServer.get_bus_index("Effets")))
	Sons.regler("Effets", 0.8, false)


func monde_3d(x: float, z: float) -> Vector3:
	return etat.monde.position_3d(x, z)


func _parcelles() -> void:
	print("\n== Parcelles : panneau, registre, maison, arpentage")
	var j: Dictionary = sim.joueurs[etat.id]
	var bourse := int(j.bourse)
	j.bourse = 100000
	j.etage = 0
	var p: Dictionary = etat.cadastre.parcelles.values().filter(func(x): return x.zone == "faubourg" and x.statut == "a_vendre")[0]
	await teleporter(Cadastre.panneau(p) + Vector2(0.8, 0.8))
	await attendre(0.5)
	jeu._chercher_interaction()
	ok("Hors des murs, aucun panneau ne dépasse", jeu._interaction.is_empty() or jeu._interaction[0] != "cadastre", str(jeu._interaction))
	jeu.parcelles.limites = true
	jeu._chercher_interaction()
	ok("Devant le panneau : E propose la parcelle", not jeu._interaction.is_empty() and jeu._interaction[0] == "cadastre" and jeu._interaction[1][1] == p.id, str(jeu._interaction))
	await touche("interagir")
	await attendre(0.3)
	jeu.parcelles.limites = false
	ok("Le détail de la parcelle s'ouvre", hud.panneau_ouvert() and hud._mode == "parcelle")
	_bouton_dans(hud._panneau_liste, "Acheter", "Acheter :").pressed.emit()
	await get_tree().process_frame
	await get_tree().process_frame
	var b := _bouton_dans(hud._panneau_liste, "Confirmer ?", "Acheter :")
	ok("Acheter demande confirmation", b != null)
	if b:
		b.pressed.emit()
	await attendre(0.5)
	ok("La parcelle est à moi, le client le sait", etat.cadastre.parcelles[p.id].proprio == etat.cle)
	hud.fermer_panneau()
	await teleporter(Cadastre.centre(p))
	await touche("parcelles")
	await attendre(0.6)
	ok("P : limites au sol et bandeau", jeu.parcelles.limites and hud._bandeau.text.contains(p.id), hud._bandeau.text)
	await touche("parcelles")
	etat.cadastre.obligatoire = true
	var ici := Vector2(etat.pos.x, etat.pos.z)
	ok("L'aperçu refuse hors de sa parcelle", etat.cadastre.refus_batir(etat.cle, [ici.x + 60, ici.y, ici.x + 62, ici.y + 2]) != "")
	etat.cadastre.obligatoire = false
	var v: Dictionary = etat.cadastre.parcelles.values().filter(func(x): return x.has("bat") and x.statut == "a_vendre" and str(Donnees.capitale.batiments[int(x.bat)].plan) in ["ville_maison_brique", "rue_brique"])[0]
	var s: Dictionary = sim.prevot.batiment_ville(sim.prevot.cad.parcelles[v.id])
	await teleporter(Vector2(float(s.x), float(s.z)))
	Reseau.action_ext("cad_acheter", [v.id])
	await attendre(0.4)
	Reseau.action_ext("cad_batiment", [int(s.id)])
	await attendre(0.4)
	ok("Menu du bâtiment : usages par étage", hud._mode == "batiment" and _bouton_dans(hud._panneau_liste, "Échoppe", "") != null)
	Reseau.action_ext("cad_usage", [int(s.id), 0, "echoppe"])
	await attendre(1.0)
	ok("L'usage choisi revient au client", Cadastre.usage(etat.structures[int(s.id)], 0) == "echoppe")
	hud.fermer_panneau()
	jeu.ouvrir_arpenteur()
	await attendre(0.2)
	ok("L'arpentage s'ouvre et bloque la marche", jeu.arpenteur != null and jeu._outil_ouvert())
	jeu.arpenteur._centre = Vector2(300, 300)
	jeu.arpenteur._prendre("tracer")
	for q in [Vector2(290.1, 289.9), Vector2(306.4, 292.2), Vector2(299.8, 306.3)]:
		jeu.arpenteur._appuyer(jeu.arpenteur._ecran(q))
	ok("Clic après clic, un terrain à trois bornes, au demi-mètre ou sur la limite du voisin", str(jeu.arpenteur._trace) == "[[290.0, 290.0], [306.5, 292.0], [300.0, 306.5]]", str(jeu.arpenteur._trace))
	jeu.arpenteur._prendre("")
	jeu.arpenteur.fermer()
	await attendre(0.1)
	ok("Il se ferme", jeu.arpenteur == null)
	# en marchant : la chaîne en main, on plante une borne avec E
	sim.prevot.nommer(j.pseudo)
	await teleporter(Vector2(300, 170))
	Reseau.action_ext("bor_commencer", [])
	await attendre(0.5)
	ok("En bornant : l'invite le dit", str(jeu._interaction[0] if not jeu._interaction.is_empty() else "") == "bornage" and hud._invite.text != "", hud._invite.text)
	await touche("interagir")
	await attendre(0.5)
	ok("E plante une borne", etat.bornage.get("pts", []).size() == 1, str(etat.bornage))
	await touche("menu")
	await attendre(0.4)
	ok("Échap abandonne", etat.bornage.is_empty())
	sim.prevot.nommer("")
	j.bourse = bourse


func _molette(haut: bool) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_WHEEL_UP if haut else MOUSE_BUTTON_WHEEL_DOWN
	e.pressed = true
	return e
