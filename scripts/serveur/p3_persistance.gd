class_name Persistance
extends RefCounted
## PALIER 3 — squelette. Interface unique de sauvegarde du monde.
## Aujourd'hui : fichier JSON (comportement actuel de Simulation.sauvegarder). Demain : PostgreSQL.
## Schéma proposé (PostgreSQL) :
##   personnages(cle PK, pseudo, compte_nakama, donnees jsonb, maj timestamptz)
##   structures(id PK, type, x, z, angle, proprio, contenu jsonb)
##   villageois(index PK, donnees jsonb) · monde(cle PK, valeur jsonb) · audit(id, temps, auteur, commande, args, resultat)
## Le serveur Godot écrit via un petit service HTTP local (à écrire) ou via les RPC serveur de Nakama.

enum Mode { FICHIER, POSTGRES }

var mode := Mode.FICHIER
var chemin := ""


func _init(p_chemin: String) -> void:
	chemin = p_chemin


func ecrire(etat: Dictionary) -> bool:
	if mode == Mode.FICHIER:
		var f := FileAccess.open(chemin, FileAccess.WRITE)
		if f == null:
			return false
		f.store_string(JSON.stringify(etat))
		return true
	push_warning("Persistance PostgreSQL : à implémenter (palier 3)")
	return false


func lire() -> Dictionary:
	if mode == Mode.FICHIER and FileAccess.file_exists(chemin):
		var d = JSON.parse_string(FileAccess.get_file_as_string(chemin))
		return d if typeof(d) == TYPE_DICTIONARY else {}
	return {}
