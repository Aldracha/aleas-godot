// Aléas — application compagnon (palier 8, squelette).
// La connexion au service de comptes Nakama fonctionne déjà (même compte que le jeu).
const CLE_SERVEUR = "cle-serveur-aleas-test";   // à remplacer en production (palier 3)
let session = null;

async function connexion(adresse, email, mdp) {
  const r = await fetch(`${adresse}/v2/account/authenticate/email?create=false`, {
    method: "POST",
    headers: { "Authorization": "Basic " + btoa(CLE_SERVEUR + ":"), "Content-Type": "application/json" },
    body: JSON.stringify({ email, password: mdp }),
  });
  const d = await r.json();
  if (!r.ok || !d.token) throw new Error(d.message || `erreur ${r.status}`);
  return d.token;
}

async function compte(adresse, jeton) {
  const r = await fetch(`${adresse}/v2/account`, { headers: { "Authorization": "Bearer " + jeton } });
  return r.json();
}

// À FAIRE (palier 8) : lire le résumé publié par le serveur de jeu (stockage Nakama, collection « aleas », clé « resume »)
// et écrire les consignes (clé « consignes »).
async function lireResume(adresse, jeton, idUtilisateur) {
  const r = await fetch(`${adresse}/v2/storage/aleas?user_id=${idUtilisateur}`, { headers: { "Authorization": "Bearer " + jeton } });
  return r.json();
}

document.getElementById("seconnecter").addEventListener("click", async () => {
  const adresse = document.getElementById("serveur").value.trim();
  try {
    session = await connexion(adresse, document.getElementById("email").value.trim(), document.getElementById("mdp").value);
    const c = await compte(adresse, session);
    document.getElementById("compte").textContent = `Connecté : ${c.user.username}`;
    document.getElementById("connexion").classList.add("cache");
    document.querySelectorAll("section.cache").forEach(s => s.classList.remove("cache"));
  } catch (e) {
    document.getElementById("erreur").textContent = "Connexion impossible : " + e.message;
  }
});

if ("serviceWorker" in navigator) navigator.serviceWorker.register("sw.js");
