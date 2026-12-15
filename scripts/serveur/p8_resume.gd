class_name Resume
extends RefCounted
## PALIER 8 — résumé d'un personnage publié pour l'application compagnon (stockage Nakama, lisible par son propriétaire),
## et lecture des consignes écrites depuis l'application (appliquées en jeu avec délai : jamais d'effet immédiat).

const DELAI_CONSIGNE_HEURES_JEU := 1.0


## Construit le résumé (déjà fonctionnel : utilise les données du palier 1).
static func construire(sim: Simulation, j: Dictionary) -> Dictionary:
	var reserves := []
	for s in sim.reserves_de(j.cle):
		reserves.append({"id": s.id, "contenu": s.contenu})
	var foyer := []
	for v in sim.village.villageois_de(j.cle):
		foyer.append({"nom": v.pseudo, "metier": v.vill.metier, "humeur": int(v.vill.humeur)})
	return {"pseudo": j.pseudo, "bourse": j.bourse, "reputation": j.reputation, "karma": j.karma,
		"jour": Regles.jour(sim.temps, sim.R.duree_jour), "reserves": reserves, "foyer": foyer, "maj": Time.get_unix_time_from_system()}


## À FAIRE : publier via l'API serveur de Nakama (clé HTTP serveur) toutes les minutes ; relever les consignes.
static func publier(_sim: Simulation, _j: Dictionary) -> void:
	pass
