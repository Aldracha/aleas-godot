@echo off
rem Aleas - serveur sur ce PC + tunnel Cloudflare (adresse publique chiffree, sans ouvrir la box).
rem Prerequis : cloudflared.exe dans ce dossier (telechargement sur le site officiel de Cloudflare).
cd /d "%~dp0"
rem Mode MJ (touche F10 en jeu, ou /mj aide dans le chat) : mets les noms de vos personnages, separes par des virgules.
rem MJ_TEST=--mj-test donne aussi les commandes de test (age, talents, objets...) : a retirer sur un vrai serveur.
set MJ=Jehan,Mahaut
set MJ_TEST=--mj-test
rem La vue a la premiere personne est imposee aux joueurs. VUE=--vue-libre rend la 3e personne a tous (le MJ l'a toujours).
set VUE=
if not exist cloudflared.exe (
  echo.
  echo  cloudflared.exe est introuvable dans ce dossier.
  echo  Telecharge "cloudflared" pour Windows sur le site officiel de Cloudflare,
  echo  renomme le fichier en cloudflared.exe et place-le a cote de Aleas.exe.
  echo.
  pause
  exit /b 1
)
start "Serveur Aleas" Aleas.console.exe --headless -- --serveur --mj "%MJ%" %MJ_TEST% %VUE%
timeout /t 3 /nobreak >nul
echo.
echo  Le tunnel demarre. Cherche ci-dessous la ligne https://....trycloudflare.com
echo  et donne aux joueurs la MEME adresse en remplacant https par wss :
echo      wss://....trycloudflare.com      (version navigateur ou Windows, bouton Rejoindre)
echo  Fermer cette fenetre coupe l'acces Internet ; fermer "Serveur Aleas" arrete le monde.
echo.
cloudflared.exe tunnel --url http://localhost:9080
