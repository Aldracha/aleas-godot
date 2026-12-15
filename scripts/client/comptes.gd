class_name Comptes
extends Node
## Connexion au service de comptes Nakama (REST). Renvoie un jeton de session à présenter au serveur de jeu.
## Le jeton est ensuite vérifié par le serveur de jeu lui-même (JetonNakama), sans rappeler Nakama.

signal termine(jeton: String, erreur: String)

var adresse := "http://127.0.0.1:7350"
var cle_serveur := "cle-serveur-aleas-test"


## Crée le compte s'il n'existe pas encore (create=true), sinon se connecte.
func connexion(email: String, mot_de_passe: String, nom: String) -> void:
	var req := HTTPRequest.new()
	add_child(req)
	req.request_completed.connect(func(resultat, code, _entetes, corps):
		req.queue_free()
		if resultat != HTTPRequest.RESULT_SUCCESS:
			termine.emit("", "Service de comptes injoignable (%s)." % adresse)
			return
		var d = JSON.parse_string(corps.get_string_from_utf8())
		if code != 200 or typeof(d) != TYPE_DICTIONARY or not d.has("token"):
			var msg: String = d.get("message", "erreur %d" % code) if typeof(d) == TYPE_DICTIONARY else "erreur %d" % code
			termine.emit("", "Connexion refusée : %s" % msg)
			return
		termine.emit(d.token, ""))
	var auth := "Basic " + Marshalls.utf8_to_base64(cle_serveur + ":")
	var url := "%s/v2/account/authenticate/email?create=true&username=%s" % [adresse, nom.uri_encode()]
	var corps := JSON.stringify({"email": email, "password": mot_de_passe})
	req.request(url, ["Authorization: " + auth, "Content-Type: application/json"], HTTPClient.METHOD_POST, corps)
