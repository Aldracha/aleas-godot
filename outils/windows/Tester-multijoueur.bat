@echo off
rem Aleas - test multijoueur sur un seul PC :
rem   1 serveur (fenetre noire "Serveur Aleas" : la fermer arrete tout),
rem   3 robots connectes par le reseau, 2 fenetres de joueur cote a cote.
cd /d "%~dp0"
start "Serveur Aleas" Aleas.console.exe --headless -- --serveur --mj "Jehan,Mahaut" --mj-test
timeout /t 3 /nobreak >nul
start "Robot Aubin" /min Aleas.console.exe --headless -- --robot --nom Aubin
start "Robot Douce" /min Aleas.console.exe --headless -- --robot --nom Douce
start "Robot Gautier" /min Aleas.console.exe --headless -- --robot --nom Gautier
start "" Aleas.exe --resolution 960x540 --position 0,40 -- --rejoindre ws://127.0.0.1:9080 --nom Jehan --skin voyageur
start "" Aleas.exe --resolution 960x540 --position 960,40 -- --rejoindre ws://127.0.0.1:9080 --nom Mahaut --skin voyageuse
