extends Node
## PALIER 3 — critères d'acceptation (docs/paliers/palier-3.md).

const CRITERES := [
	"Deux joueurs sur deux connexions Internet différentes se voient, se parlent, échangent",
	"La version navigateur (GitHub Pages) se connecte en wss://",
	"Redémarrage du serveur : au plus 30 s de jeu perdues",
	"Sauvegarde de la nuit restaurée sur une copie du serveur",
	"/mj par un joueur ordinaire : refusée et journalisée",
	"50 clients robots pendant 30 min sur le VPS, tick < 10 ms",
]


func _ready() -> void:
	# déjà vérifiable : un joueur ordinaire ne peut pas utiliser /mj
	var sim := Simulation.new(Node.new(), "")
	var admin := AdminMJ.new(sim)
	var reponse := admin.executer({"pseudo": "Test", "cle": "test"}, "/mj annonce bonjour")
	var ok: bool = reponse.contains("pas le droit") and admin.audit.back().resultat == "refusée"
	print("PALIER3 /mj refusé à un joueur : ", "OK" if ok else "ÉCHEC")
	for c in CRITERES:
		print("PALIER3 À FAIRE : ", c)
	sim.free()
	get_tree().quit(0 if ok else 1)
