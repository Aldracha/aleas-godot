@echo off
rem Aleas - lance uniquement le serveur (port 9080). Les joueurs se connectent avec ws://ADRESSE:9080.
rem Fermer cette fenetre arrete le serveur (le monde est sauvegarde toutes les 30 s).
cd /d "%~dp0"
Aleas.console.exe --headless -- --serveur
pause
