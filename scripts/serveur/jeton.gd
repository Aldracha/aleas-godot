class_name JetonNakama
extends RefCounted
## Vérifie, sans appel réseau, le jeton de session délivré par Nakama (JWT signé HS256 avec la clé
## « session.encryption_key » du serveur Nakama). Renvoie les informations du compte, ou {} si le jeton
## est faux, falsifié ou expiré.
## Champs utiles : uid (identifiant du compte, stable), usn (nom d'utilisateur), exp (expiration).


static func verifier(jeton: String, cle: String) -> Dictionary:
	var parts := jeton.split(".")
	if parts.size() != 3 or cle == "":
		return {}
	var entete = JSON.parse_string(_b64url(parts[0]).get_string_from_utf8())
	if typeof(entete) != TYPE_DICTIONARY or entete.get("alg", "") != "HS256":
		return {}
	var hmac := HMACContext.new()
	hmac.start(HashingContext.HASH_SHA256, cle.to_utf8_buffer())
	hmac.update((parts[0] + "." + parts[1]).to_ascii_buffer())
	var attendu := hmac.finish()
	if not _egal_temps_constant(attendu, _b64url(parts[2])):
		return {}
	var infos = JSON.parse_string(_b64url(parts[1]).get_string_from_utf8())
	if typeof(infos) != TYPE_DICTIONARY:
		return {}
	if float(infos.get("exp", 0)) < Time.get_unix_time_from_system():
		return {}
	return infos


static func _b64url(s: String) -> PackedByteArray:
	s = s.replace("-", "+").replace("_", "/")
	while s.length() % 4 != 0:
		s += "="
	return Marshalls.base64_to_raw(s)


static func _egal_temps_constant(a: PackedByteArray, b: PackedByteArray) -> bool:
	if a.size() != b.size():
		return false
	var diff := 0
	for i in a.size():
		diff |= a[i] ^ b[i]
	return diff == 0
