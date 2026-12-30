extends Node
## Fabrique donnees/p27_modeles.json : des bâtiments déjà aménagés, fournis avec le mode créatif comme exemples.
## Lancer : godot --headless res://outils/vitrine/modeles.tscn   (repère du bâtiment : x vers l'est, z vers la rue)

var L := []
var _n := 1
var _bat := 0
var _w := 0.0
var _d := 0.0
var _etage := 0


func _ready() -> void:
	var M := []
	for x in [["Taverne aménagée", "rue_taverne", taverne], ["Forge aménagée", "rue_atelier", forge], ["Maison meublée", "rue_colombage", maison], ["Échoppe garnie", "rue_echoppe", echoppe],
			["Corps de garde équipé", "rue_garde", garde], ["Chapelle garnie", "rue_chapelle", chapelle]]:
		commencer(x[1])
		(x[2] as Callable).call()
		M.append({"nom": x[0], "genre": "batiment", "elements": L})
	L = []
	_bat = 0
	_etage = 0
	table_dressee(0, 0)
	M.append({"nom": "Table dressée", "genre": "groupe", "elements": L})
	var f := FileAccess.open("res://donnees/p27_modeles.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"_note": "Fichier fabriqué par outils/vitrine/modeles.gd : modifier le script, pas ce fichier.", "modeles": M}, " ", false))
	f.close()
	for m in M:
		print(m.nom, " : ", m.elements.size(), " éléments")
	get_tree().quit()


func commencer(plan: String) -> void:
	L = []
	_n = 1
	_etage = 0
	var P: Dictionary = Donnees.construction.plans[plan]
	_w = float(P.w)
	_d = float(P.d)
	_bat = 1
	ajoute({"g": "batiment", "plan": plan, "nom": str(P.nom), "x": 0.0, "z": 0.0, "a": 0.0, "habit": "ville", "graine": 1 + absi(hash(plan)) % 100000})


func ajoute(e: Dictionary) -> void:
	e.id = _n
	_n += 1
	for k in ["x", "y", "z", "a", "e"]:
		if e.has(k):
			e[k] = snappedf(e[k], 0.001)
	L.append(e)


## Un objet au sol (ou à la hauteur y au-dessus du plancher).
func o(c: String, x: float, z: float, a := 0.0, y := 0.0, t := 1.0, plus := {}) -> void:
	var e := {"g": "objet", "c": c if c.contains(":") else "forme:" + c, "x": x, "y": 3.0 * _etage + y, "z": z, "a": fposmod(a, 360.0)}
	if t != 1.0:
		e.e = t
	if _bat:
		e.dans = _bat
	e.merge(plus)
	ajoute(e)


func k(c: String, x: float, z: float, a := 0.0, y := 0.0, t := 1.0) -> void:
	o("kit:" + c, x, z, a, y, t)


## Contre un mur intérieur : n, s, e, o ; u le long du mur ; `y` : milieu de l'objet.
func mur(c: String, cote: String, u: float, y: float, t := 1.0) -> void:
	c = c if c.contains(":") else "kit:" + c
	var b := FormesCreation.boite(c)
	var bord := {"n": [Vector2(u, -_d + 0.31), 0.0], "s": [Vector2(u, _d - 0.31), 180.0], "o": [Vector2(-_w + 0.31, u), 90.0], "e": [Vector2(_w - 0.31, u), -90.0]}[cote] as Array
	o(c, bord[0].x, bord[0].y, bord[1] + float(FormesCreation.fiche(c).get("tourne", 0.0)), y - b.get_center().y * t, t)


func pnj(nom: String, metier: String, sexe: String, tenue: Dictionary, teintes: Array, x: float, z: float, a: float, posture: String, passant: Array, texte: String, reponses: Array, plus := {}) -> void:
	seed(hash(nom))
	var g := Apparence.au_hasard(sexe)
	g.peau = absi(hash(nom)) % 5
	if sexe == "m":
		g.barbe = [0, 3, 4, 1][absi(hash(nom)) % 4]
	g.marque = 0
	var rep := [{"id": "r1", "texte": texte, "reponses": []}]
	for r in reponses:
		if r[1] == "":
			rep[0].reponses.append({"texte": r[0], "vers": ""})
		else:
			var id := "r%d" % (rep.size() + 1)
			rep[0].reponses.append({"texte": r[0], "vers": id})
			rep.append({"id": id, "texte": r[1], "reponses": [{"texte": "Autre chose…", "vers": "r1"}, {"texte": "Merci, au revoir.", "vers": ""}]})
	var e := {"g": "pnj", "nom": nom, "metier": metier, "skin": Apparence.encoder(g, {"tenue": tenue, "teintes": teintes}), "x": x, "y": 3.0 * _etage, "z": z, "a": fposmod(a, 360.0), "posture": posture, "main": "", "rayon": 0.0,
		"passant": passant, "note": "", "dialogue": {"debut": "r1", "revoir": "", "repliques": rep}}
	if _bat:
		e.dans = _bat
	e.merge(plus, true)
	ajoute(e)


const BRAIES := {"jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Bottes"}


func table_dressee(x: float, z: float) -> void:
	k("Table_Large", x, z)
	for q in [[-0.85, 0.32, 0.0], [0.0, 0.32, 0.0], [0.85, 0.32, 0.0], [-0.85, -0.32, 180.0], [0.85, -0.32, 180.0]]:
		k("Table_Plate", x + q[0], z + q[1], 0, 0.81)
		k("Table_Knife", x + q[0] + (0.24 if q[1] > 0 else -0.24), z + q[1], q[2], 0.815)
		k("Mug", x + q[0] - (0.27 if q[1] > 0 else -0.27), z + q[1] * 0.6, 40 + q[0] * 60, 0.81)
	k("CandleStick_Triple", x, z - 0.05, 0, 0.81)
	k("Bottle_1", x - 0.45, z - 0.05, 0, 0.81)
	k("Bench", x, z + 0.85)
	k("Bench", x, z - 0.85)


func taverne() -> void:
	# le bar, au fond à droite : derrière, l'accès à la cour
	o("comptoir", 0.95, -1.65)
	o("comptoir", 2.95, -1.65)
	k("Barrel_Holder", 1.75, -3.28)
	mur("Shelf_Small_Bottles", "n", 0.15, 1.75)
	mur("Shelf_Small_Bottles", "n", 1.75, 2.15)
	k("Barrel", 0.0, -3.3, 20)
	k("Crate_Wooden", 4.2, -2.3, 8, 0.05)
	# l'âtre et sa marmite
	o("fourneau", -1.75, -3.2)
	k("Cauldron", -0.75, -2.9, 30, 0, 0.8)
	k("Bucket_Wooden_1", -2.75, -3.2, 10)
	table_dressee(2.35, 1.35)
	k("Chandelier", 2.35, 1.35, 15, 2.72, 0.72)
	# près de la fenêtre
	o("table", -3.15, 2.85)
	k("Chair_1", -4.3, 2.85, 90)
	k("Chair_1", -2.05, 2.95, -90)
	k("Chair_1", -3.1, 2.05, 0)
	k("Mug", -3.5, 2.8, 20, 0.84)
	k("Mug", -2.75, 2.95, 200, 0.84)
	k("Candle_1", -3.15, 2.85, 0, 0.84)
	o("gueridon", -1.35, -0.55)
	k("Stool", -2.0, -0.55, 12)
	k("Stool", -0.75, -0.35, 40)
	k("Chalice", -1.3, -0.5, 0, 0.76)
	mur("Shield_Wooden", "o", 2.85, 2.0)
	mur("Banner_1_Cloth", "n", 4.95 - 5.9, 1.9, 0.75)
	mur("Lantern_Wall", "e", -0.6, 1.9, 0.7)
	mur("Peg_Rack", "e", 0.4, 1.7)
	pnj("Hermance", "Aubergiste", "f", {"torse": "Item_Vet_Tablier", "jambes": "Item_Vet_Braies", "pieds": "Item_Vet_Sabots", "tete": "Item_Vet_Coiffe"}, [1, 0], 1.9, -2.4, 0, "debout",
		["Entrez, entrez, il y a encore de la place près du feu !", "Qui a laissé la porte ouverte ?"], "Bienvenue ! Assieds-toi où tu veux. Tu bois quelque chose ?",
		[["Une bière.", "Elle vient de la grange d'à côté, et elle est fraîche. Pose ta pièce sur le comptoir."], ["Quelles nouvelles ?", "On dit que les brigands sont revenus près du gué. Voyage de jour, crois-moi."], ["As-tu une chambre ?", "Trois lits à l'étage. Le grand est pris, les autres sont propres."], ["Rien, merci.", ""]])
	pnj("Colin", "Client", "m", {"torse": "Item_Vet_TuniqueToile"}.merged(BRAIES), [4, 5], -4.25, 2.85, 90, "assis_siege", ["…et là, le loup me regarde droit dans les yeux…"], "Tu tombes bien, je racontais justement ma chasse.", [["Une autre fois.", ""]])
	# l'étage : les chambres
	_etage = 1
	o("lit_bois", -1.75, -2.55)
	o("lit_bois", 0.55, -2.55)
	o("paravent", -0.6, -2.4, 90)
	k("Chest_Wood", -1.75, -0.85, 180)
	k("Chest_Wood", 0.55, -0.85, 180)
	o("grand_lit", 3.4, 2.3, 180)
	o("armoire", 4.3, -0.1, -90)
	o("table", -3.3, 3.1, 0)
	k("Chair_1", -3.3, 2.4, 0)
	k("Book_7", -3.5, 3.1, 20, 0.87)
	k("CandleStick", -2.9, 3.05, 0, 0.84)
	o("commode", 0.6, 3.3, 180)
	k("Vase_4", 0.6, 3.3, 0, 0.95)


func forge() -> void:
	o("forge", -0.05, -1.95, 0, 0, 0.92)
	k("Anvil_Log", 0.75, 0.15, 90)
	k("Whetstone", 2.05, -0.75, -90)
	k("Workbench", 2.15, 1.3, -90)
	k("Bucket_Metal", 1.55, -0.1, 0)
	k("Barrel", -2.1, 0.45, 0)
	k("Crate_Metal", -0.55, 2.35, 5)
	k("Pickaxe_Bronze", 2.15, 0.75, 0, 0.96, 0.8)
	k("Chain_Coil", 0.1, 1.9, 40)
	mur("Shield_Wooden", "e", 1.3, 1.9)
	mur("Lantern_Wall", "e", 0.1, 1.9, 0.7)
	pnj("Bertrand", "Forgeron", "m", {"torse": "Item_Vet_Tablier", "ceinture": "Item_Out_Ceinture"}.merged(BRAIES), [0, 9], 0.75, -0.7, 0, "g:marteau",
		["Recule, ça crache des étincelles !", "Un fer froid ne pardonne pas."], "Parle fort, j'ai les oreilles qui sonnent. Que veux-tu ?", [["Une lame.", "Apporte-moi du fer et du charbon, et reviens dans deux jours."], ["Apprends-moi le métier.", "Commence par actionner le soufflet une saison. On verra après."], ["Rien.", ""]])
	_etage = 1
	o("lit_bois", 2.0, -1.5, 0)
	k("Chest_Wood", 2.0, 0.3, 180)
	o("commode", 2.35, 1.7, -90)
	k("CandleStick", 2.35, 1.7, 0, 0.95)
	o("table", -0.1, 2.2)
	k("Stool", -0.1, 1.5)


func maison() -> void:
	o("fourneau", -0.05, -2.2)
	k("Cauldron", 0.95, -2.2, 0, 0, 0.7)
	o("table", 1.75, 0.35, 90)
	k("Chair_1", 0.95, 0.35, 90)
	k("Chair_1", 2.4, -0.05, -90)
	k("Chair_1", 1.75, 1.45, 180)
	for q in [[1.6, 0.0], [1.95, 0.7]]:
		k("Table_Plate", q[0], q[1], 0, 0.84)
	k("Mug", 1.55, 0.6, 0, 0.84)
	k("Pot_1", 1.85, 0.3, 0, 0.86, 0.8)
	k("Cabinet", 2.45, 2.0, -90)
	k("Vase_4", 2.45, 1.8, 0, 1.0)
	mur("Shelf_Simple", "n", -2.0, 1.6)
	mur("Peg_Rack", "o", 2.0, 1.7)
	k("Barrel", -1.35, -2.3, 0)
	k("Bag", -2.3, -2.25, 30)
	pnj("Aubrée", "Tisserande", "f", {"torse": "Item_Vet_Robe", "pieds": "Item_Vet_Sabots"}, [2, 0], 0.55, -1.2, 180, "g:cuisine", ["Ça sent bon, hein ? Encore une heure."], "Oui ? La soupe n'attend pas, fais vite.", [["Excusez-moi.", ""]])
	_etage = 1
	o("grand_lit", 2.0, -1.55, 0)
	o("berceau", 2.2, 0.45, 90)
	o("commode", 2.35, 1.75, -90)
	o("miroir", 2.69, 1.75, -90, 1.6)
	k("CandleStick", 2.35, 1.5, 0, 0.95)
	o("coffre", -2.3, 2.0, 90)
	_etage = 2
	o("lit_bois", 2.2, -1.5, 0)
	o("lit", -2.1, 1.7, 0)
	o("etagere", -2.45, -0.6, 90)
	k("Crate_Wooden", 0.0, 2.2, 12, 0.05)


func echoppe() -> void:
	o("comptoir", 0.95, -0.75, -90)
	o("etagere", 1.5, 1.0, -90)
	o("table", -1.0, -1.75, 0, 0, 0.8)
	for q in [["Potion_1", -1.45], ["Potion_2", -1.2], ["Potion_4", -0.95], ["SmallBottles_1", -0.65]]:
		k(q[0], q[1], -1.75, 0, 0.67)
	mur("Shelf_Small_Bottles", "e", -1.6, 1.5)
	mur("Shelf_Arch", "n", -1.0, 1.7)
	k("BookGroup_Medium_1", -1.0, -2.5, 0, 1.47)
	k("FarmCrate_Empty", 0.25, 2.45, 90, 0.02)
	pnj("Odilon", "Herboriste", "m", {"torse": "Item_Vet_Robe", "pieds": "Item_Vet_Bottes", "ceinture": "Item_Out_Ceinture"}, [4, 0], 0.2, -0.75, 90, "bras_croises", ["Ne touche pas aux fioles vertes."], "Un mal de ventre, un cheval qui boite, un cœur brisé ? J'ai presque tout.",
		[["De quoi calmer la fièvre ?", "Écorce de saule, en tisane. Amer, mais ça marche."], ["Je regarde seulement.", ""]])
	_etage = 1
	o("lit_bois", 1.0, -1.5, 0)
	k("Chest_Wood", 1.05, 0.2, 180, 0, 0.8)
	o("gueridon", 0.9, 1.9)
	k("Stool", 0.3, 1.9)
	k("Candle_2", 0.9, 1.9, 0, 0.76)


func garde() -> void:
	k("WeaponStand", -1.9, -1.15, 0)
	k("Dummy", 2.3, 1.2, -120)
	o("table", 0.9, -0.75)
	k("Stool", 0.35, -0.05, 10)
	k("Stool", 1.35, -0.05, 50)
	k("Mug", 0.6, -0.8, 0, 0.84)
	k("Coin_Pile", 1.0, -0.7, 0, 0.84)
	k("CandleStick", 1.35, -0.85, 0, 0.84)
	o("lit", 2.1, -0.85, 0, 0, 0.9)
	o("lit", -2.1, 0.95, 90, 0, 0.9)
	k("Chest_Wood", -0.45, -1.3, 0)
	mur("Shield_Wooden", "n", -0.45, 1.9)
	mur("Banner_2_Cloth", "n", -1.9, 1.85, 0.8)
	mur("Torch_Metal", "n", 0.9, 1.9)
	pnj("Sergent Raoul", "Sergent", "m", {"torse": "Item_Arm_Tabard", "ceinture": "Item_Out_Ceinture"}.merged(BRAIES), [0, 5], 0.9, 0.5, 180, "debout", ["Circulez."], "Le poste de garde n'est pas une auberge. Qu'y a-t-il ?",
		[["J'ai vu des brigands.", "Où ? Combien ? Parle, et n'invente rien."], ["Je cherche du travail.", "Le capitaine recrute les bras solides. Reviens au lever du jour."], ["Rien, sergent.", ""]])


func chapelle() -> void:
	o("autel", 0.0, -3.0, 0, 0, 0.8)
	for r in 4:
		for sg in [-1.0, 1.0]:
			o("banc", sg * 1.5, 0.1 + 1.05 * r, 180, 0, 1.15)
	for sg in [-1.0, 1.0]:
		k("CandleStick_Stand", sg * 1.9, -3.6, 0, 0, 1.1)
	k("BookStand", 1.35, -1.55, 180)
	k("Chandelier", 0.0, 1.0, 0, 3.0, 0.9)
	mur("Banner_2_Cloth", "o", 1.0, 1.9, 0.9)
	mur("Banner_2_Cloth", "e", 1.0, 1.9, 0.9)
	mur("Torch_Metal", "o", 4.3, 1.8)
	mur("Torch_Metal", "e", 4.3, 1.8)
	pnj("Sœur Mahaut", "Prêtresse", "f", {"torse": "Item_Vet_Robe", "pieds": "Item_Vet_Sabots", "tete": "Item_Vet_Coiffe"}, [6, 0], 1.35, -2.1, 0, "mains_jointes", ["Paix sur toi."], "Entre, la porte n'est jamais fermée. Viens-tu prier, ou parler ?",
		[["Parler.", "Alors assieds-toi. Les bancs sont durs, mais ils savent garder un secret."], ["Prier.", "Je te laisse le silence."], ["Je passais, seulement.", ""]])
