@echo off
rem Aleas - lance uniquement le serveur (port 9080). Les joueurs se connectent avec ws://ADRESSE:9080.
rem Fermer cette fenetre arrete le serveur (le monde est sauvegarde toutes les 30 s).
cd /d "%~dp0"
rem Mode MJ (touche F10 en jeu, ou /mj aide dans le chat) : mets les noms de vos personnages, separes par des virgules.
rem MJ_TEST=--mj-test donne aussi les commandes de test (age, talents, objets...) : a retirer sur un vrai serveur.
set MJ=Jehan,Mahaut
set MJ_TEST=--mj-test
rem Serveur RP strict : VUE=--vue-fp impose la vue a la premiere personne a tous (laisser vide sinon).
set VUE=
Aleas.console.exe --headless -- --serveur --mj "%MJ%" %MJ_TEST% %VUE%
pause
